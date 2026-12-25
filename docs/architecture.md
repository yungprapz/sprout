# Architecture and iOS limits

## How a session works

1. The person starts from the app. `SproutState` checks that a sticker is paired, because it is what unlocks a session early, and issues a start permit.
2. `SessionCoordinator` saves the session, schedules its end with iOS, and then blocks apps. The order means a failure cannot leave apps blocked with nothing set to unblock them.
3. When the time is up, iOS wakes the monitor extension, which records the session and unblocks everything.

The app and the extension run in separate processes and share one file in an App Group. Each change happens under a file lock. Both call the same `converge` function, which finishes an elapsed session or restores missing restrictions, and it is safe to run any number of times.

## Data

State is a single JSON file with a schema version. It holds paired stickers, preferences, the active session and the session history. The product brief proposed SwiftData. A file was chosen for Phase 1 because the extension must share it safely and the rules can then be tested without a Mac. SwiftData remains an option once history needs richer queries.

App choices are stored as the opaque tokens iOS provides. Sprout cannot tell which apps they represent. Nothing leaves the device in Phase 1.

## Keeping time

A session measures elapsed time with the device's monotonic clock, so changing the date does not finish it early. After a restart that clock begins again, and the wall clock covers the gap. iOS is also asked to keep the date and time on automatic during a session.

## Leaving early

| Step | Standard | Committed |
|---|---|---|
| Ask to leave | Yes | Yes |
| Tap the paired sticker | Yes | Yes |
| Write a reason | No | Yes |
| Wait 5 minutes | No | Yes |
| Confirm | No, the tap is enough | Yes |

Committed is the default. Accountability appears in Phase 2 because telling a partner requires a server. Confirmation is open for 10 minutes and then lapses, so an exit cannot be prepared in advance and used hours later.

Emergency release needs no sticker and no wait, only typing one word. It is recorded separately and does not count as an early exit.

## iOS limits

| Limit | Effect on Sprout |
|---|---|
| Screen Time access can be turned off in the Settings app at any time | A determined person can always get out. Sprout warns when it notices, and it is a commitment aid rather than a lock. |
| The Family Controls capability needs Apple's approval for distribution[^1] | Development builds work first. TestFlight needs approval for the app and for each of the two extensions. |
| Schedules must be at least 15 minutes[^2] | 15 minutes is the shortest session. |
| End callbacks arrive only when the device is in use[^3], and developers report missed ones[^4] | A second callback follows one minute later. A notification also invites the person to open Sprout, which unblocks apps. |
| Each list holds at most 50 apps[^6], and iOS drops a longer one without an error | Sprout refuses longer lists. It also reads the block back after setting it and reports a failure if iOS did not keep it. |
| On one device, Instagram and Facebook opened despite a block on everything, after their own App Limit had been ignored that day. The cause is unconfirmed. Naming them blocked them. | Essentials Only has an Always block list, which names apps as well as blocking everything. |
| Sprout cannot identify apps or categories | No Entertainment asks the person to choose categories such as Games once. |
| A sticker opens an app directly only through a universal link[^5] | Phase 1 uses scanning inside the app, or a Shortcuts automation that opens Sprout. A link needs a web domain. |
| A Shortcuts automation cannot prove which sticker was tapped | It can start a session. It is never accepted for leaving early. |
| A Lock Screen countdown runs without Sprout, but its plant is redrawn only when Sprout updates it. It lasts at most 8 hours, then stays still on the Lock Screen for up to 4 more[^7] | The time and progress bar move by themselves. At the end the content goes stale, which shows the finished flower. It clears when Sprout is next opened, and blocking never depends on it. |
| Blocking an app does not reliably block its website | Choosing a category also blocks its websites. Essentials Only blocks all websites except chosen ones. |

Sprout also asks iOS to prevent app deletion during a session, which covers Sprout itself.

[^1]: [Requesting the Family Controls entitlement](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement), Apple.
[^2]: [DeviceActivitySchedule DateComponents intervals](https://developer.apple.com/forums/thread/729841), Apple Developer Forums.
[^3]: [DeviceActivityCenter](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter), Apple.
[^4]: [intervalDidEnd not firing for non-repeating timed unlock](https://developer.apple.com/forums/thread/820956), Apple Developer Forums. This is an unconfirmed developer report.
[^5]: [Adding support for background tag reading](https://developer.apple.com/documentation/corenfc/adding-support-for-background-tag-reading), Apple.
[^6]: [applicationCategories](https://developer.apple.com/documentation/managedsettings/shieldsettings/applicationcategories-swift.property), Apple. The limit is documented. The silent failure was seen on a device.
[^7]: [Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities), Apple.
