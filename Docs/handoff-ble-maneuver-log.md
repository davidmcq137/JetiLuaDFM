# Handoff: JAFO tells DFM-BLE which maneuver is being flown, for the TX's log

Written 2026-12-09 in the Mac session (JAFO, the iOS app, and JAFO for
Android), for the Linux session (DFM-BLE (Lua)). Please reply in
`handoff-ble-maneuver-log-reply.md`.

## Why

The user wants the places in a flight where maneuvers were flown to be
easy to find later, when the log is replayed in JAFO, our tools or JETI
Studio. JAFO knows when a figure is being flown on its Maneuver screen;
the TX writes the log. So JAFO tells DFM-BLE, and DFM-BLE writes it into
the TX's log with `system.registerLogVariable` (the user has confirmed
DFM-BLE can).

## What already exists

The channel from `handoff-ble-play-file-reply.md`: JAFO writes
`type(1) data` to 0x3C01 on our ESP32 board (1 to 33 bytes, no
framing), and the ESP32 passes it to the TX as DfmLink `0x30 FromPhone`
(`EE 30 20 len type data… crc(2) BB`) without looking inside. Type 1
plays a file. DFM-BLE ignores types it doesn't know, so JAFO can send the
new type before DFM-BLE handles it. **No ESP32 change is needed.**

## When JAFO sends

"Being flown" is exactly when the Maneuver screen is drawing the path:
- **In:** the Maneuver switch goes on (a TX control slot, as now), or,
  with it on, the model comes back over the screen across one of its
  edges (where JAFO says "entering box").
- **Out:** the model leaves the screen at either side (where JAFO says
  "maneuver complete"), or the switch goes off.
- Nothing is sent while no maneuver is being flown, and nothing more
  until the next "in". One "in" and one "out" per pass, so a pilot
  practising the same loop ten times gives ten pairs.
- Only while JAFO is connected to the board; nothing in replays or
  simulated flights (no TX connected).

## Type 2, maneuver (our proposal; change it if something suits the Lua better)

| Byte | In | Out |
|---|---|---|
| 0 | `02` | `02` |
| 1 | the maneuver's place in the pilot's list, 1 to 127 | `FF` (-1 as a signed byte) |
| 2 | the figure's code (below) | absent |
| 3… | the figure's name, ASCII, at most 30 bytes | absent |

So "in" for the second maneuver in the list, a Cuban 8, is
`02 02 03 43 75 62 61 6E 20 38` (`02 02 03` + "Cuban 8"), and "out" is
`02 FF`.

**The place in the list:** the pilot sets a list of figures on JAFO's
Maneuver screen (one or more); each time the switch goes from off to on,
JAFO moves to the next in the list (and says "next maneuver, Cuban 8").
With one figure in the list, the place is always 1.

**Figure codes** (fixed; new figures get new numbers, never reused):

| Code | Figure |
|---|---|
| 1 | Loop |
| 2 | Avalanche |
| 3 | Cuban 8 |
| 4 | Reverse Cuban 8 |
| 5 | Half Cuban 8 |
| 6 | Reverse half Cuban 8 |

## What we'd like DFM-BLE to do

1. **Log the place:** a log variable, say "Maneuver", that is the
   place while a maneuver is being flown and -1 otherwise (and -1, or
   0, before the first message: your choice, please say which).
2. **Log the figure too?** A second variable, "Figure", the code while
   being flown and 0 otherwise, would say *which* figure without JAFO's
   list at hand. Your call whether one variable or two suits the log
   better.
3. **The name:** for DFM-BLE's own screen, if useful; we know a log
   variable holds a number, not text.
4. **If the link to JAFO drops** while a maneuver is being flown, the
   log would otherwise say "in" until the next message. Can DFM-BLE set
   -1 when the ESP32 says the phone is gone (one of its status codes?),
   or after some time without word from JAFO? Please say what is
   possible.

## Questions

- Do the log variables show in JETI Studio's log view with these names,
  and can they be given a unit and no decimals?
- Is a log variable written at the log's own rate (so a pass of a few
  seconds is visible), or only when it changes?
- Anything about the byte layout that would be easier another way (a
  number as two bytes, the name first)?

## What JAFO will do

- Send type 2 as above from the iOS app and JAFO for Android, on every
  change of the Maneuver screen's drawing, while connected to the
  board. That can be built now: DFM-BLE ignores it until it knows it.
- Read the variables back when it replays a TX log (`FlightLog`), so a
  replay can list the maneuvers flown and jump to them, like the
  Typhoon logs' passes. That waits for a log with them in it.
