import SwiftUI

#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// shadcn-inspired design tokens owned by AppBlocker.
///
/// ShadKit (MIT) was evaluated but not adopted: its package still targets
/// swift-tools-version 5.9 / iOS 17 / macOS 14, and this Linux CI environment
/// cannot verify a Swift 6 strict-concurrency build for iOS 26 / macOS 26.
/// AppBlocker therefore ships a small in-repo DesignSystem with the same
/// token-and-primitive approach.
public enum DS {
    /// Fallback palette used by `DSAdaptive` (no asset catalog required).
    public enum Palette {
        public static let backgroundLight = SwiftUI.Color(red: 1, green: 1, blue: 1)
        public static let backgroundDark = SwiftUI.Color(red: 0.09, green: 0.09, blue: 0.09)
        public static let foregroundLight = SwiftUI.Color(red: 0.09, green: 0.09, blue: 0.09)
        public static let foregroundDark = SwiftUI.Color(red: 0.98, green: 0.98, blue: 0.98)
        public static let primaryLight = SwiftUI.Color(red: 0.13, green: 0.13, blue: 0.13)
        public static let primaryDark = SwiftUI.Color(red: 0.98, green: 0.98, blue: 0.98)
        public static let mutedLight = SwiftUI.Color(red: 0.96, green: 0.96, blue: 0.96)
        public static let mutedDark = SwiftUI.Color(red: 0.17, green: 0.17, blue: 0.17)
        public static let mutedForegroundLight = SwiftUI.Color(red: 0.45, green: 0.45, blue: 0.45)
        public static let mutedForegroundDark = SwiftUI.Color(red: 0.63, green: 0.63, blue: 0.63)
        public static let borderLight = SwiftUI.Color(red: 0.90, green: 0.90, blue: 0.90)
        public static let borderDark = SwiftUI.Color(red: 0.27, green: 0.27, blue: 0.27)
        public static let destructive = SwiftUI.Color(red: 0.86, green: 0.15, blue: 0.15)
        public static let warning = SwiftUI.Color(red: 0.85, green: 0.47, blue: 0.02)
        public static let success = SwiftUI.Color(red: 0.13, green: 0.59, blue: 0.33)
    }

    public enum Space {
        public static let x1: CGFloat = 4
        public static let x2: CGFloat = 8
        public static let x3: CGFloat = 12
        public static let x4: CGFloat = 16
        public static let x5: CGFloat = 20
        public static let x6: CGFloat = 24
        public static let x8: CGFloat = 32
    }

    public enum Radius {
        public static let sm: CGFloat = 6
        public static let md: CGFloat = 8
        public static let lg: CGFloat = 12
        public static let full: CGFloat = 999
    }

    public enum Typography {
        public static let largeTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
        public static let title = Font.system(.title2, design: .rounded).weight(.semibold)
        public static let headline = Font.system(.headline, design: .rounded)
        public static let body = Font.system(.body, design: .rounded)
        public static let callout = Font.system(.callout, design: .rounded)
        public static let caption = Font.system(.caption, design: .rounded)
        public static let mono = Font.system(.body, design: .monospaced)
    }
}

public extension View {
    func dsScreen() -> some View {
        self
            .font(DS.Typography.body)
            .foregroundStyle(DSAdaptive.foreground)
            .tint(DSAdaptive.primary)
            .background(DSAdaptive.background.ignoresSafeArea())
    }
}

/// Adaptive colors that work without an asset catalog.
public enum DSAdaptive {
    public static var background: Color {
        Color(light: DS.Palette.backgroundLight, dark: DS.Palette.backgroundDark)
    }

    public static var foreground: Color {
        Color(light: DS.Palette.foregroundLight, dark: DS.Palette.foregroundDark)
    }

    public static var card: Color {
        Color(light: DS.Palette.backgroundLight, dark: DS.Palette.mutedDark)
    }

    public static var primary: Color {
        Color(light: DS.Palette.primaryLight, dark: DS.Palette.primaryDark)
    }

    public static var primaryForeground: Color {
        Color(light: DS.Palette.backgroundLight, dark: DS.Palette.backgroundDark)
    }

    public static var muted: Color {
        Color(light: DS.Palette.mutedLight, dark: DS.Palette.mutedDark)
    }

    public static var mutedForeground: Color {
        Color(light: DS.Palette.mutedForegroundLight, dark: DS.Palette.mutedForegroundDark)
    }

    public static var border: Color {
        Color(light: DS.Palette.borderLight, dark: DS.Palette.borderDark)
    }

    public static var destructive: Color { DS.Palette.destructive }
    public static var warning: Color { DS.Palette.warning }
    public static var success: Color { DS.Palette.success }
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
