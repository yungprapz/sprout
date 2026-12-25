# Testing on an iPhone

Nothing here can be checked in the Simulator. Use a development build, a 15 minute session and a phone that is not needed for anything urgent. If blocking ever gets stuck, turn off Sprout under Screen Time in the Settings app.

## Core promise

- [ ] The sticker pairs, and a different sticker is refused.
- [ ] Starting a session blocks an app that is not on the essentials list.
- [ ] The block screen shows "Resting for now".
- [ ] In Standard, Unlock with sticker ends the session with one tap. A different sticker does not.
- [ ] Apps unblock at the end with Sprout closed. Note how many seconds late.
- [ ] The same happens when the phone is locked at the end and unlocked later.

## Behaviour that Apple does not document clearly

- [ ] Sprout opens during an Essentials Only session without being on the list. Apple documents that an app is exempt from its own block.
- [ ] Phone calls and emergency calls work in every mode.
- [ ] Messages, Camera and a banking app open when chosen as essentials.
- [ ] An app on the Always block list is blocked in Essentials Only, including after Ignore Limit is chosen for it in Screen Time.
- [ ] Choosing more than 50 essential apps is refused with a clear message.

## Lock Screen countdown

- [ ] The first time, iOS asks on the Lock Screen whether to allow it. Choose Allow.
- [ ] It appears when a session starts, and in the Dynamic Island on phones that have one.
- [ ] It turns into the finished flower at the end with Sprout closed.
- [ ] Swiping it away does not end the session, and it does not come back.

## Daily reminder

- [ ] Set for a few minutes ahead, it arrives with Sprout closed, and tapping it opens the screen for choosing a length.
- [ ] It does not arrive during a session or on a day with a finished one.

## Trying to get around it

- [ ] Force-quitting Sprout leaves apps blocked.
- [ ] Restarting the phone leaves apps blocked, and the session still ends on time.
- [ ] The date cannot be changed during a session.
- [ ] Changing the time zone does not end the session early.
- [ ] Sprout cannot be deleted during a session.
- [ ] Turning off Screen Time access produces a warning in Sprout.

## Getting out

- [ ] A Committed exit needs the sticker, a reason and the full wait.
- [ ] Emergency release unblocks everything at once, without the sticker.

## Tapping from outside the app

- [ ] A Shortcuts NFC automation opens Sprout at the duration screen.
- [ ] The same automation during a session only shows the session.
