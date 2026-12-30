import SwiftUI

public struct StatusHeaderView: View {
    public let text: String
    public let isProtectionOff: Bool
    public let isBlocked: Bool
    public let onRestoreProtection: (() -> Void)?

    public init(
        text: String,
        isProtectionOff: Bool,
        isBlocked: Bool,
        onRestoreProtection: (() -> Void)? = nil
    ) {
        self.text = text
        self.isProtectionOff = isProtectionOff
        self.isBlocked = isBlocked
        self.onRestoreProtection = onRestoreProtection
    }

    public var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DS.Space.x3) {
                HStack {
                    DSBadge(
                        isProtectionOff ? "Protection off" : (isBlocked ? "Blocked" : "Open"),
                        variant: isProtectionOff ? .danger : (isBlocked ? .warning : .success)
                    )
                    Spacer()
                }
                Text(text)
                    .font(DS.Typography.title)
                    .foregroundStyle(DSAdaptive.foreground)
                    .accessibilityAddTraits(.isHeader)

                if isProtectionOff, let onRestoreProtection {
                    DSButton("Restore protection", variant: .destructive) {
                        onRestoreProtection()
                    }
                }
            }
        }
    }
}
