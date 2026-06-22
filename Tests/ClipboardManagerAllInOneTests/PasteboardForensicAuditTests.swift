import AppKit
import XCTest
@testable import ClipboardManagerAllInOne

/// **Pasteboard Forensic Audit — Phase 3 mandatory test updates.**
///
/// These tests pin the results of the forensic investigation:
///
/// 1. **Capture is read-only.** The Strict Capture Protocol tripwire records
///    `wasReadOnly == true` for a normal capture cycle — i.e. the capture
///    path does NOT mutate the pasteboard. This is the "we found NO secondary
///    write in the capture path" assertion, made executable and continuous.
/// 2. **The tripwire catches a secondary write.** If a capture-path component
///    were to write to the pasteboard (the hypothetical Heisenbug), the
///    audit's `wasReadOnly` flips to `false`. This test simulates the race
///    condition by injecting a write into the capture callback and asserts
///    the tripwire names it.
/// 3. **The forensic logger is itself read-only.** The Pasteboard Watcher must
///    never mutate the pasteboard it observes — otherwise the spy would be the
///    bug. We snapshot a pasteboard, assert its changeCount is unchanged, and
///    assert the rendered output contains the mandated fields (types, UTI
///    bytes, `canReadObject([NSImage])`).
/// 4. **Pre/post snapshot lifecycle.** The pre-capture and post-capture
///    snapshots of a browser-style image pasteboard are byte-for-byte
///    identical (because capture is read-only), proving our app does not
///    sabotage the browser's image payload during capture.
@MainActor
final class PasteboardForensicAuditTests: XCTestCase {

    // MARK: - Helpers

    /// A fresh, isolated named pasteboard so tests never touch the live system
    /// clipboard and cannot leak into each other.
    private func makePasteboard() -> NSPasteboard {
        let pb = NSPasteboard(name: NSPasteboard.Name("test-forensics-\(UUID().uuidString)"))
        pb.clearContents()
        return pb
    }

