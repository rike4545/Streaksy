# CONTEXT

Short working state for the next session (person or AI). Read this first (there is no README yet; `CLAUDE.md` has the standing rules).
Keep it under ~40 lines. Update it at the end of every working session. This repo is public: keep this file technical — no credentials, business plans or private notes.

## Current focus
- Streak/routine tracker (source folders still use the old GridFlow name).

## Decisions locked
- Native ads alongside the 320x50 banner (owner decision, December 2026), at the end of Dashboard and Review. They load right after consent, a card shows only once its ad is ready, and an unused ad is replaced after 55 minutes (`NativeAds.swift`).
- Fixed 320x50 banner (PR #11), pinned above the tab bar on each tab under an "Advertisement" label, not in the tab bar accessory (too short for the label).
- Banner loading (PR #15): wait at most 4 s for mediation adapters, keep a loaded banner when a refresh fails, retry ad setup on foreground and after a privacy change.
- Never described as free (PR #9).
- Editing a routine keeps its rule (PR #6).

## Verify (run before calling anything done)
```bash
# Build (no signing)
xcodebuild -project "Streaksy.xcodeproj" -scheme "Streaksy" \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  CODE_SIGNING_ALLOWED=NO build
# Unit tests — pick a simulator id from: xcrun simctl list devices available | grep iPhone
xcodebuild -project "Streaksy.xcodeproj" -scheme "Streaksy" \
  -destination "platform=iOS Simulator,id=<UDID>" \
  CODE_SIGNING_ALLOWED=NO -only-testing:"StreaksyTests" test
```
Expected: `** BUILD SUCCEEDED **` and `** TEST SUCCEEDED **`. UI tests are not part of this check — say so rather than implying they passed. Simulator ads are Google test ads; production serving needs a release-like device build checked with Ad Inspector. Source folders are still named `GridFlow*`; targets are `Streaksy*`.

## Open questions / deferred
- PR #15 was merged without an Xcode build or test run. Still to check: build and unit tests; banner on a normal launch; first launch offline, then reconnect and reopen; banner survives a failed refresh; release-like device build in Ad Inspector.
- CI runs only dependency and security scans; it does not build the app.
- The Unity, InMobi and Liftoff adapter packages track `main`, and `Package.resolved` has no pins. Pin them to released versions?
- PR #14 (add `AGENTS.md`) is open.
- Rename `GridFlow*` folders to match the app name, or leave as is?

## Pick up here
On a Mac, run the Verify commands on `main`, then the PR #15 banner checks above.

_Last updated: 2026-12-23_
