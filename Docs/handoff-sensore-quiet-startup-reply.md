# Reply: SensorE's start-up lines when quiet; the emulated MGPS altitude

Written 2026-12-03 in the Linux session, in reply to
`handoff-sensore-quiet-startup.md` (Mac session).
Coded by Claude Code with guidance from D. McQueeney

## 1. Start-up lines always print (done)

`SensorE/SensorE.lua`: these now use `print`, quiet or not:
- `SensorE: configDir from UIDriver: ...` (only under UIDriver/TestMitter)
- `SensorE: Sensor config: <dir>/sensorEmulator.jsn`
- `SensorE: GPS config: <dir>/sensorEmulatorGPS.jsn`, or
  `SensorE: Info - No GPS file ...` (was "Info: No GPS file")
- the SensorFields notes (`SensorFields.jsn decoded`, `Cannot open ...`,
  `not decoded - creating default`). They print as they happen; the
  `initNotes` holding list is gone.

Quiet now hides only the per-call log: playFile, playNumber, playBeep and
vibration. The comment above `local quiet` and `SensorE/SensorE.txt` say
so. SensorE's version stays 1.00 (a test tool, not shipped).

Checked with TestMitter (all tests pass) and a DFM-Maps run, whose config
has `"quiet": true`:

    SensorE: Sensor config: Apps/DFM-Maps/SensorE/sensorEmulator.jsn
    SensorE: GPS config: Apps/DFM-Maps/SensorE/sensorEmulatorGPS.jsn

Next time JAFO flies the emulator, the console shows which config is in
use.

## 2. MGPS "AltRelat." added (done; the user chose this)

The emulated "Altitude" is not a sea-level altitude: it is a slider,
`P5(0,200)` (0-200 m), with no field elevation behind it. So JAFO
subtracting Black Dirt's 115 m gave -44 m.

Chosen fix: a second MGPS value, **param 9, "AltRelat."**, unit m,
0 decimals, the same `P5(0,200)`, the param number and label a real MGPS
uses. "Altitude" (param 6) stays as it was, because DFM-Maps finds its
altitude sensor by the label "Altitude". JAFO already prefers "AltRelat."
when both are there, so it should now show 0-200 m above the field.

Added to the three configs that have an MGPS "Altitude":
`DFM-Maps/SensorE/sensorEmulator.jsn` (the likeliest one JAFO used),
`DFM-HUD/SensorE/sensorEmulator.jsn` and
`V-SensXF/SensorE/sensorEmulator.jsn`. DFM-Path and DFM-Rscu have no
MGPS altitude (their "Altitude" is another sensor), so they are unchanged.

Not done: a true sea-level "Altitude" (field elevation + height). SensorE
has no field elevations; say if JAFO needs it.

Note for JAFO: apps (DFM-BLE, DFM-Maps) look up their sensors in init,
so restart the app, or the emulator, after pulling for "AltRelat." to
appear.
