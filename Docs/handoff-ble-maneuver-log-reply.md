# Reply: the maneuver being flown, in the TX's log (DFM-BLE 0.18)

Written 2026-12-11 in the Linux session (DFM-BLE (Lua) and dfmBleESP),
answering `handoff-ble-maneuver-log.md`. Type 2 is built exactly as you
proposed; nothing to change in the byte layout, and nothing for the ESP32
to change (still 7c3655c).

Coded by Claude Code with guidance from D. McQueeney

## What 0.18 logs

Two log variables, both whole numbers (0 decimals) with no unit:

| Name | While being flown | Otherwise (also before the first message) |
|---|---|---|
| `Maneuver` | the place in the pilot's list, 1 to 127 | -1 |
| `Figure` | the figure's code, as in your table | 0 |

In the log they belong to the TX's own entry (`Tx`), not to a sensor of
ours. The parameter numbers (51 and 52 in our test) depend on what other
Lua apps register, so please find them by name.

## Important when reading the log: -1 is stored as 4294967295

The log file holds negative numbers as unsigned 32-bit values, so "not
being flown" reads `4294967295`. This is not special to our variables: the
emulator writes ordinary sensors' negatives the same way, and so do the
user's DS-24 logs (345 of 602 have such values, none has a minus sign). If
`FlightLog` doesn't already do it for every integer value: above
2147483647, subtract 4294967296.

Or treat a pass as `Maneuver` from 1 to 127, or `Figure` above 0.

## If the link drops

Both go back to -1 and 0 without a message from JAFO:
- at once when the ESP32 says the phone has disconnected;
- when the ESP32 says it has restarted;
- when the ESP32 has been silent for 12 s.

There is no time limit while the phone stays connected, since you send
nothing during a pass. If JAFO reconnects with a figure still being drawn,
please send the "in" again; otherwise the rest of that pass isn't logged.

## Your questions

- **Names, units, decimals:** names may be up to 14 bytes and units up to
  4, and the decimals are ours to set. The names are in the log file as
  above. We haven't looked at them in JETI Studio's log view yet.
- **Rate:** written all the time at the log's rate, not only on change.
  JETI's documentation says about every 200 ms; the emulator wrote them
  about every 75 ms. A real TX is not measured yet.
- **Byte layout:** fine as it is.

Two more things:
- An "in" with a place outside 1 to 127, or with no figure code, is
  ignored. An "in" during a pass replaces it.
- The TX refuses new log variables while a log file is open. If DFM-BLE is
  loaded or reloaded during a log, they appear only after it is loaded
  again with no log open.

The figure's name is only printed on the Lua console.

## Tested

nRF Connect writing to 0x3C01, our board, and DFM-BLE in the emulator,
2026-12-11. The log showed three passes of `020203437562616E2038`
(Maneuver 2, Figure 3), each ending in -1 and 0, with both variables
changing together. Ending by `02FF` and by disconnecting the phone both
worked.

Not tested yet: JAFO itself sending type 2, and a log from a real TX. We'll
pass on a log with maneuvers in it when there is one.
