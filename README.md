# AppBlocker

**AppBlocker** is a free, open-source, offline focus and scheduled blocker for **iPhone** and **Mac**. Choose distracting apps and sites, run timed focus sessions (or recurring weekly windows), and keep those targets unavailable. Everything runs locally — no account, no unlock code, no backend, no analytics, no ads, no payments, and no network calls. No iCloud sync yet.

Released under the [MIT License](LICENSE).

## What it does

- One blocklist per device (selections and schedules are **not** synced across devices).
- **Focus sessions (Phase 1):** start now from Home — 25 / 50 / 90 minute presets or a custom length — blocking your current apps and websites. Big countdown on the glowing orb with a progress ring.
- **Strictness:** Flexible (end anytime), Deliberate (wait 10 seconds + type “end focus”), Locked (no early end, no breaks).
- **Breaks:** configurable count and length (defaults: 2 × 5 minutes). Shields lift during a break, then reapply. Locked sessions allow no breaks.
- **Session history** stored locally as Codable JSON in the App Group (start/end, planned length, strictness, breaks used, completed vs ended early, block attempts) — ready for Phase 2 stats.
- Recurring schedule windows with weekdays + start/end in device-local time.
- Start is inclusive, end is exclusive. Overnight windows (for example Friday 22:00–07:00) continue into the next day.
- Overlapping or back-to-back windows merge so there is never a gap.
- Status header examples: **Focus · 24:12**, **Blocked until 12:00**, **Next block Monday at 10:00**, **Choose apps or websites to block**, or **Add a schedule to start blocking**.

### iPhone

Uses the system Screen Time stack:

- `FamilyControls` / `FamilyActivityPicker` for apps **and** websites (`webDomainTokens`)
- Typed domains (for example `reddit.com`) stored in the local blocklist
- `ManagedSettings` shields (`shield.applications`, `shield.webDomains`) plus `webContent.blockedByFilter = .specific` for typed domains
- `DeviceActivity` + a `DeviceActivityMonitor` extension so schedules **and focus sessions** keep working while the main app is closed
- **ShieldConfiguration** + **ShieldAction** extensions: shield page shows time left, a calm AppBlocker line, and **Take a break** when allowed (break requests are written to the App Group; the action extension can only return limited responses)
- Haptics on session start / break / end; VoiceOver labels, Dynamic Type, and Reduce Motion respected

If authorization is missing, the UI shows **Protection off** with a way to restore it.

### Mac

Menu bar app with a settings window. Closing settings leaves the blocker running.

- **Focus sessions** from Home or a quick **Start 25‑min focus** item in the menu bar popover. Active session shows a fixed-width monospaced `HH:MM:SS` countdown next to the shield glyph.
- **Apps:** when a listed app comes to the foreground during a window or focusing session, AppBlocker redirects focus to a block notice and hides the app **without** quitting it or discarding unsaved work. The notice shows time left and **Take a break** when allowed.
- **Websites:** typed domains (normalised: lowercase, strip scheme/`www.`/paths; match host and subdomains). During a window or focusing session, when Safari, Google Chrome, Arc, Microsoft Edge, or Brave is frontmost, AppBlocker reads the **front window’s active tab** URL via Apple Events (on activation + a short poll). If that tab matches a blocked domain, AppBlocker **leaves the browser frontmost** and replaces **only that tab’s URL** with a local block page (`data:text/html`) that shows time left, a calm line, and an optional break link (`appblocker://take-break`). Other tabs and windows stay usable.
- Session end date is persisted so enforcement resumes after relaunch or restart.
- Quitting shows a warning that protection will end.

Frontmost-app checks use `NSWorkspace` notifications (Dock, Command-Tab, Mission Control / Spaces, wake, clock, and time-zone changes). **Accessibility is not required.** Website checks need **Automation** permission per browser the first time macOS prompts (System Settings → Privacy & Security → Automation). Denied browsers are listed in Settings with a way to open System Settings and retry.

A network-level Mac filter (NetworkExtension / content filter) would need a paid Apple Developer Program account and is **future work** — this MVP uses Apple Events only.

## Requirements

