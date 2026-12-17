import SwiftUI

/// Always an icon and words, so the meaning never depends on colour.
struct StatusBadge: View {
    enum Tone {
        case success, warning, neutral

        var color: Color {
            switch self {
            case .success: .success
            case .warning: .warning
            case .neutral: .brand
            }
        }
    }

    static let backgroundOpacity = 0.12

    let text: String
    let systemImage: String
    let tone: Tone

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(text)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(tone.color)
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, Spacing.xs)
        .background(tone.color.opacity(Self.backgroundOpacity), in: .rect(cornerRadius: Radius.control))
    }
}
