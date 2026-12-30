# AppBlocker

**AppBlocker** is a free, open-source, offline scheduled app blocker for **iPhone** and **Mac**. Choose distracting apps, set recurring weekly windows, and keep those apps unavailable during those times. Everything runs locally — no account, no unlock code, no backend, no analytics, no ads, and no network calls.

Released under the [MIT License](LICENSE).

## What it does

- One blocklist per device (selections and schedules are **not** synced).
- Recurring schedule windows with weekdays + start/end in device-local time.
- Start is inclusive, end is exclusive. Overnight windows (for example Friday 22:00–07:00) continue into the next day.
- Overlapping or back-to-back windows merge so there is never a gap.
- Changes apply immediately. There is no temporary unlock button.
- Status header examples: **Blocked until 12:00**, **Next block Monday at 10:00**, or **Choose apps to block** when the list is empty (schedules stay saved).

### iPhone

Uses the system Screen Time stack:

- `FamilyControls` / `FamilyActivityPicker` for app selection
- `ManagedSettings` shields to block selected apps
- `DeviceActivity` + a `DeviceActivityMonitor` extension so schedules keep working while the main app is closed

If authorization is missing, the UI shows **Protection off** with a way to restore it.

### Mac

Menu bar app with a settings window. Closing settings leaves the blocker running. When a listed app comes to the foreground during a window, AppBlocker redirects focus to a block notice and hides the app **without** quitting it or discarding unsaved work. Quitting shows a warning that protection will end.

Frontmost-app checks use `NSWorkspace` notifications (Dock, Command-Tab, Mission Control / Spaces, wake, clock, and time-zone changes). **Accessibility is not required.**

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

1. Select your **Personal Team** for signing on `AppBlocker` and `AppBlockerDeviceActivityMonitor` (do not commit a Team ID).
2. Enable the **Family Controls** capability on both targets (already declared in the entitlements files).
3. Enable the **App Groups** capability on both targets and use `group.com.amcreed.appblocker` (or change the ID consistently in entitlements + `Core/AppConstants.swift`).
4. Run the `AppBlocker` scheme on your iPhone.
5. Grant Screen Time / Family Controls access when prompted.
6. Choose apps, add schedules (for example weekdays 10:00–12:00 and 14:00–15:30), then background or force-quit the app and confirm the block still applies.

**Family Controls entitlement notes**

- **Development** on a device you own works with the standard Family Controls capability while you are signed into Xcode with your Apple ID.
- **App Store / TestFlight distribution** requires Apple’s separate Family Controls **distribution** entitlement approval. This hobby project does not include that request process.

### Mac

1. Select your Personal Team for `AppBlockerMac`.
2. Run the `AppBlockerMac` scheme.
3. Open **Settings…** from the menu bar shield icon.
4. Select apps, add schedules, then switch to a blocked app via Dock or Command-Tab during an active window.
5. Confirm the block notice appears and the blocked app’s windows remain available after the window ends.

The Mac target intentionally leaves App Sandbox off so frontmost-app observation and `NSRunningApplication.hide()` work without Accessibility. Sign locally; never commit certificates or provisioning profiles.

## Run core tests without Xcode

Scheduling validation, overnight handling, merging, and status text live in the pure-Swift `AppBlockerCore` module:

```bash
swift test
```

CI runs the same command on Ubuntu with the `swift:6.0` image. Full iOS / macOS / Family Controls / DeviceActivity verification still needs Xcode 26 on a Mac (and a physical iPhone for Screen Time).

## Project layout

```
Core/                           Pure Swift scheduling + local persistence helpers
DesignSystem/                   In-repo shadcn-style tokens and primitives
SharedUI/                       Status header, schedule list/editor, view model
iOS/                            iPhone app (FamilyControls / ManagedSettings)
DeviceActivityMonitorExtension/ Monitor extension for closed-app enforcement
macOS/                          Menu bar app + settings + foreground monitor
Tests/                          Swift Testing coverage for AppBlockerCore
```

Tuist manifests: `Tuist.swift`, `Project.swift`. Root `Package.swift` exists so `swift test` works on Linux or macOS.

## UI component library

Preferred external option was [ShadKit](https://github.com/jasonkneen/shadkit) (`ShadcnUI`):

| Check | Result |
| --- | --- |
| License | MIT — compatible |
| Controls | Button, Card, Badge, Switch, Input, and more are present |
| Swift 6 / iOS 26 / macOS 26 | **Not verified** — package still declares swift-tools-version 5.9 and iOS 17 / macOS 14; this Linux environment cannot compile SwiftUI for Apple platforms |

Because Swift 6 strict-concurrency readiness for the project’s deployment targets could not be verified, AppBlocker ships an in-repo **DesignSystem** module (tokens for colour / spacing / radius / typography in light and dark, plus Button, Card, Badge, Switch row, Input, Empty state). Screens use those shared components. The iPhone app still presents the system `FamilyActivityPicker`.

## Privacy

App selections and schedules stay on each device. The iPhone shares selection + schedule JSON with its DeviceActivity extension through an App Group on device. There is no sync between iPhone and Mac in this version.

## Later (out of scope)

Partner requests, unlock codes, temporary exceptions, website filtering, device sync, usage reports, and social features are intentionally deferred.
