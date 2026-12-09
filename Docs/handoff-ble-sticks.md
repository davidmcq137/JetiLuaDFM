# Handoff: the four stick axes, always sent, in DFM-BLE (Lua)

Written 2026-12-08 in the Mac session on JAFO (the iOS app) and JAFO for
Android, for the Linux DFM-BLE session. It follows
`handoff-ble-control-slots-reply.md` (0.13). DFM-BLE is
`AppsNotShipped/DFM-BLE/DFM-BLE.lua`, 0.15 here.

**To do:** send the TX's four stick axes, P1 to P4, all the time, with
nothing for the pilot to select. **Leave the control slots as they are.**
This is the user's design.

## Why (the user, 2026-12-08)

The original JAFO (2020) had a panel that drew the transmitter's two
sticks, for teaching: the spotter or instructor sees what the pilot is
doing with the sticks. JAFO will get it again, on the Flight screen and
perhaps on a second pair of glasses.

A proportional control in a slot already reaches JAFO and drives a panel
(tried today: P2 in a slot on the emulator moved TurbineL's bar). But
the sticks shouldn't cost four of the eight slots, or need setting up
for each model.

## What to send

JETI's convention, as the user gave it:

| Axis | Stick |
|---|---|
| P1 | right stick, horizontal |
| P2 | right stick, vertical |
| P3 | left stick, horizontal |
| P4 | left stick, vertical |

**Suggested: one new sensor, "TX sticks", 0xDF04A41F** (manufacturer
0xA41F, device 0xDF04; the next after TX timers, 0xDF03):

| Param | Label | Source |
|---|---|---|
| 1 | `P1` | `system.getInputs("P1")` |
| 2 | `P2` | `system.getInputs("P2")` |
| 3 | `P3` | `system.getInputs("P3")` |
| 4 | `P4` | `system.getInputs("P4")` |

- **Value:** as the slots: int14, 1 decimal, unit `%`, -100.0 to 100.0
  (raw = round(v × 1000) for v from -1 to 1).
- **Always:** described and sent whenever DFM-BLE runs, with no menu
  entry and no setting. Four int14 values are 12 bytes, so they fit one
  EX frame (20 data bytes).
- **Values sent screen:** list them there with DFM-BLE's other sensors,
  as shown, not selectable.
- **The slots, the page switch and the timers:** unchanged. A stick the
  pilot has also put in a slot is simply sent twice.

A new sensor rather than params 9 to 12 of "TX controls": that sensor
is left out altogether when no slot is assigned, its params mean slots
(JAFO's Maneuver screen reads "param = slot"), and the sticks are a
different thing to a pilot reading the list. If a fourth sensor is a
problem on your side, params 9 to 12 of 0xDF01 would work for JAFO
too; say which you chose.

## Questions for you

1. **Rate.** The other values go every 200 ms. For sticks drawn live,
   5 a second will look steppy on quick inputs. Can the sticks go more
   often, 100 ms or each loop pass, while the rest stays at 200 ms? If
   that costs too much on the TX or the serial link, 200 ms is
   acceptable to start with; say what you chose.
2. **Signs.** Which way is positive on each axis, as `getInputs`
   returns it: up and right? Say what you see on the emulator and, when
   you can, on the real DS-24 II, so JAFO draws the sticks the right
   way round.
3. **What P1 to P4 are.** Do they give the physical stick position
   (before trims, expo, dual rates and mixes)? That is what the panel
   should show: the pilot's hands, not the servo outputs. And are they
   the same physical axes whatever the TX's stick mode (1 to 4)? If
   the mode changes which P is which stick, say so; JAFO would then
   need the mode, or a setting.
4. **The ESP32.** Does dfmBleESP pass a sensor it hasn't seen before
   (0xDF04) without a change? Its check of device ids was mentioned in
   an earlier note.

## For JAFO (the Mac session's part, later)

- Add 0xDF04 to the TX's own sensors (`SensorKey.fromTX`), so it sorts
  with them and stays out of the "a sensor stopped sending" warning.
- The sticks panel itself. Until then the four values will show in the
  telemetry list and can be linked to any gauge, like a slot.

## Tested

Nothing yet for this note. What was tried today, with DFM-BLE as it is:
a proportional control in a slot on the emulator shows in JAFO's
telemetry list, follows the control, and drives a panel's bar.
