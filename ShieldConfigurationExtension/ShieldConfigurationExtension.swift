import ManagedSettings
import ManagedSettingsUI
import UIKit
import Foundation
import AppBlockerCore

/// Custom shield UI shown when a blocked app or site is opened during a focus
/// session or schedule. Original AppBlocker copy and visuals only.
@objc(AppBlockerShieldConfiguration)
final class AppBlockerShieldConfiguration: ShieldConfigurationDataSource {
    private let engine = FocusSessionEngine()

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfiguration()
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration()
    }

    private func makeConfiguration() -> ShieldConfiguration {
        let session = loadSession()
        let now = Date()
        let title: String
        let subtitle: String
        let primary: String?
        let secondary: String?

        if let session, session.isActive {
            let remaining = session.phase == .onBreak
                ? engine.remainingBreakSeconds(session, now: now)
                : engine.remainingFocusSeconds(session, now: now)
            let clock = FocusSessionSnapshot.formatClock(remaining)
            if session.phase == .onBreak {
                title = "Break in progress"
                subtitle = "\(clock) left · then focus resumes"
                primary = nil
                secondary = "OK"
            } else {
                title = "\(clock) left in focus"
                subtitle = AppConstants.calmLine(for: session.id)
                primary = engine.canStartBreak(session, now: now) ? "Take a break" : nil
                secondary = "Close"
            }
        } else {
            title = "Blocked for now"
            subtitle = "This stays unavailable until your schedule ends."
            primary = nil
            secondary = "OK"
        }

        let background = UIColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1)
        let amber = UIColor(red: 0.96, green: 0.72, blue: 0.26, alpha: 1)
        let mint = UIColor(red: 0.45, green: 0.86, blue: 0.75, alpha: 1)

        return ShieldConfiguration(
            backgroundBlurStyle: .systemThickMaterialDark,
            backgroundColor: background,
            icon: UIImage(systemName: "circle.hexagongrid.fill"),
            title: ShieldConfiguration.Label(text: title, color: .white),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: UIColor.white.withAlphaComponent(0.75)),
            primaryButtonLabel: primary.map { ShieldConfiguration.Label(text: $0, color: .black) },
            primaryButtonBackgroundColor: primary != nil ? mint : nil,
            secondaryButtonLabel: secondary.map { ShieldConfiguration.Label(text: $0, color: amber) }
        )
    }

    private func loadSession() -> FocusSessionSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID) else { return nil }
        return FocusSessionStore(defaults: defaults).reconcileAndPersist(now: Date())
    }
}
