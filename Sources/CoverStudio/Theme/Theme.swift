import AppKit
import SwiftUI

enum TheaterTheme {
    // Ground & surfaces
    static let bg = Color(hex: 0x0B0E13)
    static let bgNSColor = NSColor(srgbRed: 11.0 / 255.0, green: 14.0 / 255.0, blue: 19.0 / 255.0, alpha: 1.0)
    static let surface = Color(hex: 0x151922)
    static let surfaceElevated = Color(hex: 0x1F2430)
    static let surfaceHover = Color(hex: 0x262C3B)

    // Borders
    static let border = Color(hex: 0x2A303D)
    static let borderSubtle = Color(hex: 0x1D222C)

    // Ink
    static let textPrimary = Color(hex: 0xE6E6E8)
    static let textSecondary = Color(hex: 0xA4A9B3)
    static let textDim = Color(hex: 0x7C8492)

    // Accents
    static let accent = Color(hex: 0xFFC857)
    static let accentInk = Color(hex: 0x0B0E13)
    static let secondaryAccent = Color(hex: 0x60A5FA)
    static let success = Color(hex: 0x34D399)
    static let danger = Color(hex: 0xF87171)

    // Radii tokens (DESIGN.md: 14 / 10 / 8, plus 4 for tiny brand/thumb micro marks)
    static let cardRadius: CGFloat = 14
    static let controlRadius: CGFloat = 10
    static let pillRadius: CGFloat = 8
    static let microRadius: CGFloat = 4

    // Typography tracking (+0.02em for 11pt labels)
    static let labelTracking: CGFloat = 0.22

    // One-take spring motion tokens
    static let morphSpring = Animation.spring(response: 0.42, dampingFraction: 0.84)
    static let quickSpring = Animation.spring(response: 0.30, dampingFraction: 0.82)
    static let heroSpring = Animation.spring(response: 0.44, dampingFraction: 0.86)
}

struct AspectRatioGlyph: View {
    let aspect: CoverAspectRatio
    var maxSide: CGFloat = 14
    var color: Color = TheaterTheme.textSecondary
    var lineWidth: CGFloat = 1.35

    var body: some View {
        let size = aspect.glyphSize(maxSide: maxSide)
        RoundedRectangle(cornerRadius: 2.2)
            .stroke(color, lineWidth: lineWidth)
            .frame(width: size.width, height: size.height)
            .frame(width: maxSide + 2, height: maxSide + 2)
            .animation(TheaterTheme.quickSpring, value: aspect)
    }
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
    var height: CGFloat? = 36
    var minWidth: CGFloat? = nil
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(isEnabled ? TheaterTheme.accentInk : TheaterTheme.accentInk.opacity(0.55))
            .padding(.horizontal, 18)
            .padding(.vertical, height == nil ? 10 : 0)
            .frame(minWidth: minWidth)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .fill(
                        !isEnabled
                            ? TheaterTheme.accent.opacity(0.32)
                            : (pressed ? TheaterTheme.accent.opacity(0.85) : TheaterTheme.accent)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            .scaleEffect(pressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: pressed)
            .animation(.easeOut(duration: 0.14), value: isEnabled)
    }
}

struct TheaterGhostButtonStyle: ButtonStyle {
    var highlighted: Bool = false
    var height: CGFloat? = nil
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(
                !isEnabled
                    ? TheaterTheme.textDim
                    : (highlighted ? TheaterTheme.accent : TheaterTheme.textPrimary)
            )
            .opacity(isEnabled ? 1.0 : 0.45)
            .padding(.horizontal, 12)
            .padding(.vertical, height == nil ? 7 : 0)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .fill(
                        !isEnabled
                            ? TheaterTheme.surface
                            : (pressed ? TheaterTheme.surfaceHover : TheaterTheme.surfaceElevated)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .stroke(
                        !isEnabled
                            ? TheaterTheme.borderSubtle
                            : (highlighted ? TheaterTheme.accent.opacity(0.75) : TheaterTheme.border),
                        lineWidth: 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
            .scaleEffect(pressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: pressed)
            .animation(.easeOut(duration: 0.14), value: isEnabled)
    }
}

struct TheaterFieldModifier: ViewModifier {
    var focused: Bool = false
    var cornerRadius: CGFloat = TheaterTheme.pillRadius

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(TheaterTheme.textPrimary)
            .tint(TheaterTheme.accent)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(TheaterTheme.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(focused ? TheaterTheme.accent : TheaterTheme.border, lineWidth: focused ? 1.25 : 1)
            )
            .animation(.easeOut(duration: 0.14), value: focused)
    }
}

struct TheaterFieldContainerModifier: ViewModifier {
    var focused: Bool = false
    var cornerRadius: CGFloat = TheaterTheme.pillRadius
    var height: CGFloat? = nil
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 8

    func body(content: Content) -> some View {
        content
            .tint(TheaterTheme.accent)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, height == nil ? verticalPadding : 0)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(TheaterTheme.bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(focused ? TheaterTheme.accent : TheaterTheme.border, lineWidth: focused ? 1.25 : 1)
            )
            .animation(.easeOut(duration: 0.14), value: focused)
    }
}

extension View {
    func theaterField(focused: Bool = false, cornerRadius: CGFloat = TheaterTheme.pillRadius) -> some View {
        modifier(TheaterFieldModifier(focused: focused, cornerRadius: cornerRadius))
    }

    func theaterFieldContainer(
        focused: Bool = false,
        cornerRadius: CGFloat = TheaterTheme.pillRadius,
        height: CGFloat? = nil,
        horizontalPadding: CGFloat = 12,
        verticalPadding: CGFloat = 8
    ) -> some View {
        modifier(
            TheaterFieldContainerModifier(
                focused: focused,
                cornerRadius: cornerRadius,
                height: height,
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding
            )
        )
    }
}

struct TheaterSwitchToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.label
                .foregroundStyle(isEnabled ? TheaterTheme.textPrimary : TheaterTheme.textDim)
            Spacer(minLength: 8)
            Button {
                guard isEnabled else { return }
                withAnimation(.easeOut(duration: 0.16)) {
                    configuration.isOn.toggle()
                }
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? TheaterTheme.accent : TheaterTheme.surfaceHover)
                        .frame(width: 36, height: 20)
                        .overlay(
                            Capsule()
                                .stroke(
                                    configuration.isOn ? TheaterTheme.accent.opacity(0.9) : TheaterTheme.border,
                                    lineWidth: 1
                                )
                        )

                    Circle()
                        .fill(configuration.isOn ? TheaterTheme.accentInk : TheaterTheme.textPrimary)
                        .frame(width: 14, height: 14)
                        .padding(3)
                }
                .opacity(isEnabled ? 1.0 : 0.45)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(configuration.isOn ? "已开启" : "已关闭")
        }
    }
}

struct PopoverRowButton<Label: View>: View {
    var isSelected: Bool
    var action: () -> Void
    @ViewBuilder var label: () -> Label
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            label()
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                        .fill(
                            isHovered
                                ? TheaterTheme.surfaceHover
                                : (isSelected ? TheaterTheme.surfaceElevated : Color.clear)
                        )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
