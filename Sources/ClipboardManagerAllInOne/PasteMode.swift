import Foundation

/// Controls whether selecting an item from the Quick Switcher
/// copies only, or also simulates a Cmd+V paste into the previous app.
///
/// Default is `.copyOnly`. Direct paste requires Accessibility permission.
enum PasteMode: String, Codable, Sendable {
    case copyOnly
    case pasteDirectly

    var displayName: String {
        switch self {
        case .copyOnly:    return "Copy Only"
        case .pasteDirectly: return "Automatic Paste"
        }
    }
}
