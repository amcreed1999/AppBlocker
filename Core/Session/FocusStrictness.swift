import Foundation

/// How hard it is to leave an active focus session early.
public enum FocusStrictness: String, Codable, Sendable, CaseIterable, Equatable {
    /// End anytime with a single confirmation.
    case flexible
    /// End early only after a short wait + typed confirmation phrase.
    case deliberate
    /// Cannot end until the planned duration finishes. No breaks.
    case locked

    public var displayName: String {
        switch self {
        case .flexible: "Flexible"
        case .deliberate: "Deliberate"
        case .locked: "Locked"
        }
    }

    public var detail: String {
        switch self {
        case .flexible:
            return "End the session whenever you need to."
        case .deliberate:
            return "To end early, wait 10 seconds and type a confirmation phrase."
        case .locked:
            return "Stay until the timer finishes. Breaks are unavailable."
        }
    }

    public var allowsBreaks: Bool {
        self != .locked
    }

    public var allowsEarlyEnd: Bool {
        self != .locked
    }

    /// Seconds the user must wait before confirming an early end (deliberate only).
    public var earlyEndWaitSeconds: Int {
        switch self {
        case .flexible: 0
        case .deliberate: 10
        case .locked: 0
        }
    }

    public var confirmationPhrase: String? {
        switch self {
        case .deliberate: "end focus"
        case .flexible, .locked: nil
        }
    }
}
