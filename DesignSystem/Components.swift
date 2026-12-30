import SwiftUI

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
        case .md: DS.Space.x4
        case .lg: DS.Space.x5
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
        .buttonStyle(DSButtonStyle(variant: variant))
    }
}

private struct DSButtonStyle: ButtonStyle {
    let variant: DSButtonVariant

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .background(background.opacity(configuration.isPressed ? 0.85 : 1))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .overlay {
                if variant == .outline {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .strokeBorder(DSAdaptive.border, lineWidth: 1)
                }
            }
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
        case .primary: DSAdaptive.primary
        case .secondary: DSAdaptive.muted
        case .outline, .ghost: .clear
        case .destructive: DSAdaptive.destructive
        }
    }
}

// MARK: - Card

public struct DSCard<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(DS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DSAdaptive.card)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(DSAdaptive.border, lineWidth: 1)
            }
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
            .padding(.horizontal, DS.Space.x2)
            .padding(.vertical, DS.Space.x1)
            .foregroundStyle(foreground)
            .background(background)
            .clipShape(Capsule())
    }

    private var foreground: Color {
        switch variant {
        case .neutral: DSAdaptive.foreground
        case .success, .warning, .danger: .white
        }
    }

    private var background: Color {
        switch variant {
        case .neutral: DSAdaptive.muted
        case .success: DSAdaptive.success
        case .warning: DSAdaptive.warning
        case .danger: DSAdaptive.destructive
        }
    }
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
        .tint(DSAdaptive.primary)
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
            .padding(.horizontal, DS.Space.x3)
            .padding(.vertical, DS.Space.x3)
            .background(DSAdaptive.muted)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .strokeBorder(DSAdaptive.border, lineWidth: 1)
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
                .font(.system(size: 36, weight: .regular, design: .rounded))
                .foregroundStyle(DSAdaptive.mutedForeground)
            Text(title)
                .font(DS.Typography.headline)
                .foregroundStyle(DSAdaptive.foreground)
            Text(message)
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(DS.Space.x6)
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
