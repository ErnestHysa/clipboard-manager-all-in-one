import AppKit

// Minimal entry point. NSApplication is set up manually rather than via SwiftUI App
// lifecycle for full control over activation policy and menu bar behavior in a
// Swift Package executable. The app runs as an accessory (LSUIElement = true),
// meaning no Dock icon appears.

@main
struct Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
