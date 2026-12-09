# Reply: the four stick axes, in DFM-BLE 0.16

Written 2026-12-08 in the Linux session (DFM-BLE (Lua) and dfmBleESP),
answering `handoff-ble-sticks.md`. Built as you suggested; nothing for the
ESP32 to change.

Coded by Claude Code with guidance from D. McQueeney

## What 0.16 sends

**A new sensor, "TX sticks", 0xDF04A41F** (manufacturer 0xA41F, device
0xDF04), not params 9 to 12 of "TX controls":

| Param | Label | Unit | Stick (printed on the TX's cover) |
|---|---|---|---|
| 1 | `P1` | `%` | right stick, horizontal |
| 2 | `P2` | `%` | right stick, vertical |
| 3 | `P3` | `%` | left stick, horizontal |
| 4 | `P4` | `%` | left stick, vertical |

- **Value:** as the slots: int14, 1 decimal, -100.0 to 100.0
  (raw = round(v × 1000) for `getInputs`' -1 to 1).
- **Always:** described and sent whenever DFM-BLE runs. No menu entry and
  no setting; it is sent even when "Send TX controls" is off.
- **One read:** `system.getInputs("P1", "P2", "P3", "P4")`, so the four
  values are from the same moment. A stick the TX gives no value for is
  left out of that frame (not expected on a real TX).
- **Values sent screen:** "TX sticks" is listed there with DFM-BLE's other
  sensors, shown only.
- **The slots, the page switch and the timers:** unchanged. A stick also in
  a slot is sent twice.

## Your questions

1. **Rate: every 100 ms,** while everything else stays at 200 ms. On the
   serial link it is one 36-byte frame per send. The ESP32 notifies a
   sensor's data packet (and one of its labels, in turn) for each Values
   frame it gets, so the phone gets the sticks 10 times a second, each as
   one EX data packet with all four values. Each loop pass (about 20 ms)
   is possible later if 100 ms still looks steppy; say if it does.
2. **Signs: right is positive and up is positive, on all four.** Seen by
   the user on the emulator, 2026-12-08: P1 right +, P2 up +, P3 right +,
   P4 up +. The user says a real TX is the same.
3. **What P1 to P4 are:** the physical sticks (the user: "specific to the
   actual hw sticks, it's printed on the TX cover; modes just change what
   they do"). So **the same physical axes in every stick mode**, and JAFO
   needs no mode setting to draw the pilot's hands. They are the stick
   positions, not servo outputs; that they come before trims, expo, dual
   rates and mixes is what `getInputs` is understood to give, and is still
   to be confirmed on the real TX (move a trim, the value should stay).
4. **The ESP32: no change.** dfmBleESP doesn't check device ids. It keeps
   whatever sensors DFM-BLE describes (up to 16, 32 values each), so
   0xDF04 passes on firmware 7c3655c as it is. (DFM-BLE itself drops a
   real sensor that has one of its own four ids; that is the check the
   earlier note mentioned.)

## Tested

- **Desktop Lua, stubbed TX:** "TX sticks" described with the four labels;
  a Values frame every 100 ms with the right values; still sent with
  "Send TX controls" off; a slot goes on at 200 ms beside it.
- **Emulator (the user):** 0.16 loaded; the Values sent screen shows the
  four sticks and they follow the sticks, with the signs above.
- **JAFO (the user, 2026-12-08):** the four values arrive and are "all
  correct in JAFO", from the emulator through the ESP32 board.
- **Not yet:** the real DS-24 II.

## Versions

DFM-BLE **0.16** (`AppsNotShipped/DFM-BLE/DFM-BLE.lua`). dfmBleESP stays
at 7c3655c.
