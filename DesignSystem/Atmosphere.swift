import SwiftUI

/// Mood for the soft atmospheric wash behind content.
public enum DSAtmosphereMood: Sendable, Equatable {
    case idle
    case blocking
    case protectionOff

    var wash: Color {
        switch self {
        case .idle: DS.Palette.washTeal
        case .blocking: DS.Palette.washAmber
        case .protectionOff: DS.Palette.washRose
        }
    }

    var orbTint: Color {
        switch self {
        case .idle: DSAdaptive.accent
        case .blocking: DSAdaptive.blocked
        case .protectionOff: DSAdaptive.destructive
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .idle: "Open — not blocking now"
        case .blocking: "Blocking now"
        case .protectionOff: "Protection off"
        }
    }
}

/// Soft near-black (or calm light) field with a gentle radial wash.
public struct DSAtmosphereBackground: View {
    public var mood: DSAtmosphereMood
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(mood: DSAtmosphereMood = .idle) {
        self.mood = mood
    }

    public var body: some View {
        ZStack {
            DSAdaptive.background

            if !reduceTransparency {
                RadialGradient(
                    colors: [
                        colorScheme == .dark ? mood.wash : DS.Palette.washMistLight,
                        .clear,
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: 420
                )
                .blur(radius: 8)

                RadialGradient(
                    colors: [
                        (colorScheme == .dark ? mood.wash : mood.wash.opacity(0.35)).opacity(0.55),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.85, y: 0.15),
                    startRadius: 10,
                    endRadius: 280
                )
            }
        }
        .animation(DS.Motion.soft, value: mood)
    }
}

/// Softly glowing status orb — AppBlocker’s focal glyph (not a third-party mark).
public struct DSStatusOrb: View {
    public var mood: DSAtmosphereMood
    public var size: CGFloat
    /// Soft pulse. Disable in MenuBarExtra / popovers so layout never jitters.
    public var animates: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var pulse = false

    public init(mood: DSAtmosphereMood, size: CGFloat = 148, animates: Bool = true) {
        self.mood = mood
        self.size = size
        self.animates = animates
    }

    public var body: some View {
        // Fixed outer frame so blur/scale never change the view's layout size.
        let canvas = size * 1.55
        ZStack {
            if !reduceTransparency {
                Circle()
                    .fill(mood.orbTint.opacity(0.22))
                    .frame(width: size * 1.35, height: size * 1.35)
                    .blur(radius: size * 0.18)
                    .scaleEffect(shouldPulse ? 1.05 : 1.0)
            }

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            mood.orbTint.opacity(0.95),
                            mood.orbTint.opacity(0.35),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(3, size * 0.045)
                )
                .frame(width: size, height: size)
                .shadow(color: mood.orbTint.opacity(reduceTransparency ? 0 : 0.45), radius: 18, y: 4)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            mood.orbTint.opacity(0.28),
                            mood.orbTint.opacity(0.05),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.5
                    )
                )
                .frame(width: size * 0.78, height: size * 0.78)

            Image(systemName: symbolName)
                .font(.system(size: size * 0.22, weight: .medium, design: .rounded))
                .foregroundStyle(mood.orbTint)
                .symbolRenderingMode(.hierarchical)
        }
        .frame(width: canvas, height: canvas)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mood.accessibilityLabel)
        .onAppear {
            guard animates, !reduceMotion else { return }
            withAnimation(DS.Motion.gentle) {
                pulse = true
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            guard animates else {
                pulse = false
                return
            }
            if reduced {
                pulse = false
            } else {
                withAnimation(DS.Motion.gentle) { pulse = true }
            }
        }
        .onChange(of: animates) { _, enabled in
            if !enabled { pulse = false }
        }
    }

    private var shouldPulse: Bool {
        animates && pulse && !reduceMotion
    }

    private var symbolName: String {
        // Keep the same filled glyph across moods so metrics stay stable in compact UI.
        switch mood {
        case .idle: "shield.fill"
        case .blocking: "shield.fill"
        case .protectionOff: "shield.slash.fill"
        }
    }
}

extension DSAtmosphereMood {
    public static func from(isBlocked: Bool, isProtectionOff: Bool) -> DSAtmosphereMood {
        if isProtectionOff { return .protectionOff }
        if isBlocked { return .blocking }
        return .idle
    }
}