- macOS with **Xcode 26** or later
- [Tuist 4](https://docs.tuist.dev/)
- iPhone on **iOS 26+** for the Screen Time APIs (physical device recommended)
- Mac on **macOS 26+** for the menu bar app

This repository does **not** check in generated `.xcodeproj` / `.xcworkspace` files.

## Generate and run

```bash
tuist install
tuist generate
```

Open the generated workspace in Xcode 26.

### iPhone (physical device)

1. Select your **Personal Team** for signing on **all** iOS targets: `AppBlocker`, `AppBlockerDeviceActivityMonitor`, `AppBlockerShieldConfiguration`, and `AppBlockerShieldAction` (do not commit a Team ID). New extension targets need signing the first time you generate after pulling.
2. Enable the **Family Controls** capability on the app + all three extensions (already declared in the entitlements files).
3. Enable the **App Groups** capability on those targets and use `group.com.amcreed.appblocker` (or change the ID consistently in entitlements + `Core/AppConstants.swift`).
4. Quit Xcode if it is open, then `git pull` / check out this branch and run `tuist generate` before rebuilding.
5. Run the `AppBlocker` scheme on your iPhone.
6. Grant Screen Time / Family Controls access when prompted.
7. Choose apps and/or websites, start a focus session from Home (or add schedules), then background or force-quit and confirm shields still apply.

**Family Controls entitlement notes**

- **Development** on a device you own works with the standard Family Controls capability while you are signed into Xcode with your Apple ID.
- **App Store / TestFlight distribution** requires Apple’s separate Family Controls **distribution** entitlement approval. This hobby project does not include that request process.

### Mac

1. Select your Personal Team for `AppBlockerMac`.
2. After pulling icon / DesignSystem changes, quit Xcode and run `tuist generate` (then Clean Build Folder if the Dock icon looks stale; `killall Dock` refreshes it).
3. Run the `AppBlockerMac` scheme.
4. Open **Settings…** from the menu bar shield icon (template SF Symbol — monochrome).
5. Select apps and/or add website domains, add schedules, then switch to a blocked app or open a blocked site in a supported browser during an active window.
6. When macOS asks to allow controlling Safari/Chrome/etc., choose **OK**. If you deny it, Settings shows which browsers can’t be checked and links to Automation privacy.
7. For a blocked **app**, confirm the block notice appears and the app is hidden (not quit). For a blocked **website**, confirm the active tab navigates to the in-tab block page while Chrome/Safari stays frontmost and other tabs remain usable. After the window ends, sites and apps are available again.

The Mac target intentionally leaves App Sandbox off so frontmost-app observation, `NSRunningApplication.hide()`, and Apple Events work without Accessibility. `NSAppleEventsUsageDescription` is set in Info.plist. If you later enable App Sandbox, also add `com.apple.security.automation.apple-events`. Sign locally; never commit certificates or provisioning profiles.

## Run core tests without Xcode

Scheduling validation, overnight handling, merging, domain matching, focus-session state machine / strictness / breaks / persistence, and status text live in the pure-Swift `AppBlockerCore` module:

```bash
swift test
```

CI runs the same command on Ubuntu with the `swift:6.0` image. Full iOS / macOS / Family Controls / DeviceActivity / Apple Events verification still needs Xcode 26 on a Mac (and a physical iPhone for Screen Time).

## Project layout

```
Core/                           Pure Swift scheduling, focus sessions, domains, persistence
DesignSystem/                   In-repo tokens and primitives (atmosphere, orb, glass)
SharedUI/                       Status header, session UI, schedule/website editors
iOS/                            iPhone app (FamilyControls / ManagedSettings / sessions)
DeviceActivityMonitorExtension/ Monitor for schedule + session enforcement
ShieldConfigurationExtension/   Custom shield title / subtitle / buttons
ShieldActionExtension/          Shield button handlers (break request → App Group)
macOS/                          Menu bar app + settings + browser URL reader + sessions
Tests/                          Swift Testing coverage for AppBlockerCore
docs/mockups/                   Original UI mockups (including focus session screens)
```

### Coming later (not in this phase)

- **Phase 2:** daily limits, stats, Focus Score, streaks, CSV export (history model already shaped for this)
- **Phase 3:** widgets, Live Activity, Shortcuts / Focus filter, badges, onboarding, Mac hotkey / login item

Tuist manifests: `Tuist.swift`, `Project.swift`. Root `Package.swift` exists so `swift test` works on Linux or macOS.

## UI component library

Preferred external option was [ShadKit](https://github.com/jasonkneen/shadkit) (`ShadcnUI`):

| Check | Result |
| --- | --- |
| License | MIT — compatible |
| Controls | Button, Card, Badge, Switch, Input, and more are present |
| Swift 6 / iOS 26 / macOS 26 | **Not verified** — package still declares swift-tools-version 5.9 and iOS 17 / macOS 14; this Linux environment cannot compile SwiftUI for Apple platforms |

Because Swift 6 strict-concurrency readiness for the project’s deployment targets could not be verified, AppBlocker ships an in-repo **DesignSystem**: calm dark-first tokens (soft mint accent, amber “blocking” glow), atmosphere wash, status orb, glass helpers for floating chrome (`glassEffect` on iOS/macOS 26 with Reduce Transparency fallbacks), and shared Button / Card / Badge / Input / Empty state primitives. Screens prefer native SwiftUI navigation, forms, and pickers. The iPhone app still presents the system `FamilyActivityPicker`.

## Privacy

App selections, website lists, and schedules stay on each device. The iPhone shares selection + schedule JSON with its DeviceActivity extension through an App Group on device. There is no sync between iPhone and Mac in this version. Mac website checks read the active tab URL only while a schedule is active; nothing is uploaded.

## Later (out of scope)

Partner requests, unlock codes, temporary exceptions, device sync, usage reports, social features, and a NetworkExtension-based Mac content filter (paid developer account) are intentionally deferred.