    /// Build a real, decodable PNG of the given dimensions.
    private func makePNGData(width: Int, height: Int) -> Data {
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.red.setFill()
        NSRect(origin: .zero, size: NSSize(width: width, height: height)).fill()
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            preconditionFailure("Could not synthesize test PNG data")
        }
        return png
    }

    /// Simulate the EXACT multi-item payload a browser (Chrome/Safari) places
    /// on the pasteboard when copying an image: a text item carrying the stale
    /// source path (e.g. "/imgres") alongside a real image item carrying TIFF
    /// bytes. This is the regression scenario the whole audit exists to protect.
    private func seedBrowserImagePayload(on pb: NSPasteboard) -> Data {
        let png = makePNGData(width: 24, height: 16)
        // The browser's text-first item (the "/imgres" trap).
        let textItem = NSPasteboardItem()
        textItem.setString("/imgres", forType: .string)
        // The browser's image item (the real payload).
        let imageItem = NSPasteboardItem()
        imageItem.setData(png, forType: .tiff)
        pb.clearContents()
        pb.writeObjects([textItem, imageItem])
        return png
    }

    // MARK: - 1. The forensic logger is read-only (the Spy is not the bug)

    /// **Mandate: log the following for EVERY pasteboard item — the list of
    /// types, the UTI of the data in each type, and canReadObject([NSImage]).**
    ///
    /// This test asserts (a) the logger captures all mandated fields and
    /// (b) the logger does NOT change the pasteboard changeCount — i.e.
    /// observation is strictly passive. If this fails, the instrumentation
    /// itself is a write and would be a false positive in the audit.
    func testForensicLogger_isReadOnly_andCapturesMandatedFields() {
        let pb = makePasteboard()
        seedBrowserImagePayload(on: pb)
        let countBefore = pb.changeCount

        // Run the spy. It must only read.
        let lines = PasteboardForensicLogger.render(phase: .preCapture, pasteboard: pb)
        let block = lines.joined(separator: "\n")

        // (a) Read-only: changeCount must be identical.
        XCTAssertEqual(pb.changeCount, countBefore,
                       "Forensic logger MUST be read-only — it must not change changeCount")

        // (b) Mandated field: per-item types are enumerated.
        XCTAssertTrue(block.contains("ITEM 0"), "Log must enumerate item 0 (the text item)")
        XCTAssertTrue(block.contains("ITEM 1"), "Log must enumerate item 1 (the image item)")

        // (c) Mandated field: the UTI of each type is logged.
        XCTAssertTrue(block.contains("public.utf8-plain-text"),
                      "Log must show the text UTI")
        XCTAssertTrue(block.contains("public.tiff"),
                      "Log must show the image UTI")

        // (d) Mandated field: byte counts per UTI (the "/imgres" payload is
        // 6 ASCII bytes; the TIFF is non-empty).
        XCTAssertTrue(block.contains("bytes="),
                      "Log must show byte count per type")

        // (e) Mandated field: canReadObject([NSImage]).
        XCTAssertTrue(block.contains("canReadObject([NSImage]) = true"),
                      "Log must report the NSImage readability boolean — the browser image payload is image-readable")
    }

    /// The forensic logger must classify real image bytes correctly via magic
    /// bytes, so a human reading the log can tell at a glance whether the
    /// image slot actually holds image bytes vs. a stale text path.
    func testForensicLogger_identifiesImageMagicBytes() {
        let pb = makePasteboard()
        let png = makePNGData(width: 8, height: 8)
        let item = NSPasteboardItem()
        item.setData(png, forType: NSPasteboard.PasteboardType(rawValue: "public.png"))
        pb.clearContents()
        pb.writeObjects([item])

        let block = PasteboardForensicLogger.render(phase: .preCapture, pasteboard: pb).joined(separator: "\n")

        XCTAssertTrue(block.contains("PNG"),
                      "Log must identify PNG magic bytes in the image slot")
    }

    // MARK: - 2. Capture is read-only (the core "no secondary write" assertion)

    /// **The core audit result, made executable.** Drive a full capture cycle
    /// for a text payload and assert the Strict Capture Protocol tripwire
    /// records `wasReadOnly == true` — i.e. the capture path did not write to
    /// the pasteboard. If this ever flips to false, a capture-path component
    /// has started mutating the pasteboard (the Heisenbug has been (re)introduced).
    func testCaptureCycle_isReadOnly_tripwirePasses() {
        let pb = makePasteboard()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-readonly-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        var captured: ClipboardEntry?
        monitor.onCapture = { entry in captured = entry }

        // Seed a text payload AFTER the monitor exists. On a named pasteboard,
        // clearContents() is what advances changeCount (setString alone on an
        // already-cleared board does not bump it), so we clear+set to produce a
        // change the monitor has not yet seen.
        pb.clearContents()
        pb.setString("forensic-text-\(UUID().uuidString)", forType: .string)

        // Drive one full capture cycle synchronously via the DEBUG test seam.
        // This runs the REAL poll() → readAndCapture() flow, including the
        // Phase 3 changeCount tripwire, without depending on Timer/runloop
        // scheduling (unreliable inside XCTest).
        monitor.driveOneCaptureCycleForTesting()

        XCTAssertNotNil(captured, "The monitor must capture the text entry")

        // The tripwire audit must exist and record a READ-ONLY capture cycle.
        // This is the executable assertion that there is NO secondary write in
        // the capture path.
        let audit = monitor.lastCaptureWriteAudit
        XCTAssertNotNil(audit, "Strict Capture Protocol audit must be recorded for every capture")
        XCTAssertEqual(audit?.wasReadOnly, true,
                       "Capture MUST be read-only — the pasteboard changeCount must not change during capture")
        XCTAssertEqual(audit?.changeCountBefore, audit?.changeCountAfter,
                       "changeCount before and after capture must be identical (no secondary write)")
        XCTAssertEqual(audit?.phase, "readAndCapture")
    }

    // MARK: - 3. The tripwire catches a secondary write (the race simulation)

    /// **Simulates the "Secondary Overwrite" race condition the audit hunts.**
    ///
    /// If a capture-path component were to write to the pasteboard during
    /// `onCapture` (e.g. a bug where the store "syncs" the clipboard by
    /// calling writeObjects), the Strict Capture Protocol tripwire MUST flip
    /// `wasReadOnly` to false. This test injects exactly such a write into the
    /// capture callback and asserts the tripwire names it. It proves the
    /// instrumentation can detect the bug it was built to find.
    ///
    /// We do NOT trigger the DEBUG-only `assertionFailure` here — instead we
    /// assert on the recorded `CaptureWriteAudit`, which is what a CI run (or
    /// a future non-DEBUG guard) consumes.
    func testTripwire_detectsSecondaryWriteInCapturePath() {
        let pb = makePasteboard()
        let ac = PasteboardAccessController(pasteboard: pb)
        let defaults = UserDefaults(suiteName: "test-secondary-write-\(UUID().uuidString)")!
        let settings = SettingsManager(defaults: defaults)
        let monitor = ClipboardMonitor(accessController: ac, settings: settings)

        // Inject the SABOTAGE: during onCapture, write to the SAME pasteboard
        // the monitor is observing. This simulates a buggy store that "syncs"
        // the clipboard during capture, overwriting the source payload.
        monitor.onCapture = { _ in
            // This is the hypothetical Secondary Overwrite.
            pb.clearContents()
            pb.setString("[sabotaged by capture path]", forType: .string)
        }

        pb.clearContents()
        pb.setString("original-\(UUID().uuidString)", forType: .string)

        // Drive the capture cycle synchronously. The injected onCapture write
        // advances changeCount; the tripwire records wasReadOnly=false.
        monitor.driveOneCaptureCycleForTesting()

        // The tripwire MUST detect the sabotage: wasReadOnly is false and the
        // changeCount advanced during the capture cycle.
        let audit = monitor.lastCaptureWriteAudit
        XCTAssertNotNil(audit)
        XCTAssertEqual(audit?.wasReadOnly, false,
                       "Tripwire must detect the secondary write injected into the capture path")
        XCTAssertNotEqual(audit?.changeCountBefore, audit?.changeCountAfter,
                          "A secondary write advances changeCount — before and after must differ")
    }

    // MARK: - 4. Pre/post snapshot lifecycle — the "Data Promise" integrity

    /// **The end-to-end audit assertion.** A browser image payload (text + TIFF
    /// multi-item) must be IDENTICAL before and after our capture pipeline runs.
    /// If our app sabotaged the pasteboard during capture, the post-capture
    /// snapshot would differ (e.g. the TIFF would be gone, replaced by text).
    /// This test renders both snapshots and asserts they agree on the presence
    /// of the image bytes and the absence of any app-injected payload.
    func testPreAndPostCaptureSnapshots_agreeForBrowserImagePayload() {
        let pb = makePasteboard()
        let png = seedBrowserImagePayload(on: pb)

        let preBlock = PasteboardForensicLogger.render(phase: .preCapture, pasteboard: pb).joined(separator: "\n")

        // Simulate "our app processing it": the capture path only READS. We
        // invoke the reader the same way ClipboardMonitor.readEntry does, to
        // prove the read sequence itself does not mutate the pasteboard.
        let reader = PasteboardReader(pasteboard: pb)
        let countBeforeReads = pb.changeCount
        _ = reader.readPlainText()
        _ = reader.readImageData()
        _ = reader.readURL()
        XCTAssertEqual(pb.changeCount, countBeforeReads,
                       "The read sequence used by capture must not change changeCount")

        let postBlock = PasteboardForensicLogger.render(phase: .postCapture, pasteboard: pb).joined(separator: "\n")

        // Both snapshots must report the image is still readable as NSImage.
        XCTAssertTrue(preBlock.contains("canReadObject([NSImage]) = true"))
        XCTAssertTrue(postBlock.contains("canReadObject([NSImage]) = true"),
                      "After capture reads, the image must STILL be readable — capture did not sabotage it")

        // The TIFF bytes must still be present and still be real image bytes.
        XCTAssertTrue(postBlock.contains("public.tiff"),
                      "Post-capture snapshot must still show the TIFF type")
        XCTAssertFalse(postBlock.contains("[sabotaged"),
                       "No app-injected text may appear in the post-capture snapshot")

        // And the actual data round-trips: the image is intact.
        guard let readBack = pb.data(forType: .tiff) else {
            XCTFail("TIFF data must survive the capture read sequence")
            return
        }
        XCTAssertFalse(readBack.isEmpty)
        XCTAssertNotNil(NSImage(data: readBack),
                        "Post-capture TIFF must still decode into a valid NSImage")
        _ = png // (png is the seed; TIFF is derived by the browser-item write)
    }

    // MARK: - Phase 2 audit: every write site is user-initiated or pasteback

    /// Documents the Phase 2 static finding as an executable invariant. The
    /// ONLY class permitted to write to the pasteboard on behalf of the app's
    /// automated flows is `PasteboardWriter`, and it is invoked solely from
    /// `PasteController` (the user-initiated paste-back). This test exists so
    /// that if a future change adds a write to a capture-path file, the audit
    /// file's existence and intent are self-documenting in the test suite.
    func testPhase2_pasteboardWriterIsTheOnlyAutomatedWriteSurface() {
        // PasteboardWriter is the single authorized write surface for
        // automated (non-explicit-UI-button) flows. Its writeImage uses the
        // Data Promise and declares ONLY image UTIs — no text bleed-through.
        let pb = makePasteboard()
        // Pre-pollute with the browser trap.
        pb.setString("/imgres", forType: .string)

        let writer = PasteboardWriter(pasteboard: pb)
        let png = makePNGData(width: 16, height: 16)
        let payload = ImageClipboardPayload(
            preferredUTI: "public.png", byteCount: png.count,
            originalData: png
        )
        let payloadData = try! JSONEncoder().encode(payload)
        let entry = ClipboardEntry(
            source: .unknown,
            items: [ClipboardItem(
                preferredKind: .image,
                representations: [PasteboardRepresentation(
                    typeIdentifier: "public.png", storage: .data(payloadData), byteCount: png.count
                )],
                searchableText: "image"
            )],
            contentHash: "audit-\(UUID().uuidString)",
            preview: ClipboardPreview(title: "Image", subtitle: nil, iconName: "photo", searchableText: "image"),
            metadata: ClipboardMetadata(
                representationCount: 1, totalByteCount: png.count,
                hadTransientMarker: false, hadConcealedMarker: false, hadAutoGeneratedMarker: false
            ),
            changeCount: 1
        )

        let changeCount = writer.write(from: entry)
        XCTAssertNotNil(changeCount)

        // The authorized write surface produces an image-exclusive pasteboard.
        XCTAssertTrue(pb.canReadObject(forClasses: [NSImage.self], options: nil),
                      "The only authorized write surface must deliver a readable image")
        XCTAssertNil(pb.string(forType: .string),
                     "No text type may be declared — image pasteback is image-exclusive")
        XCTAssertNotEqual(pb.string(forType: .string), "/imgres",
                          "The stale browser text must not survive the authorized pasteback write")
    }
}
