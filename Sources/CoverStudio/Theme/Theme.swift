import SwiftUI

enum TheaterTheme {
    // Ground & surfaces
    static let bg = Color(hex: 0x0B0E13)
    static let surface = Color(hex: 0x151922)
    static let surfaceElevated = Color(hex: 0x1F2430)
    static let surfaceHover = Color(hex: 0x262C3B)

    // Borders
    static let border = Color(hex: 0x2A303D)
    static let borderSubtle = Color(hex: 0x1D222C)

    // Ink
    static let textPrimary = Color(hex: 0xE6E6E8)
    static let textSecondary = Color(hex: 0xA4A9B3)
    static let textDim = Color(hex: 0x6B7280)

    // Accents
    static let accent = Color(hex: 0xFFC857)
    static let accentInk = Color(hex: 0x0B0E13)
    static let secondaryAccent = Color(hex: 0x60A5FA)
    static let success = Color(hex: 0x34D399)
    static let danger = Color(hex: 0xF87171)

    // Radii
    static let cardRadius: CGFloat = 14
    static let controlRadius: CGFloat = 10
    static let pillRadius: CGFloat = 8
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct TheaterPrimaryButtonStyle: ButtonStyle {
    var isDisabled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(TheaterTheme.accentInk)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .fill(isDisabled ? TheaterTheme.accent.opacity(0.4) : (configuration.isPressed ? TheaterTheme.accent.opacity(0.85) : TheaterTheme.accent))
            )
            .scaleEffect(configuration.isPressed && !isDisabled ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct TheaterGhostButtonStyle: ButtonStyle {
    var highlighted: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(highlighted ? TheaterTheme.accent : TheaterTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .fill(configuration.isPressed ? TheaterTheme.surfaceHover : TheaterTheme.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .stroke(highlighted ? TheaterTheme.accent.opacity(0.75) : TheaterTheme.border, lineWidth: 1)
            )
    }
}

struct TheaterFieldModifier: ViewModifier {
    var focused: Bool = false

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(TheaterTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .fill(TheaterTheme.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .stroke(focused ? TheaterTheme.accent : TheaterTheme.border, lineWidth: 1)
            )
    }
}

extension View {
    func theaterField(focused: Bool = false) -> some View {
        modifier(TheaterFieldModifier(focused: focused))
    }
}
