import SwiftUI

/// Shared visual tokens for the deliberately light macOS interface.
///
/// The root scene fixes the color scheme to light; semantic AppKit colors keep
/// contrast and system-accent behavior consistent within that appearance.
enum GuiwuDesign {
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let secondaryCanvas = Color(nsColor: .controlBackgroundColor)
    static let accent = Color(nsColor: .controlAccentColor)
    static let hairline = Color(nsColor: .separatorColor).opacity(0.5)
    static let cornerRadius: CGFloat = 12
}
