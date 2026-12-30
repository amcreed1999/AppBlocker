import SwiftUI

public struct StatusHeaderView: View {
    public let text: String
    public let isProtectionOff: Bool
    public let isBlocked: Bool
    public let onRestoreProtection: (() -> Void)?
    public var compact: Bool

    public init(
        text: String,
        isProtectionOff: Bool,
        isBlocked: Bool,
        onRestoreProtection: (() -> Void)? = nil,
        compact: Bool = false
    ) {
        self.text = text
        self.isProtectionOff = isProtectionOff
        self.isBlocked = isBlocked
        self.onRestoreProtection = onRestoreProtection
        self.compact = compact
    }

    private var mood: DSAtmosphereMood {
        .from(isBlocked: isBlocked, isProtectionOff: isProtectionOff)
    }

    public var body: some View {
        VStack(spacing: compact ? DS.Space.x4 : DS.Space.x6) {
            DSStatusOrb(mood: mood, size: compact ? 96 : 148)

            VStack(spacing: DS.Space.x3) {
                DSBadge(
                    isProtectionOff ? "Protection off" : (isBlocked ? "Blocked" : "Open"),
                    variant: isProtectionOff ? .danger : (isBlocked ? .warning : .success)
                )

                Text(text)
                    .font(compact ? DS.Typography.title : DS.Typography.display)
                    .foregroundStyle(DSAdaptive.foreground)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .lineLimit(3)
                    .accessibilityAddTraits(.isHeader)

                Text(subtitle)
                    .font(DS.Typography.callout)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                    .multilineTextAlignment(.center)
            }

            if isProtectionOff, let onRestoreProtection {
                DSButton("Restore protection", variant: .destructive, action: onRestoreProtection)
                    .frame(maxWidth: 280)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? DS.Space.x3 : DS.Space.x4)
        .accessibilityElement(children: .contain)
    }

    private var subtitle: String {
        if isProtectionOff {
            return "Screen Time access is needed to enforce blocks."
        }
        if isBlocked {
            return "Distractions stay unavailable until this window ends."
        }
        return "Blocking only runs during a schedule."
    }
}
