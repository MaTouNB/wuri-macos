import SwiftUI

extension ItemAccent {
    var color: Color {
        switch self {
        case .blue: .blue
        case .cyan: .cyan
        case .purple: .purple
        case .orange: .orange
        case .green: .green
        case .pink: .pink
        case .gray: .gray
        }
    }
}

struct ItemIconView: View {
    let iconName: String
    let accent: ItemAccent
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: iconName)
            .font(.system(size: size * 0.43, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(accent.color)
            .frame(width: size, height: size)
            .background(
                accent.color.opacity(0.12),
                in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
