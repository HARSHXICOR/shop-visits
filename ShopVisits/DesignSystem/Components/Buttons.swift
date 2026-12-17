import SwiftUI

/// The one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.s)
            .frame(maxWidth: .infinity, minHeight: Size.button)
            .foregroundStyle(isEnabled ? Color.onBrand : Color.secondary)
            .background(isEnabled ? Color.brand : Color(.systemFill), in: .rect(cornerRadius: Radius.control))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { .init() }
}

/// Colours come from Google's sign-in branding rules, not from our palette.
struct GoogleButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let isDark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: Radius.control)
        HStack(spacing: Spacing.m) {
            Image(.googleG)
                .resizable()
                .frame(width: Spacing.l, height: Spacing.l)
                .accessibilityHidden(true)
            configuration.label.font(.headline)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: .infinity, minHeight: Size.button)
        .foregroundStyle(isDark ? Color(hex: 0xE3E3E3) : Color(hex: 0x1F1F1F))
        .background(isDark ? Color(hex: 0x131314) : .white, in: shape)
        .overlay(shape.strokeBorder(isDark ? Color(hex: 0x8E918F) : Color(hex: 0x747775)))
        .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
