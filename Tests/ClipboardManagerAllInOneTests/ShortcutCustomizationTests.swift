import Carbon.HIToolbox
import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for shortcut customization (Phase 8C):
/// - ShortcutDefinition model
/// - ShortcutValidator
/// - ShortcutDisplayFormatter
/// - SettingsManager shortcut persistence
@MainActor
final class ShortcutCustomizationTests: XCTestCase {

    // MARK: - ShortcutDefinition

    func testDefaultShortcutIsCmdShiftV() {
        let def = ShortcutDefinition.defaultQuickSwitcher
        XCTAssertEqual(def.keyCode, 9)               // kVK_ANSI_V
        XCTAssertEqual(def.displayString, "\u{2318}\u{21E7}V")  // ⌘⇧V
        XCTAssertTrue(def.isDefault)
    }

    func testShortcutDefinitionEquatable() {
        let a = ShortcutDefinition.defaultQuickSwitcher
        let b = ShortcutDefinition(keyCode: 9, carbonModifiers: UInt32(cmdKey | shiftKey), displayString: "\u{2318}\u{21E7}V")
        let c = ShortcutDefinition(keyCode: 9, carbonModifiers: UInt32(cmdKey | optionKey), displayString: "\u{2318}\u{2325}V")

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testShortcutDefinitionCodableRoundTrip() throws {
        let original = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(original)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ShortcutDefinition.self, from: data)

        XCTAssertEqual(original, decoded)
        XCTAssertEqual(decoded.keyCode, 9)
        XCTAssertEqual(decoded.displayString, "\u{2318}\u{2325}V")
    }

    func testShortcutDefinitionDefaultIsNotShiftOnly() {
        XCTAssertFalse(ShortcutDefinition.defaultQuickSwitcher.isShiftOnly)
    }

