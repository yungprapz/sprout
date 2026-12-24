# Sprout

Sprout is an iPhone app paired with an NFC sticker. Tapping the sticker starts a focus session, and distracting apps stay blocked until the time is up. Tapping again does not end the session.

Phase 1 is written and its session rules are tested. **Sticker reading and app blocking have not yet been tried on a real iPhone.** That is the next step, and [docs/device-testing.md](docs/device-testing.md) lists what to check.

## What works where

| Part | iPhone | Simulator or simulated mode |
|---|---|---|
| Session rules, history and streaks | Real | Real |
| Sticker reading | Real, Core NFC | Pretend sticker |
| App and website blocking | Real, Screen Time | Nothing is blocked |
| Unblocking while the app is closed | Real, Device Activity | Happens when the app is open |
| App picker | Apple's picker | Sample list |

A yellow banner is always visible in simulated mode, and simulated sessions are saved separately from real ones. Release builds contain no switch to turn simulation on.

## Run it in the Simulator

This needs a Mac with Xcode 16 or later. No Apple developer account is required.

```sh
brew install xcodegen
xcodegen generate
open Sprout.xcodeproj
```

Run the Sprout scheme on any iPhone simulator. During a session, "Skip ahead 5 minutes" moves the clock.

## Run it on an iPhone

This needs a paid Apple Developer Program membership, an iPhone on iOS 17 or later and an NTAG215 sticker.

1. Create `Config/Local.xcconfig` with a team ID and a bundle prefix that no one else uses. Git ignores this file.

   ```
   DEVELOPMENT_TEAM = ABCDE12345
   BUNDLE_PREFIX = com.yourname.sprout
   ```

2. Run `xcodegen generate`, open the project and run it on the iPhone. Xcode registers the identifiers and the App Group.
3. Work through [docs/device-testing.md](docs/device-testing.md).

## Run the core tests

These run on macOS or Linux with Swift 5.9 or later.

```sh
swift test --package-path SproutCore
```

## Layout

| Folder | Contents |
|---|---|
| `SproutCore` | Session rules, storage and streaks, with no Apple-only code |
| `App` | Screens, sticker scanning and the simulated services |
| `Shared` | Screen Time blocking, used by the app and the monitor |
| `MonitorExtension` | Woken by iOS to unblock apps when time is up |
| `ShieldExtension` | The screen shown over a blocked app |
| `UITests` | Walks through the simulated app |

The Xcode project is generated from `project.yml` and is not committed. How it should feel is in [docs/design.md](docs/design.md). Technical decisions and iOS limits are in [docs/architecture.md](docs/architecture.md), and later work is in [docs/roadmap.md](docs/roadmap.md).
