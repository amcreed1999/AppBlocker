import SwiftUI
import AppBlockerCore

#if canImport(UIKit)
import UIKit
#endif

/// Shared start-session composer used on Home (iOS + Mac).
public struct FocusSessionStartCard: View {
    @Binding public var selectedPresetMinutes: Int?
    @Binding public var customMinutes: Int
    @Binding public var strictness: FocusStrictness
    @Binding public var maxBreaks: Int
    @Binding public var breakMinutes: Int
    public var canStart: Bool
    public var onStart: () -> Void

    public init(
        selectedPresetMinutes: Binding<Int?>,
        customMinutes: Binding<Int>,
        strictness: Binding<FocusStrictness>,
        maxBreaks: Binding<Int>,
        breakMinutes: Binding<Int>,
        canStart: Bool,
        onStart: @escaping () -> Void
    ) {
        self._selectedPresetMinutes = selectedPresetMinutes
        self._customMinutes = customMinutes
        self._strictness = strictness
        self._maxBreaks = maxBreaks
        self._breakMinutes = breakMinutes
        self.canStart = canStart
        self.onStart = onStart
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.x4) {
            DSSectionHeader("Focus session", systemImage: "timer")

            Text("Pick a length, then start. Blocks use your current apps and websites.")
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: DS.Space.x2) {
                ForEach(FocusSessionConfig.presetMinutes, id: \.self) { minutes in
                    presetButton(minutes)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Session length presets")

            HStack {
                Text("Custom")
                    .font(DS.Typography.callout)
                Spacer()
                Stepper(value: $customMinutes, in: 1...180, step: 5) {
                    Text("\(customMinutes) min")
                        .font(DS.Typography.callout.monospacedDigit())
                        .foregroundStyle(DSAdaptive.mutedForeground)
                }
                .onChange(of: customMinutes) { _, _ in
                    selectedPresetMinutes = nil
                }
            }

            VStack(alignment: .leading, spacing: DS.Space.x2) {
                Text("Strictness")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                Picker("Strictness", selection: $strictness) {
                    ForEach(FocusStrictness.allCases, id: \.self) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Session strictness")

                Text(strictness.detail)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if strictness.allowsBreaks {
                VStack(alignment: .leading, spacing: DS.Space.x2) {
                    Stepper(value: $maxBreaks, in: 0...6) {
                        Text("Breaks: \(maxBreaks)")
                            .font(DS.Typography.callout)
                    }
                    .accessibilityLabel("Number of breaks")
                    Stepper(value: $breakMinutes, in: 1...30) {
                        Text("Break length: \(breakMinutes) min")
                            .font(DS.Typography.callout)
                    }
                    .accessibilityLabel("Break length in minutes")
                }
            }

            DSButton(
                canStart ? "Start focus" : "Add apps or websites first",
                variant: .primary,
                size: .lg,
                action: onStart
            )
            .disabled(!canStart)
            .opacity(canStart ? 1 : 0.55)
            .accessibilityHint(canStart ? "Starts a timed focus session" : "Choose something to block first")
        }
        .padding(DS.Space.x4)
        .dsGlass(cornerRadius: DS.Radius.lg)
    }

    private func presetButton(_ minutes: Int) -> some View {
        let selected = selectedPresetMinutes == minutes
        return Button {
            selectedPresetMinutes = minutes
            customMinutes = minutes
        } label: {
            Text("\(minutes)m")
                .font(DS.Typography.headline.monospacedDigit())
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.x3)
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? DSAdaptive.background : DSAdaptive.foreground)
        .background(selected ? DSAdaptive.accent : DSAdaptive.elevated.opacity(0.5), in: Capsule())
        .accessibilityLabel("\(minutes) minutes")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Active session hero: glowing orb, progress ring, countdown, controls.
public struct FocusSessionActiveView: View {
    public var session: FocusSessionSnapshot
    public var now: Date
    public var engine: FocusSessionEngine
    public var onTakeBreak: () -> Void
    public var onEndFlexible: () -> Void
    public var onBeginDeliberateWait: () -> Void
    public var onCancelDeliberateWait: () -> Void
    public var onConfirmDeliberate: (String) -> Void
    @State private var confirmPhrase = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        session: FocusSessionSnapshot,
        now: Date,
        engine: FocusSessionEngine = FocusSessionEngine(),
        onTakeBreak: @escaping () -> Void,
        onEndFlexible: @escaping () -> Void,
        onBeginDeliberateWait: @escaping () -> Void,
        onCancelDeliberateWait: @escaping () -> Void,
        onConfirmDeliberate: @escaping (String) -> Void
    ) {
        self.session = session
        self.now = now
        self.engine = engine
        self.onTakeBreak = onTakeBreak
        self.onEndFlexible = onEndFlexible
        self.onBeginDeliberateWait = onBeginDeliberateWait
        self.onCancelDeliberateWait = onCancelDeliberateWait
        self.onConfirmDeliberate = onConfirmDeliberate
    }

    private var mood: DSAtmosphereMood {
        session.phase == .onBreak ? .idle : .blocking
    }

    private var progress: Double {
        engine.progress(session, now: now)
    }

    private var countdown: String {
        session.countdownLabel(now: now, engine: engine)
    }

    public var body: some View {
        VStack(spacing: DS.Space.x5) {
            ZStack {
                DSFocusProgressRing(progress: progress, tint: mood.orbTint, size: 200)
                DSStatusOrb(mood: mood, size: 132, animates: !reduceMotion)
                Text(countdown)
                    .font(DS.Typography.title.monospacedDigit())
                    .fontWeight(.semibold)
                    .foregroundStyle(DSAdaptive.foreground)
                    .accessibilityLabel(session.phase == .onBreak
                        ? "Break time remaining \(countdown)"
                        : "Focus time remaining \(countdown)")
            }
            .frame(height: 220)

            DSBadge(
                session.phase == .onBreak ? "On a break" : "Focusing",
                variant: session.phase == .onBreak ? .success : .warning
            )

            Text(session.phase == .onBreak
                 ? "Shields are lifted until the break ends."
                 : AppConstants.calmLine(for: session.id))
                .font(DS.Typography.callout)
                .foregroundStyle(DSAdaptive.mutedForeground)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Space.x4)

            Text("\(session.config.strictness.displayName) · \(session.breaksUsed)/\(session.config.effectiveMaxBreaks) breaks used")
                .font(DS.Typography.caption)
                .foregroundStyle(DSAdaptive.mutedForeground)

            controls
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Space.x4)
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: DS.Space.x3) {
            if engine.canStartBreak(session, now: now) {
                DSButton("Take a break", variant: .secondary, action: onTakeBreak)
                    .accessibilityHint("Lifts blocks for \(session.config.breakDurationSeconds / 60) minutes")
            }

            switch session.config.strictness {
            case .flexible:
                DSButton("End session", variant: .outline, action: onEndFlexible)
                    .accessibilityLabel("End focus session")
            case .deliberate:
                deliberateControls
            case .locked:
                EmptyView()
            }
        }
        .frame(maxWidth: 320)
    }

