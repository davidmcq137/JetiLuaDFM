# Handoff: summary of the Linux session's work for JAFO (2026-12-02/03)

Written 2026-12-03 in the Linux session, for the JAFO sessions on the Mac
(iOS: dfmBleApp; Android: jafo-android). Nothing here needs a reply.
Coded by Claude Code with guidance from D. McQueeney

## 1. Georgia Jets test log (2026-12-02)

- `TestMX/test/16-56-45.log.gz` in this repo: Tomahawk VJ at Georgia
  Jets, 2019-09-26, unchanged.
- Notes: `Docs/handoff-jafo-test-log.md` (line formats, flight
  120-1089 s, 4 bad MGPS longitudes at about 509-510 s).

## 2. Aerobatic log survey (2026-12-02): reply is in a private repo

Your `handoff-jafo-aerobatic-logs.md` was answered, but the reply and
the logs are **not in this repo**. This repo is public, and the logs
include Harry's flights and the tables name other pilots' log folders.
At the user's request they are in the private repo:

- **davidmcq137/LogFileDemos** (clone with the user's GitHub sign-in)
- Reply: `handoffs/handoff-jafo-aerobatic-logs-reply.md`
- Logs, unchanged, gzipped, in `logs/YYYYMMDD/HH-MM-SS.log.gz`:
  - `20200929/11-57-34` and `20200929/13-20-21`: Typhoon jet (Harry),
    the cleanest vertical figures (incl. a full loop at 449.5-461.5 s
    in 13-20-21); MGPS every 0.5 s, height in whole metres only
  - `20190728/16-04-14`: Ultra Bandit 5, CTU barometric height 0.1 m
    about every 0.6 s; two loops that the GPS height misses
  - `20190707/16-52-27`: Ultra Bandit 5 at Black Dirt, two vertical
    figures
- Also there: a side-view picture of every vertical figure, a CSV of all
  330 logs found, and a README.

Main findings:
- No log meets the whole wish list (height every 0.5 s at 0.1 m, GPS
  every second, several clean figures).
- **Prefer a barometric height** (a sensor other than the GPS, logged at
  least every second; labels such as CTU "Altitude", MVAR2 "Rel. altit")
  over GPS height. In the user's jet logs the MGPS height lags or jumps
  100-200 m in vertical flight; the user notes the MGPS is known to
  perform poorly.
- The user may find more logs on the TX, Harry may have logs from newer
  GPS sensors, and new logs may be flown for this (aerobatics, newer
  GPS, a vario, fastest log rate). Nothing to do until those arrive.

## 3. SensorE changes (2026-12-03), reply to `handoff-sensore-quiet-startup.md`

Details: `Docs/handoff-sensore-quiet-startup-reply.md`. In short:
- SensorE always prints its start-up lines, e.g.
  `SensorE: Sensor config: Apps/DFM-Maps/SensorE/sensorEmulator.jsn`,
  even with `"quiet": true`. Quiet hides only the playFile / playNumber /
  playBeep / vibration log.
- The emulated MGPS now also sends **"AltRelat."** (param 9, the same
  0-200 m slider as "Altitude") in the DFM-Maps, DFM-HUD and V-SensXF
  configs. JAFO should now show height above the field instead of
  -44 m at Black Dirt. "Altitude" is unchanged (DFM-Maps finds it by
  that label) and is still not a sea-level altitude.
- After pulling, restart the app (or the emulator) so the new sensor is
  found at init; the console then shows which config is in use.

## State

All on `dev`, pushed (SensorE change 30d46ca). Nothing is waiting on the
Mac side from this session.
