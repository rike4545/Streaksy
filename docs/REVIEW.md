# Streaksy review: iOS 27 and iPhone foldable pass

Scope: the `GridFlow/` sources and `Streaksy.xcodeproj` as uploaded. Changes
were made by static review. The project has **not been compiled** (no Xcode
or Swift toolchain was available), so build and run the test targets before
shipping.

## Fixed in this pass

- **Data loss on read error.** `GFStore.load()` seeded sample data and
  overwrote the save file whenever reading it failed, including a decode
  error on a valid-but-newer or corrupt file. It now copies the unreadable
  file to `gridflow_store.unreadable-<timestamp>.json` first. If that copy
  fails, the original file is left alone and only seeded data is shown for
  the session. See `GFFileStore.preserveUnreadableStore()`.
- **Observation.** `ObservableObject` / `@Published` / `@StateObject` /
  `@EnvironmentObject` replaced with `@Observable` and `@Environment(Type.self)`
  (`GFStore`, `GFMonetizationManager`, `GFAdsManager`). Requires iOS 17+; the
  project targets 26.2.
- **Tabs and layout.** `tabItem` replaced with the `Tab` API and
  `.tabViewStyle(.sidebarAdaptable)`, so the app turns into a sidebar in
  wide windows (unfolded foldable, iPad, Stage Manager) and stays a tab bar
  in compact widths. Removed an unneeded `#available(iOS 16)` branch.
- **Project settings.** Removed macOS-only and visionOS settings from an iOS
  target (App Sandbox, hardened runtime, user-selected files, Catalyst,
  `MACOSX_DEPLOYMENT_TARGET`, `XROS_DEPLOYMENT_TARGET`, macOS runpath,
  visionOS/macOS platforms). Removed `INFOPLIST_KEY_*` entries, which were
  ignored because `GENERATE_INFOPLIST_FILE = NO`. The plist is the source
  of truth (display name "Streaksy Daily Habits"). `StreaksyUITests` now
  points at the `Streaksy` target instead of the stale `GridFlow` name.
- **Repo hygiene.** `.gitignore` excludes per-user `xcuserdata`, `.DS_Store`,
  and `__MACOSX`. `Package.resolved` stays tracked.

## Open issues (need decisions or Xcode)

1. **Live Activity has no widget extension.** `GFLiveActivityCoordinator`
   requests `Activity<GFTodayFocusAttributes>`, but no WidgetKit extension
   target exists to render it, so the activity will not display. Add a
   Widget Extension target in Xcode, move `GFTodayFocusAttributes` into a
   shared file in both targets, and add an App Group entitlement. The
   app group `group.com.bryan.gridflow` is referenced in `GFShared` but no
   `.entitlements` file exists.
2. **Foldable and iPad support.** The target is iPhone-only
   (`TARGETED_DEVICE_FAMILY = 1`). Adaptive tabs are in place, but views
   still use fixed widths in places (e.g. `GFTheme`, `MiniGrid`, `MonthGrid`).
   Add `ViewThatFits` or size-class checks where content gets too wide for
   a split view. If "iPhone Duo" means iPad too, set `TARGETED_DEVICE_FAMILY = "1,2"`.
3. **Swift 6 language mode.** The project is on Swift 5 mode
   (`SWIFT_VERSION = 5.0`). Moving to Swift 6 turns on strict concurrency
   checks, so it should be done in Xcode with the compiler warnings in hand.
4. **Deployment target.** Still 26.2. Raising it to 27.0 drops devices on
   iOS 26, which is a product decision.
5. **Tests.** `GridFlowUITests` is still the Xcode template with no real
   assertions. The unit tests cover only decoding and seeding.
