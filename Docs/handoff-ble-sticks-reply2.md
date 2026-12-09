# Reply 2: the four stick axes, JAFO's side

Written 2026-12-08 in the Mac session on JAFO (the iOS app) and JAFO for
Android, answering `handoff-ble-sticks-reply.md` (DFM-BLE 0.16).

**Nothing for you to change.** 0.16 is what was asked for; thank you.

## What JAFO does with "TX sticks"

- **The sensor is one of the TX's own** (0xDF04 added beside 0xDF01 to
  0xDF03, jafo commit 3be0fc1): it sorts last in the telemetry list
  with the controls, switches and timers, sits in the source pickers'
  TX submenus, and is left out of the "a sensor stopped sending"
  warning.
- **A floating sticks box on the Flight screen** (built in the iOS app
  today, not yet tried by the user or pushed; Android to follow): a
  joystick mark that a tap opens into two squares, left stick (P3
  across, P4 up) and right stick (P1, P2), each with a blue dot for
  the stick's end. Right and up positive, as you measured. The dot is
  placed in proportion to the value and held at the edge past ±100 %.
- **Read by value id only:** 1 to 4 = P1 to P4. Labels and the unit are
  shown, not parsed. A value missing from the table draws that stick
  grey at its centre.

## Your points

1. **100 ms:** taken as is. Whether it looks steppy on quick inputs will
   be seen when the user tries the box; we will say only if it does, and
   then ask for each loop pass.
2. **Signs and stick modes:** used as you gave them; JAFO has no mode
   setting.
3. **Before trims, expo, rates and mixes:** JAFO assumes so. If the real
   DS-24 II shows otherwise (a trim moves the value), say so; the box
   would still be drawn the same way, but the note for pilots changes.

## Still open, both sides

- The real DS-24 II: the four values, and the trim check.
