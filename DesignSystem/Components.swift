import SwiftUI

// MARK: - Liquid Glass helpers

/// Applies Liquid Glass when transparency is allowed; falls back to a solid soft surface.
public struct DSGlassBackground: ViewModifier {
    public var cornerRadius: CGFloat
    public var interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(cornerRadius: CGFloat = DS.Radius.lg, interactive: Bool = false) {
        self.cornerRadius = cornerRadius
        self.interactive = interactive
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if reduceTransparency {
                content
                    .background(DSAdaptive.elevated, in: shape)
                    .overlay { shape.strokeBorder(DSAdaptive.border.opacity(0.6), lineWidth: 1) }
            } else {
                content
                    .glassEffect(
                        interactive ? .regular.interactive() : .regular,
                        in: shape
                    )
            }
        }
    }
}

public extension View {
    /// Floating chrome / toolbar-style glass (HIG: prefer glass on chrome, not dense lists).
    func dsGlass(cornerRadius: CGFloat = DS.Radius.lg, interactive: Bool = false) -> some View {
        modifier(DSGlassBackground(cornerRadius: cornerRadius, interactive: interactive))
    }
}

// MARK: - Button

public enum DSButtonVariant: Sendable {
    case primary
    case secondary
    case outline
    case ghost
    case destructive
}

public enum DSButtonSize: Sendable {
    case sm, md, lg

    var vertical: CGFloat {
        switch self {
        case .sm: DS.Space.x2
        case .md: DS.Space.x3
        case .lg: DS.Space.x4
        }
    }

    var horizontal: CGFloat {
        switch self {
        case .sm: DS.Space.x3
        case .md: DS.Space.x5
        case .lg: DS.Space.x6
        }
    }

    var font: Font {
        switch self {
        case .sm: DS.Typography.caption
        case .md: DS.Typography.callout
        case .lg: DS.Typography.headline
        }
    }
}

public struct DSButton: View {
    private let title: String
    private let variant: DSButtonVariant
    private let size: DSButtonSize
    private let action: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(
        _ title: String,
        variant: DSButtonVariant = .primary,
        size: DSButtonSize = .md,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.variant = variant
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(size.font)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, size.vertical)
                .padding(.horizontal, size.horizontal)
        }
        .buttonStyle(DSButtonStyle(variant: variant, reduceTransparency: reduceTransparency))
    }
}

private struct DSButtonStyle: ButtonStyle {
    let variant: DSButtonVariant
    let reduceTransparency: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
        configuration.label
            .foregroundStyle(foreground)
            .background {
                if variant == .primary || variant == .destructive {
                    shape.fill(background.opacity(configuration.isPressed ? 0.85 : 1))
                } else if variant == .secondary {
                    if reduceTransparency {
                        shape.fill(DSAdaptive.muted)
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
            }
            .overlay {
                if variant == .outline {
                    shape.strokeBorder(DSAdaptive.border, lineWidth: 1)
                }
            }
            .clipShape(shape)
    }

    private var foreground: Color {
        switch variant {
        case .primary: DSAdaptive.primaryForeground
        case .secondary, .outline, .ghost: DSAdaptive.foreground
        case .destructive: .white
        }
    }

    private var background: Color {
        switch variant {
        case .primary: DSAdaptive.accent
        case .secondary: DSAdaptive.muted
        case .outline, .ghost: .clear
        case .destructive: DSAdaptive.destructive
        }
    }
}

// MARK: - Card

public struct DSCard<Content: View>: View {
    private let content: Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
        content
            .padding(DS.Space.x5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if reduceTransparency {
                    shape.fill(DSAdaptive.elevated)
                } else {
                    shape.fill(.thinMaterial)
                    shape.fill(DSAdaptive.card)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(DSAdaptive.border.opacity(0.55), lineWidth: 1)
            }
    }
}

// MARK: - Section header

public struct DSSectionHeader: View {
    private let title: String
    private let systemImage: String?

    public init(_ title: String, systemImage: String? = nil) {
        self.title = title
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: DS.Space.x2) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(DS.Typography.callout)
                    .foregroundStyle(DSAdaptive.accent)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(DS.Typography.headline)
                .foregroundStyle(DSAdaptive.foreground)
            Spacer(minLength: 0)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Badge

public enum DSBadgeVariant: Sendable {
    case neutral
    case success
    case warning
    case danger
}

public struct DSBadge: View {
    private let text: String
    private let variant: DSBadgeVariant

    public init(_ text: String, variant: DSBadgeVariant = .neutral) {
        self.text = text
        self.variant = variant
    }

    public var body: some View {
        Text(text)
            .font(DS.Typography.caption)
            .fontWeight(.semibold)
            .padding(.horizontal, DS.Space.x3)
            .padding(.vertical, DS.Space.x1 + 2)
            .foregroundStyle(foreground)
            .background(background.opacity(0.22))
            .overlay {
                Capsule().strokeBorder(foreground.opacity(0.35), lineWidth: 1)
            }
            .clipShape(Capsule())
            .accessibilityLabel(text)
    }

    private var foreground: Color {
        switch variant {
        case .neutral: DSAdaptive.mutedForeground
        case .success: DSAdaptive.success
        case .warning: DSAdaptive.blocked
        case .danger: DSAdaptive.destructive
        }
    }

    private var background: Color { foreground }
}

// MARK: - Switch row

public struct DSSwitchRow: View {
    private let title: String
    private let subtitle: String?
    @Binding private var isOn: Bool

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DS.Typography.body)
                    .foregroundStyle(DSAdaptive.foreground)
                if let subtitle {
                    Text(subtitle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(DSAdaptive.mutedForeground)
                }
            }
        }
        .tint(DSAdaptive.accent)
    }
}

// MARK: - Input

public struct DSInput: View {
    private let placeholder: String
    @Binding private var text: String

    public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self._text = text
    }

    public var body: some View {
        TextField(placeholder, text: $text)
            .font(DS.Typography.body)
            .padding(.horizontal, DS.Space.x4)
            .padding(.vertical, DS.Space.x3)
            .background(DSAdaptive.muted.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .strokeBorder(DSAdaptive.border.opacity(0.7), lineWidth: 1)
            }
    }
}

// MARK: - Empty state

public struct DSEmptyState: View {
    private let title: String
    private let message: String
    private let systemImage: String

    public init(title: String, message: String, systemImage: String = "app.dashed") {
        self.title = title
        self.message = message
        self.systemImage = systemImage
    }

    public var body: some View {
        VStack(spacing: DS.Space.x3) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .regular, design: .rounded))
                .foregroundStyle(DSAdaptive.accent.opacity(0.85))
                .symbolRenderingMode(.hierarchical)
                .accessibilityHidden(true)
            Text(title)
                .font(DS.Typography.headline)
                .foregroundStyle(DSAdaptive.foreground)
                .multilineTextAlignment(.center)
            Text(message)
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(DS.Space.x6)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - List row chrome

public struct DSListRow<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.vertical, DS.Space.x2)
    }
}

// MARK: - Weekday chip

public struct DSDayChip: View {
    public let label: String
    public let isSelected: Bool
    public let action: () -> Void

    public init(_ label: String, isSelected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(label)
                .font(DS.Typography.caption)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.x2 + 2)
                .foregroundStyle(isSelected ? DSAdaptive.primaryForeground : DSAdaptive.foreground)
                .background(isSelected ? DSAdaptive.accent : DSAdaptive.muted.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
