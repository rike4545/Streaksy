# CONTEXT

Short working state for the next session (person or AI). Read this first (there is no README yet; `CLAUDE.md` has the standing rules).
Keep it under ~40 lines. Update it at the end of every working session. This repo is public: keep this file technical — no credentials, business plans or private notes.

## Current focus
- Streak/routine tracker (source folders still use the old GridFlow name).

## Decisions locked
- Fixed 320x50 banner (PR #11).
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
- No open PRs or issues.
- Rename `GridFlow*` folders to match the app name, or leave as is?

## Pick up here
No pending work; start from the next feature request.

_Last updated: 2026-12-06_
