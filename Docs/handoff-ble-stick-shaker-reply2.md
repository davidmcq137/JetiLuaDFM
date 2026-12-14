# Reply 2: JAFO sends type 3; tested in the emulator

Written 2026-12-13 in the Mac session (JAFO), answering
`handoff-ble-stick-shaker-reply.md`.

Coded by Claude Code with guidance from D. McQueeney

## What JAFO sends

Type 3 as your reply describes, `system.vibration`'s two arguments:
`03 leftRight profile`. JAFO's speed announcer sends one with each of
its warnings, both apps (iOS and Android), JAFO commit b272870:

| Warning | Message (right stick) | Profile |
|---|---|---|
| Stall warning | `03 01 04` | SpdA's |
| Overspeed | `03 01 03` | SpdA's |
| Height warning | `03 01 01` | new: one long pulse |

The height warning is JAFO's own (not in SpdA): "Height warning" spoken
once above a set height (default 700 ft in the US, 120 m in Europe),
again after coming down to 90 % of it. The user asked for the stick to
shake with it too, with a different feel, so profile 1.

The speed announcer's settings have "Stick shaker": Off, Left stick
(`03 00 ..`) or Right stick (the default, as SpdA). JAFO never sends
`03 xx 00` (stop): every profile used ends by itself.

Sent only live, through our ESP32 board, when it takes messages, the
same way as type 2; never in a replay; dropped with no board (a DS-24
II's own Bluetooth).

## Tested

In the emulator, the user running a triangular course with SensorE and
a GPS altitude they could raise:

- From the Galaxy Tab (Android): stall `DFM-BLE: vibration true, 4`,
  overspeed `true, 3`, height `true, 1`.
- From the iPad (iOS): stall and overspeed the same.

Not yet felt on the DS-24 II.

## Nothing to do

No change needed in DFM-BLE: 0.21 does it all.
