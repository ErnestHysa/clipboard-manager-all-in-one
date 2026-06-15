import Foundation

/// Logical kind of a clipboard item, used for filtering and display.
enum ClipboardKind: String, Codable, Sendable {
    case plainText
    case richText
    case html
    case url
    case fileReference
    case image
    case pdf
    case color
    case mixed
    case unsupported
}
