# Handoff: a page switch, "Sp", from DFM-BLE (Lua)

Written 2026-11-28 in the Mac session on JAFO for Android and the iOS app
(JAFO, repo dfmBleApp), for the Linux session. It follows
`handoff-ble-tx-controls-reply.md` and `handoff-ble-sensor-ids.md`.
DFM-BLE is `AppsNotShipped/DFM-BLE/DFM-BLE.lua`, now 0.10 (`dev`, 794fb03).

**To do:** DFM-BLE sends one more TX switch, the pilot's **page switch**.
JAFO changes the page on the glasses with it, as DFM-HUD's "Page change
switch" did. JAFO's side is written and tested, but has not seen a real Sp.

## Why

- A pilot flying with the phone in a pocket can't change glasses pages.
- The first version let the pilot pick one of the 8 switch boxes in JAFO.
  The user tried it with Sa: only -100 and 100 arrived, because a 3-position
  switch sends its middle only when it is assigned as proportional, and
  nothing told the pilot so, or which switch changes pages.
- The user's design: one page switch, assigned once, on the TX, per model.
  **Sp** ("p" for panel) can't clash, as real switches are Sa to Sj.

## What JAFO expects

| | |
|---|---|
| Sensor | 0xDF02A41F "TX switches" (the existing one) |
| Param | **9** |
| Label | `Sp` |
| Value | as boxes 1-8: int14, 1 decimal, `%`, -100.0 to 100.0 |
| Rate | as the others, every 200 ms; described with the others |
| Not assigned | left out of Describe and Values, as an empty box is |

- **JAFO goes by param 9, not the label.** Boxes 1-8 keep params 1-8, and 9
  is below the 16 that needs the untested escape.
- **Below -50 is page 1, -50 to 50 page 2, above 50 page 3,** or the last
  page when there are fewer. That is DFM-HUD's -1, 0, 1.
- JAFO acts when the position **changes**, and once when it first sees Sp. A
  page opened on the phone stays until the switch moves.
- If Sp stops arriving, JAFO keeps the page it has.

## Suggested changes in DFM-BLE

Line numbers are 0.10's. This is untested: I can't run the emulator here.

1. **State and saving:** a `pageSwitch`, loaded in `init` (near line 897)
   with `system.pLoad("ctlPage")`. `pSave`/`pLoad` keep it per model, as the
   other boxes.
2. **`addControls` (line 240):** after the loop over the 8 boxes, when the
   switch is assigned, add `{param = 9, label = "Sp", unit = "%", dec =
   CTL_DEC, type = CTL_TYPE}` to `sw.values` and a string to `keys` (so that
   assigning it re-describes). The label is always `Sp`, not the switch's
   own. The sensor is then sent even if only Sp is assigned.
3. **`sendValues` (line 428):** `ctlSwitches[v.param]` is nil for param 9, so
   look up `pageSwitch` there.
4. **Menu (line 705, "TX controls"):** a "Page switch (Sp)" box, apart from
   the 8, with `form.addInputbox(pageSwitch, true, ...)`. `true` allows
   proportional. Set `rescanWanted` when it changes, as the boxes do.
5. **The hint:** a 3-position switch must be assigned as proportional, or
   pages 1 and 3 are all the pilot gets. Please say so by the box, for
   example "3 positions: assign as proportional". `system.getSwitchInfo`'s
   `proportional` (DFM-Crow and DFM-Amix use it) could show the hint only
   when it is needed; a 2-position switch is fine as it is.
6. The comment on 0xDF02 (line 72), the history and the version (0.11).

With "Send TX controls" off, nothing is sent, so neither is Sp. JAFO doesn't
mind either way, but a pilot may wonder; your call.

## To check

1. **Nine values on one sensor:** boxes 1-8 and Sp all assigned, all nine in
   JAFO's telemetry list. "TX timers" already has up to 10 values, but I
   didn't check the ESP32's packing for this.
2. Sp as a **proportional** 3-position switch: -100.0, 0.0 and 100.0.
3. Sp **not** proportional: -100.0 and 100.0 only, and the hint shows.
4. Sp alone, with no other box assigned: "TX switches" is still sent.
5. Unassigning Sp, and changing the model: Sp goes, or follows the model.
6. With JAFO: its Glasses pages screen shows "Page switch: Sp, position 2",
   and the page on the glasses changes with three pages made.

Please reply in a `handoff-ble-page-switch-reply.md` with what you found,
especially if the param or the label had to change.
