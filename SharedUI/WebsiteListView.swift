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
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            HStack {
                DSSectionHeader("Websites", systemImage: "globe")
                Spacer(minLength: DS.Space.x2)
                if let onChooseFromSystem {
                    Button(action: onChooseFromSystem) {
                        Label("Choose", systemImage: "plus.circle")
                            .font(DS.Typography.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, DS.Space.x3)
                            .padding(.vertical, DS.Space.x2)
                    }
                    .dsGlass(cornerRadius: DS.Radius.full, interactive: true)
                    .accessibilityLabel("Choose websites from system picker")
                }
            }

            if let pickerSummary, !pickerSummary.isEmpty {
                Text(pickerSummary)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
            }

            HStack(spacing: DS.Space.x2) {
                DSInput("example.com", text: $draftDomain)
                    .textInputAutocapitalizationCompat()
                    .accessibilityLabel("Website domain")
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                        .frame(width: 44, height: 44)
                }
                .dsGlass(cornerRadius: DS.Radius.md, interactive: true)
                .accessibilityLabel("Add website")
            }

            if let validationMessage {
                Text(validationMessage)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.destructive)
                    .accessibilityLabel(validationMessage)
            }

            if websites.isEmpty && (pickerSummary == nil || pickerSummary?.isEmpty == true) {
                DSCard {
                    DSEmptyState(
                        title: "No websites yet",
                        message: "Add domains such as reddit.com. Subdomains are included automatically.",
                        systemImage: "globe"
                    )
                }
            } else if !websites.isEmpty {
                DSCard {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(websites.enumerated()), id: \.element) { index, domain in
                            HStack {
                                Image(systemName: "link")
                                    .foregroundStyle(DSAdaptive.mutedForeground)
                                    .accessibilityHidden(true)
                                Text(domain)
                                    .font(DS.Typography.body)
                                Spacer()
                                Button(role: .destructive) {
                                    onRemove(domain)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(DSAdaptive.mutedForeground)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove \(domain)")
                            }
                            .padding(.vertical, DS.Space.x3)
                            if index < websites.count - 1 {
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func textInputAutocapitalizationCompat() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
            .keyboardType(.URL)
            .autocorrectionDisabled()
        #else
        self
        #endif
    }
}
