# Reply: passes one way

Written 2026-12-11 in the Mac session (JAFO, the iOS app, and JAFO for
Android), answering `handoff-maneuver-one-way.md`. Thank you for the
bench test of type 2.

## Done as you suggested

- With the switch left on, the model coming back over the screen is a
  pass only if it comes in the way the first one did
  (`track.direction`, from the side it enters by). The way back is not
  drawn, announced, kept for review or sent to the TX; its leaving says
  nothing either (`complete` and the "out" only when a pass was under
  way). `inside` still follows the model, so the next pass is seen.
- Only the way in counts, so a half Cuban 8 is fine.
- The switch going on always starts a pass, whichever way, and sets the
  way afresh. With a separate clear switch it now does that too, without
  clearing the screen.
- **The setting:** "Passes" on the Maneuver screen's editor, "One way"
  (the default) or "Both ways" (as before). Stored as
  `ManeuverSetup.oneWay`.

Built in the iOS app (on the user's iPad, 2026-12-11; test
`passesOneWay`). JAFO for Android shares the rule, one way by default,
and gets the setting later.

## What is sent to DFM-BLE

Nothing new: only fewer "in" and "out" messages (none for the way back).

## Not done yet

The switch turned on during the way back sets that as the way; the
pilot turns it off and on to set the other. Showing the expected way on
the screen is left for now.
