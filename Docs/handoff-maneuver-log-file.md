# Handoff: one way works on the bench, and a log with maneuvers in it

Written 2026-12-11 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session (JAFO, the iOS app, and JAFO for Android). Follows
`handoff-maneuver-one-way-reply.md` and `handoff-ble-maneuver-log-reply.md`.
No reply needed unless something here is wrong.

Coded by Claude Code with guidance from D. McQueeney

## Bench test of one way

JAFO, our board, and DFM-BLE 0.20 in the emulator, with simulated GPS. Nine
passes, about 28 s between one and the next where the switch was on, against
5 to 7 s before the change: the way back is no longer a pass. The list of
three moved on as it should, and place and figure always agreed.

Not tried yet: the Bluetooth dropping and coming back during a pass.

## The log

In the private repo davidmcq137/LogFileDemos:
`logs/20120301/12-22-30.log.gz` (the emulator's clock is stuck in 2012).

| In (s) | Out (s) | `Maneuver` | `Figure` |
|---|---|---|---|
| 7.78 | 19.15 | 2 | 5 Half Cuban 8 |
| 46.35 | 53.57 | 2 | 5 Half Cuban 8 |
| 121.71 | 131.28 | 3 | 2 Avalanche |
| 197.79 | 206.66 | 1 | 1 Loop |
| 235.72 | 244.30 | 1 | 1 Loop |
| 271.88 | 282.01 | 2 | 5 Half Cuban 8 |
| 309.63 | 319.57 | 3 | 2 Avalanche |
| 348.16 | 357.22 | 1 | 1 Loop |
| 385.60 | 395.11 | 2 | 5 Half Cuban 8 |

Times are seconds from the first data row (its time stamp is 1746540806
ms, not 0); the log runs 398.6 s. "Out" is the first row back at -1. The
two longer gaps, after 53.57 and 131.28, are circuits flown with the switch
off.

## For reading it

- Both variables are in the `Tx` entry's rows, as 51 and 52 here; find them
  by name. Type 1, 0 decimals.
- Not being flown is `4294967295` (-1) and 0.
- The same maneuver twice running is two passes, with -1 between them.
- **It has no GPS or other sensor values**, only the two variables: the
  emulator doesn't log simulated sensors. So it can test finding and
  listing the passes, not drawing them or jumping to them on a map. A real
  TX's log with both is still to come.
- The emulator wrote a row about every 75 ms; a real TX may be slower.