    func testShiftOnlyDetected() {
        let shiftOnly = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(shiftKey),
            displayString: "\u{21E7}V"
        )
        XCTAssertTrue(shiftOnly.isShiftOnly)
        XCTAssertTrue(shiftOnly.hasNoRealModifier)
    }

    func testNoModifierDetected() {
        let plain = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: 0,
            displayString: "V"
        )
        XCTAssertTrue(plain.hasNoRealModifier)
    }

    func testCmdOptionIsNotShiftOnly() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        XCTAssertFalse(shortcut.isShiftOnly)
        XCTAssertFalse(shortcut.hasNoRealModifier)
    }

    // MARK: - ShortcutDisplayFormatter

    func testDisplayFormatterCmdShiftV() {
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | shiftKey)
        )
        // macOS conventional order: ⌘⇧⌥⌃
        XCTAssertEqual(result, "\u{2318}\u{21E7}V")
    }

    func testDisplayFormatterCmdOptionV() {
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey)
        )
        // macOS conventional order: ⌘⇧⌥⌃ → ⌘⌥V
        XCTAssertEqual(result, "\u{2318}\u{2325}V")
    }

    func testDisplayFormatterControlOptionV() {
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: 9,
            carbonModifiers: UInt32(controlKey | optionKey)
        )
        // macOS conventional order: ⌘⇧⌥⌃ → ⌥⌃V
        XCTAssertEqual(result, "\u{2325}\u{2303}V")
    }

    func testDisplayFormatterCmdShiftSpace() {
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: 49,   // kVK_Space
            carbonModifiers: UInt32(cmdKey | shiftKey)
        )
        XCTAssertEqual(result, "\u{2318}\u{21E7}Space")
    }

    func testDisplayFormatterReturn() {
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: 36,   // kVK_Return
            carbonModifiers: UInt32(cmdKey)
        )
        XCTAssertEqual(result, "\u{2318}\u{21A9}")
    }

    func testDisplayFormatterUnknownKey() {
        let code: UInt32 = 255
        let result = ShortcutDisplayFormatter.displayString(
            keyCode: code,
            carbonModifiers: UInt32(cmdKey)
        )
        XCTAssertTrue(result.contains("Key 255"), "Got: \(result)")
    }

    func testDisplayFormatterDefinitionConvenience() {
        let def = ShortcutDisplayFormatter.definition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | shiftKey)
        )
        XCTAssertEqual(def, ShortcutDefinition.defaultQuickSwitcher)
    }

    // MARK: - ShortcutValidator

    func testValidatorAcceptsCmdOptionV() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        XCTAssertEqual(ShortcutValidator.validate(shortcut), .valid)
    }

    func testValidatorAcceptsControlOptionV() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(controlKey | optionKey),
            displayString: "\u{2303}\u{2325}V"
        )
        XCTAssertEqual(ShortcutValidator.validate(shortcut), .valid)
    }

    func testValidatorAcceptsCmdShiftOptionV() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | shiftKey | optionKey),
            displayString: "\u{2318}\u{21E7}\u{2325}V"
        )
        XCTAssertEqual(ShortcutValidator.validate(shortcut), .valid)
    }

    func testValidatorRejectsShiftV() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(shiftKey),
            displayString: "\u{21E7}V"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Shift"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorRejectsCmdV() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}V"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Paste"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorRejectsCmdQ() {
        let shortcut = ShortcutDefinition(
            keyCode: 12,   // kVK_ANSI_Q
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}Q"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Quit"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorRejectsCmdW() {
        let shortcut = ShortcutDefinition(
            keyCode: 13,   // kVK_ANSI_W
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}W"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Close Window"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorRejectsCmdTab() {
        let shortcut = ShortcutDefinition(
            keyCode: 48,   // kVK_Tab
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}\u{21E5}"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("App Switcher"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorRejectsCmdSpace() {
        let shortcut = ShortcutDefinition(
            keyCode: 49,   // kVK_Space
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}Space"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Spotlight"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidatorWarnsCmdShiftV() {
        let shortcut = ShortcutDefinition.defaultQuickSwitcher
        let result = ShortcutValidator.validate(shortcut)
        if case .warning(let msg) = result {
            XCTAssertTrue(msg.contains("Paste and Match Style"))
        } else {
            XCTFail("Expected .warning, got \\(result)")
        }
    }

    func testValidatorRejectsPlainKey() {
        let shortcut = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: 0,
            displayString: "V"
        )
        let result = ShortcutValidator.validate(shortcut)
        if case .invalid(let msg) = result {
            XCTAssertTrue(msg.contains("Command, Option, or Control"))
        } else {
            XCTFail("Expected .invalid, got \\(result)")
        }
    }

    func testValidationResultEquatable() {
        let a: ShortcutValidationResult = .valid
        let b: ShortcutValidationResult = .valid
        let c: ShortcutValidationResult = .invalid("bad")
        let d: ShortcutValidationResult = .invalid("bad")

        XCTAssertEqual(a, b)
        XCTAssertEqual(c, d)
        XCTAssertNotEqual(a, c)
    }

    // MARK: - SettingsManager Shortcut Persistence

    func testSettingsManagerDefaultShortcut() {
        let suite = "test-shortcut-default-\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)

        XCTAssertEqual(settings.globalShortcut, .defaultQuickSwitcher)
    }

    func testSettingsManagerShortcutPersists() {
        let suite = "test-shortcut-persist-\\(UUID().uuidString)"
        let defaults1 = UserDefaults(suiteName: suite)!
        let settings1 = SettingsManager(defaults: defaults1)

        let custom = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        settings1.globalShortcut = custom

        // Read back from a fresh instance
        let defaults2 = UserDefaults(suiteName: suite)!
        let settings2 = SettingsManager(defaults: defaults2)

        XCTAssertEqual(settings2.globalShortcut, custom)
    }

    func testSettingsManagerCorruptedShortcutFallsBackToDefault() {
        let suite = "test-shortcut-corrupt-\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!

        // Write corrupted JSON data
        defaults.set(Data([0xFF, 0xFE, 0x00]), forKey: "globalShortcut")

        let settings = SettingsManager(defaults: defaults)

        XCTAssertEqual(settings.globalShortcut, .defaultQuickSwitcher)
    }

    func testSettingsManagerResetGlobalShortcutToDefault() {
        let suite = "test-shortcut-reset-\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)

        // Set a custom shortcut
        let custom = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        settings.globalShortcut = custom
        XCTAssertEqual(settings.globalShortcut, custom)

        // Reset
        settings.resetGlobalShortcutToDefault()

        XCTAssertEqual(settings.globalShortcut, .defaultQuickSwitcher)
    }

    func testResetAllSettingsClearsShortcut() {
        let suite = "test-resetall-shortcut-\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)

        let custom = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        settings.globalShortcut = custom
        settings.resetAllSettings()

        // After resetAllSettings, the shortcut key is removed; reading back
        // should return the default.
        XCTAssertEqual(settings.globalShortcut, .defaultQuickSwitcher)
    }

    // MARK: - PreferencesViewModel Shortcut Integration

    func testViewModelInitPopulatesShortcutFromSettings() {
        let suite = "test-vm-shortcut-\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)

        let custom = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )
        settings.globalShortcut = custom

        let store = SavedHistoryStore.makeInMemory()
        let vm = PreferencesViewModel(
            settings: settings,
            savedStore: store,
            sessionItemCount: 0,
            axTrustedProvider: { false },
            loginItemEnabledProvider: { false },
            loginItemSetter: { _ in },
            storageStatusProvider: {
                StorageStatus(
                    applicationSupportURL: URL(fileURLWithPath: "/tmp"),
                    savedHistoryStoreURL: URL(fileURLWithPath: "/tmp/SavedHistory.store"),
                    savedHistoryStoreExists: false,
                    savedHistorySizeBytes: 0,
                    formattedSavedHistorySize: "0 B"
                )
            }
        )

        XCTAssertEqual(vm.globalShortcut, custom)
    }

    func testViewModelSetGlobalShortcutValidDelegatesToCallback() {
        let settings = makeSettings()
        let store = SavedHistoryStore.makeInMemory()
        let vm = makeViewModel(settings: settings, savedStore: store)

        let custom = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey | optionKey),
            displayString: "\u{2318}\u{2325}V"
        )

        var received: ShortcutDefinition?
        vm.onSetGlobalShortcut = { received = $0 }

        vm.setGlobalShortcut(custom)

        XCTAssertEqual(received, custom)
        XCTAssertNil(vm.shortcutError)
        XCTAssertNil(vm.shortcutWarning)
    }

    func testViewModelSetGlobalShortcutInvalidShowsErrorAndDoesNotDelegate() {
        let settings = makeSettings()
        let store = SavedHistoryStore.makeInMemory()
        let vm = makeViewModel(settings: settings, savedStore: store)

        let bad = ShortcutDefinition(
            keyCode: 9,
            carbonModifiers: UInt32(cmdKey),
            displayString: "\u{2318}V"
        )

        var called = false
        vm.onSetGlobalShortcut = { _ in called = true }

        vm.setGlobalShortcut(bad)

        XCTAssertFalse(called, "Cmd+V should NOT be committed")
        XCTAssertNotNil(vm.shortcutError)
        XCTAssertTrue(vm.shortcutError?.contains("Paste") ?? false)
    }

    func testViewModelSetGlobalShortcutWarningStillDelegates() {
        let settings = makeSettings()
        let store = SavedHistoryStore.makeInMemory()
        let vm = makeViewModel(settings: settings, savedStore: store)

        let warned = ShortcutDefinition.defaultQuickSwitcher

        var received: ShortcutDefinition?
        vm.onSetGlobalShortcut = { received = $0 }

        vm.setGlobalShortcut(warned)

        XCTAssertEqual(received, warned)
        XCTAssertNotNil(vm.shortcutWarning)
        XCTAssertTrue(vm.shortcutWarning?.contains("Paste and Match Style") ?? false)
        XCTAssertNil(vm.shortcutError)
    }

    func testViewModelResetGlobalShortcutDelegates() {
        let settings = makeSettings()
        let store = SavedHistoryStore.makeInMemory()
        let vm = makeViewModel(settings: settings, savedStore: store)

        var called = false
        vm.onResetGlobalShortcut = { called = true }

        vm.resetGlobalShortcutToDefault()

        XCTAssertTrue(called)
        XCTAssertNil(vm.shortcutError)
        XCTAssertNil(vm.shortcutWarning)
    }

    // MARK: - Helpers

    private func makeSettings() -> SettingsManager {
        SettingsManager(defaults: UserDefaults(suiteName: "test-\\(UUID().uuidString)")!)
    }

    private func makeViewModel(
        settings: SettingsManager,
        savedStore: SavedHistoryStore
    ) -> PreferencesViewModel {
        PreferencesViewModel(
            settings: settings,
            savedStore: savedStore,
            sessionItemCount: 0,
            axTrustedProvider: { false },
            axDiagnosticProvider: {
                AccessibilityDiagnosticSnapshot(
                    isTrusted: false,
                    bundleIdentifier: "com.local.clipboard-manager-all-in-one",
                    executablePath: "/tmp/fake/path",
                    bundlePath: "/tmp/fake/path",
                    codeSignatureSummary: "Ad-hoc (assumed)",
                    isAdHocSigned: true,
                    isDeveloperIDSigned: false,
                    isAppleDevelopmentSigned: false
                )
            },
            loginItemEnabledProvider: { false },
            loginItemSetter: { _ in },
            storageStatusProvider: {
                StorageStatus(
                    applicationSupportURL: URL(fileURLWithPath: "/tmp"),
                    savedHistoryStoreURL: URL(fileURLWithPath: "/tmp/SavedHistory.store"),
                    savedHistoryStoreExists: false,
                    savedHistorySizeBytes: 0,
                    formattedSavedHistorySize: "0 B"
                )
            }
        )
    }
}
