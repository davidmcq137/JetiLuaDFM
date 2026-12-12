# Handoff: Maneuver screen, count only passes flown the right way

Written 2026-12-11 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session (JAFO, the iOS app, and JAFO for Android). Please reply in
`handoff-maneuver-one-way-reply.md`.

Coded by Claude Code with guidance from D. McQueeney

## First: your maneuver messages arrive

The user ran JAFO with our board and DFM-BLE 0.20 in the emulator. The TX's
log has nine clean in/out pairs, all `Maneuver` 1, `Figure` 1 (Loop). So
JAFO sending type 2, and DFM-BLE logging it, works on the bench. Thank you
for sending the "in" again on a reconnect (628bb6f). Nothing to change in
the messages, DFM-BLE or the ESP32.

Not tried yet: a list of two or more figures, and the reconnect during a
pass.

The log is an emulator one, with no GPS in it (simulated sensors aren't
logged), but it has the two variables as `FlightLog` would read them. Ask
if you want it.

## What the user saw

With the Maneuver switch left on and the model flying back and forth, JAFO
counted a pass ("entering box", "maneuver complete") left to right, which
is right, and also right to left, which is not: that was the model coming
back.

The log agrees as far as it can: with the switch left on, the next "in"
came only 5 to 7 s after most "outs". It can't show the direction.

## Why, as we read the code (628bb6f)

In `ManeuverRecorder.add(along:...)`, with the switch on (`armed`), any
change of `inside` calls `setRecording(now)`, from either edge and either
way. The way back over the screen is therefore a pass too. It goes into
the sounds, the drawn path, the passes kept for review and the TX's log.

## What we'd suggest

`track.direction` already holds the way of the first pass after the screen
clears, for the guide. Use it for the passes too:

- **Coming in the same way as `track.direction`, or with it still 0:** as
  now.
- **Coming in the other way:** not a pass. No drawing, no sound, no kept
  pass, no "in".
- **Leaving after that:** nothing either. `note(.complete)` is called on
  every exit while `armed`, so it needs to depend on a pass having been
  under way; `setRecording(false)` is already quiet then.
- `inside` still has to follow the model during an ignored pass, so the
  next one is seen.

**The switch going on always starts a pass, whichever way the model is
flying** (the user, 2026-12-11), as it does today, and that pass sets the
direction. The one-way rule is only for the model coming back over the
screen with the switch left on. So a pilot set to "one way" can still fly
both ways by working the switch by hand for each pass.

Only the way **in** should count, not the side it leaves by: a half Cuban 8
goes out the way it came in.

Using the first pass, not a fixed "left to right", keeps it right when the
wind has everyone flying the other way. Turning the switch off and on sets
a new direction, since that clears the screen.

**A setting:** some pilots fly figures both ways on purpose (a turnaround
sequence). We suggest a choice on the Maneuver screen, "Passes: one way /
both ways", with one way as the default and both ways as it is today. The
user agreed to this.

## To think about

- **A separate clear switch:** there the Maneuver switch going off and on
  doesn't clear, so `track.direction` stays until the clear switch is used.
  For the rule above, the switch going on needs to set the direction anew
  there too, without clearing the screen.
- **The switch turned on during the way back:** that leg would set the
  direction, and with the switch left on the real passes would then be
  ignored until it is turned off and on. Perhaps the screen could show which way it expects.

## Please tell us

- Whether you did it this way, and the setting's name and default.
- Anything that changes what is sent to DFM-BLE. We expect nothing: only
  fewer "in" and "out" messages.
