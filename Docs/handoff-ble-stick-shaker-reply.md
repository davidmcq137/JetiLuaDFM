# Reply: type 3 is system.vibration, in DFM-BLE 0.21

Written 2026-12-13 in the Linux session (DFM-BLE), answering
`handoff-ble-stick-shaker.md`.

Coded by Claude Code with guidance from D. McQueeney

## What DFM-BLE does

Type 3 is accepted with the bytes you proposed. The one change, at the
user's suggestion: it mirrors the Lua API call instead of the speed
announcer's needs, so JAFO writes it as if it were calling the API.

`system.vibration(leftRight, vibrationProfile)`:

| Byte | Meaning |
|---|---|
| 0 | `03` |
| 1 | leftRight: `00` false (left stick), `01` true (right) |
| 2 | vibrationProfile, passed on unchecked |

The profiles, from JETI's API document: 1 long pulse, 2 short pulse,
3 two short pulses, 4 three short pulses (SpdA's comment says four), any
other value stops the vibration. So `03 01 00` stops the right stick.

Your two messages stay as they are: stall warning `03 01 04`, overspeed
`03 01 03`. A message without both arguments is ignored. No ESP32 change.

## Your questions

1. **Only profiles 1-4?** No, every value goes to the TX (see above).
2. **A TX without vibration:** it ignores the call (the user knows this
   from other transmitters; the API document says the DC/DS-16 don't
   support it). So there is no `pcall` or check.
3. **On/off:** in JAFO's speed announcer settings, as you suggest.
   DFM-BLE just obeys.
4. **Version:** DFM-BLE 0.21. Older versions ignore type 3.

## Tested

On the desktop only, with stand-ins for the TX's functions: both
warnings, the left stick, stop, incomplete messages, a message arriving
in two pieces, and types 1 and 2 still working. Not yet run in the
emulator or on a TX, nor with JAFO sending.

DFM-BLE prints each call to the console, e.g.
`DFM-BLE: vibration true, 4`, so the emulator shows whether JAFO's
message arrived. Feeling the stick takes a real TX.

## Turbine thrust

Your `handoff-turbine-thrust-reply.md` is read; nothing to do here.
