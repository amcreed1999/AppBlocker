import SwiftUI

#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// AppBlocker design tokens — calm, dark-first focus aesthetic.
///
/// Inspired by the *feel* of premium screen-time apps (soft depth, one focal
/// glow, generous type) without copying any third-party brand assets.
/// Prefer native SwiftUI controls; style through these tokens.
public enum DS {
    public enum Palette {
        // Dark-first surfaces
        public static let backgroundLight = Color(red: 0.95, green: 0.96, blue: 0.97)
        public static let backgroundDark = Color(red: 0.027, green: 0.031, blue: 0.039) // ~#07080A
        public static let surfaceLight = Color(red: 1.0, green: 1.0, blue: 1.0)
        public static let surfaceDark = Color(red: 0.09, green: 0.10, blue: 0.12)
        public static let elevatedLight = Color(red: 0.98, green: 0.985, blue: 0.99)
        public static let elevatedDark = Color(red: 0.13, green: 0.14, blue: 0.16)

        public static let foregroundLight = Color(red: 0.08, green: 0.09, blue: 0.11)
        public static let foregroundDark = Color(red: 0.96, green: 0.97, blue: 0.98)
        public static let mutedForegroundLight = Color(red: 0.40, green: 0.43, blue: 0.48)
        public static let mutedForegroundDark = Color(red: 0.62, green: 0.66, blue: 0.70)

        public static let borderLight = Color(red: 0.86, green: 0.88, blue: 0.90)
        public static let borderDark = Color(red: 0.22, green: 0.24, blue: 0.28)

        /// Soft mint — AppBlocker’s calm accent (distinct from dusty blues).
        public static let accentLight = Color(red: 0.12, green: 0.55, blue: 0.48)
        public static let accentDark = Color(red: 0.45, green: 0.86, blue: 0.74) // ~#73DBC0
        public static let accentMutedLight = Color(red: 0.78, green: 0.93, blue: 0.88)
        public static let accentMutedDark = Color(red: 0.12, green: 0.28, blue: 0.24)

        /// Warm amber for “blocking now”.
        public static let blockedLight = Color(red: 0.78, green: 0.48, blue: 0.08)
        public static let blockedDark = Color(red: 0.96, green: 0.72, blue: 0.28)

        public static let dangerLight = Color(red: 0.78, green: 0.22, blue: 0.28)
        public static let dangerDark = Color(red: 0.95, green: 0.42, blue: 0.45)
        public static let successLight = Color(red: 0.14, green: 0.55, blue: 0.40)
        public static let successDark = Color(red: 0.40, green: 0.82, blue: 0.62)

        // Atmosphere wash (radial / linear accents — not brand assets)
        public static let washTeal = Color(red: 0.20, green: 0.55, blue: 0.48).opacity(0.35)
        public static let washAmber = Color(red: 0.85, green: 0.55, blue: 0.15).opacity(0.28)
        public static let washRose = Color(red: 0.70, green: 0.25, blue: 0.35).opacity(0.30)
        public static let washMistLight = Color(red: 0.70, green: 0.85, blue: 0.82).opacity(0.45)
    }

    public enum Space {
        public static let x1: CGFloat = 4
        public static let x2: CGFloat = 8
        public static let x3: CGFloat = 12
        public static let x4: CGFloat = 16
        public static let x5: CGFloat = 20
        public static let x6: CGFloat = 24
        public static let x8: CGFloat = 32
        public static let x10: CGFloat = 40
        public static let x12: CGFloat = 48
    }

    public enum Radius {
        public static let sm: CGFloat = 10
        public static let md: CGFloat = 14
        public static let lg: CGFloat = 20
        public static let xl: CGFloat = 28
        public static let full: CGFloat = 999
    }

    public enum Typography {
        /// Hero status line — large, confident, Dynamic Type friendly.
        public static let display = Font.system(.largeTitle, design: .rounded).weight(.bold)
        public static let largeTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
        public static let title = Font.system(.title2, design: .rounded).weight(.semibold)
        public static let title3 = Font.system(.title3, design: .rounded).weight(.semibold)
        public static let headline = Font.system(.headline, design: .rounded)
        public static let body = Font.system(.body, design: .rounded)
        public static let callout = Font.system(.callout, design: .rounded)
        public static let caption = Font.system(.caption, design: .rounded)
        public static let caption2 = Font.system(.caption2, design: .rounded)
        public static let mono = Font.system(.body, design: .monospaced)
    }

    public enum Motion {
        public static let gentle = Animation.easeInOut(duration: 1.8).repeatForever(autoreverses: true)
        public static let soft = Animation.easeInOut(duration: 0.35)
    }
}

public extension View {
    /// Screen chrome: body font, tint, atmosphere-friendly background.
    func dsScreen() -> some View {
        self
            .font(DS.Typography.body)
            .foregroundStyle(DSAdaptive.foreground)
            .tint(DSAdaptive.accent)
            .background {
                DSAtmosphereBackground(mood: .idle)
                    .ignoresSafeArea()
            }
    }

    func dsScreen(mood: DSAtmosphereMood) -> some View {
        self
            .font(DS.Typography.body)
            .foregroundStyle(DSAdaptive.foreground)
            .tint(DSAdaptive.accent)
            .background {
                DSAtmosphereBackground(mood: mood)
                    .ignoresSafeArea()
            }
    }
}

public enum DSAdaptive {
    public static var background: Color {
        Color(light: DS.Palette.backgroundLight, dark: DS.Palette.backgroundDark)
    }

    public static var surface: Color {
        Color(light: DS.Palette.surfaceLight, dark: DS.Palette.surfaceDark)
    }

    public static var elevated: Color {
        Color(light: DS.Palette.elevatedLight, dark: DS.Palette.elevatedDark)
    }

    public static var foreground: Color {
        Color(light: DS.Palette.foregroundLight, dark: DS.Palette.foregroundDark)
    }

    public static var card: Color {
        Color(light: DS.Palette.surfaceLight.opacity(0.72), dark: DS.Palette.surfaceDark.opacity(0.72))
    }

    public static var accent: Color {
        Color(light: DS.Palette.accentLight, dark: DS.Palette.accentDark)
    }

    public static var accentMuted: Color {
        Color(light: DS.Palette.accentMutedLight, dark: DS.Palette.accentMutedDark)
    }

    public static var primary: Color { accent }
    public static var primaryForeground: Color {
        Color(light: .white, dark: DS.Palette.backgroundDark)
    }

    public static var muted: Color {
        Color(light: DS.Palette.elevatedLight, dark: DS.Palette.elevatedDark)
    }

    public static var mutedForeground: Color {
        Color(light: DS.Palette.mutedForegroundLight, dark: DS.Palette.mutedForegroundDark)
    }

    public static var border: Color {
        Color(light: DS.Palette.borderLight, dark: DS.Palette.borderDark)
    }

    public static var blocked: Color {
        Color(light: DS.Palette.blockedLight, dark: DS.Palette.blockedDark)
    }

    public static var destructive: Color {
        Color(light: DS.Palette.dangerLight, dark: DS.Palette.dangerDark)
    }

    public static var warning: Color { blocked }
    public static var success: Color {
        Color(light: DS.Palette.successLight, dark: DS.Palette.successDark)
    }
}

public extension Color {
    init(light: Color, dark: Color) {
        #if canImport(UIKit) && !os(watchOS)
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(dark)
                : UIColor(light)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(dark)
                : NSColor(light)
        }))
        #else
        self = light
        #endif
    }
}