    @ViewBuilder
    private var deliberateControls: some View {
        if let remaining = engine.earlyEndWaitRemaining(session, now: now) {
            if remaining > 0 {
                Text("Wait \(remaining)s, then confirm")
                    .font(DS.Typography.callout.monospacedDigit())
                    .accessibilityLabel("Wait \(remaining) seconds before you can end early")
                DSButton("Cancel", variant: .ghost, action: onCancelDeliberateWait)
            } else {
                Text("Type “\(session.config.strictness.confirmationPhrase ?? "")” to end early")
                    .font(DS.Typography.caption)
                    .foregroundStyle(DSAdaptive.mutedForeground)
                    .multilineTextAlignment(.center)
                DSInput("Confirmation phrase", text: $confirmPhrase)
                    .textInputAutocapitalizationCompat()
                    .accessibilityLabel("Confirmation phrase")
                DSButton("Confirm end", variant: .destructive) {
                    onConfirmDeliberate(confirmPhrase)
                }
                DSButton("Cancel", variant: .ghost, action: onCancelDeliberateWait)
            }
        } else {
            DSButton("End early…", variant: .outline, action: onBeginDeliberateWait)
                .accessibilityHint("Starts a short wait, then asks for a confirmation phrase")
        }
    }
}

/// Circular progress around the status orb.
public struct DSFocusProgressRing: View {
    public var progress: Double
    public var tint: Color
    public var size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(progress: Double, tint: Color, size: CGFloat = 200) {
        self.progress = progress
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.18), lineWidth: 8)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(
                    tint,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : DS.Motion.soft, value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private extension View {
    @ViewBuilder
    func textInputAutocapitalizationCompat() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
        self
        #endif
    }
}

public enum FocusHaptics {
    public static func sessionStarted() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    public static func breakStarted() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func sessionEnded() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
