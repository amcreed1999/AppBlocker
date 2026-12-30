import SwiftUI
import AppBlockerCore

public struct WebsiteListView: View {
    public let websites: [String]
    @Binding public var draftDomain: String
    public var validationMessage: String?
    public var onAdd: () -> Void
    public var onRemove: (String) -> Void
    public var pickerSummary: String?
    public var onChooseFromSystem: (() -> Void)?

    public init(
        websites: [String],
        draftDomain: Binding<String>,
        validationMessage: String? = nil,
        onAdd: @escaping () -> Void,
        onRemove: @escaping (String) -> Void,
        pickerSummary: String? = nil,
        onChooseFromSystem: (() -> Void)? = nil
    ) {
        self.websites = websites
        self._draftDomain = draftDomain
        self.validationMessage = validationMessage
        self.onAdd = onAdd
        self.onRemove = onRemove
        self.pickerSummary = pickerSummary
        self.onChooseFromSystem = onChooseFromSystem
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.x3) {
            HStack {
                Text("Websites")
                    .font(DS.Typography.headline)
                Spacer()
                if let onChooseFromSystem {
                    DSButton("Choose sites", variant: .secondary, size: .sm, action: onChooseFromSystem)
                        .frame(width: 130)
                }
            }

            if let pickerSummary, !pickerSummary.isEmpty {
                Text(pickerSummary)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
            }

            HStack(spacing: DS.Space.x2) {
                DSInput("example.com", text: $draftDomain)
                DSButton("Add", variant: .primary, size: .sm, action: onAdd)
                    .frame(width: 72)
            }

            if let validationMessage {
                Text(validationMessage)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.destructive)
            }

            if websites.isEmpty && (pickerSummary == nil || pickerSummary?.isEmpty == true) {
                DSEmptyState(
                    title: "No websites yet",
                    message: "Add domains such as reddit.com. Subdomains are included automatically.",
                    systemImage: "globe"
                )
            } else if !websites.isEmpty {
                DSCard {
                    VStack(alignment: .leading, spacing: DS.Space.x2) {
                        ForEach(websites, id: \.self) { domain in
                            HStack {
                                Text(domain)
                                    .font(DS.Typography.body)
                                Spacer()
                                DSButton("Remove", variant: .ghost, size: .sm) {
                                    onRemove(domain)
                                }
                                .frame(width: 88)
                            }
                        }
                    }
                }
            }
        }
    }
}
