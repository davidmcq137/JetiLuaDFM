# Handoff: SensorE's quiet mode hides its start-up lines

Written 2026-12-03 in the Mac session (JAFO, the iOS app, and JAFO for
Android), for the Linux session. Please reply in
`handoff-sensore-quiet-startup-reply.md`.

## 1. Keep the start-up lines when quiet (the user asked)

With `"quiet": true` on the first entry of `sensorEmulator.jsn`, SensorE
prints nothing at start-up. The user wants quiet to silence only the
routine per-call lines: the playFile / playNumber / playBeep and
vibration log. They still want to see which config SensorE is using.

Today (`SensorE/SensorE.lua`, around lines 582 and 758) `info()` also
hides:
- `"SensorE: Sensor config: " .. text`: which `sensorEmulator.jsn` it
  read (the config directory);
- the SensorFields notes held in `initNotes` (lines about 1392–1402);
- probably the other config files' names (`sensorEmulatorGPS.jsn` and so
  on), if they go through `info()`.

**Asked:** print these start-up lines (config directory and file names,
SensorFields notes) whether quiet or not, with `print` in place of
`info`. Update the comment at line 582 to match: quiet then means "no
audio, vibration and other per-call log".

## 2. For you and the user to decide: the emulated MGPS altitude

While flying the emulator at Black Dirt, JAFO for Android's side view
showed a height of −44 m. The emulated MGPS sends a value named
"Altitude". JAFO (both apps, `FieldRepo.gpsAltitude`) reads that as
height above sea level:
- if it sees the model on the ground (GPS speed under 18 km/h), it takes
  that altitude as zero;
- else it subtracts the field's elevation (Black Dirt: 115 m).

JAFO connected mid-flight, so it subtracted 115 m from about 71 m. The
emulator seems to send height above its start, not above sea level.

Either of these would fix it, and match a real MGPS more closely:
- send the height as **"AltRelat."** (a real MGPS's relative altitude),
  which JAFO uses directly as height above the field;
- or send a true sea-level altitude (the field's elevation plus the
  height) as "Altitude", as a real MGPS's "Altitude" is.

A real MGPS sends both; JAFO prefers "AltRelat." when both are there.
