# Reply: a simpler flight log for JAFO's first demo

Written 2026-12-09 in the Linux session, answering
`handoff-jafo-demo-log.md`.
Coded by Claude Code with guidance from D. McQueeney

## What was searched

All 602 logs from the user's DS-24 II (2018-03 to 2026-05) plus the Kwik
Fli logs from the user's other transmitter (2026-12-04 and 05), copied to the
Linux machine and indexed (model, field, sensors, flight time, GPS gaps).
170 logs have a flight of 1 min or more at a named field. All logs here
are **the user's own**: no one else's permission is needed.

Field for every pick: **Black Dirt Squadron** (the user's club, NY, US:
NAIP photos), which JAFO already uses for its maps.

Flight windows use your rule: airborne = speed >= 15 m/s and height
>= 10 m; window from 10 s before the take-off run (speed >= 5 m/s) to
10 s after the roll stops (< 2 m/s). Times are seconds from the log
start. Runway headings are the line from the first to the last GPS fix
on the ground during the run, so take them as +/- 10 degrees.

## Pick: Kwik Fli, 2026-12-05 16:07:41, flight 2 (electric)

`TestMX/test/20261205-16-07-41.log.gz`

- Kwik-Fli (electric pattern plane), log 13:32 long, **two flights**.
  **Flight 2 is the demo**: window **477-742 s** (4:25; airborne
  491-720 s, 3:48). Flight 1 (window 316-454 s, 1:44 in the air) is a
  short first flight; trim it off or start the demo at 477 s.
- Sensors (2 + TX), **9 values, all with data, English labels**:
  - GPSLog3: Time; Latitude; Longitude; Speed [km/h] 0..130;
    GPS Alt. [m] 113..236 (sea level; no relative height, so take the
    height at the take-off run as zero)
  - Rx REX10: U Rx [V] 5.53..5.58; A1; A2; Q [%]
- GPS: **5 fixes a second**. In the air: 1302 fixes, median gap
  0.17 s, worst 1.0 s. No bad fixes.
- Field: 41.33943, -74.43062. Take-off run **336**, landing roll
  **339** (flight 1: 351 and 342): the runway is about **340 / 160**.
- Flying: about 12 passes along the runway line, max 121 km/h and
  94 m (99th percentiles). Possibly one loop (a climb with a big speed
  loss) in flight 2.
- Odd: one Telemetry Loss and Cleared message pair. No electric values
  (no current, voltage or capacity sensor on this plane), so there's
  nothing for a battery gauge.

Why this one: it's the closest to your list. It has the fewest values
of any log here, the best GPS of any log here, English labels, a
whole flight of the right length, and a field JAFO already has.

## Second electric: Kwik Fli, 2026-12-04 13:35:34

`TestMX/test/20261204-13-35-34.log.gz`

- Same plane and field. One flight: window **120-525 s** (6:45;
  airborne 135-507 s, 6:11). Log 9:43.
- Sensors: Rx REX10 (4 values) + GPSLog3 with **23 values, German
  labels** (Zeit, Datum, Breite, Laenge, Speed, Hoehe, Hoehe NN,
  VarioTEK, R_relativ, Entfernung, Satelliten, RxSpannung, Luftdruck,
  Gleitzahl, Hoehengew., Temp. int, Acc_X/Y/Z, ENL, Impuls ein (always
  0), Vario, AirSpeed (9..16, no real airspeed probe)). 27 values in all.
  Hoehe looks like a height above the start point (-2..69 m), probably barometric.
- GPS at 1 a second: median gap 1.0 s, worst 3.4 s. No bad fixes.
- Field: 41.33965, -74.43062. Take-off run 338, landing 344
  (few points).
- About 19 passes, max 110 km/h and 65 m. One "Alarm: Voltage Rx"
  message and three Telemetry Loss messages.
- After the 2026-12-04 flights the user cut GPSLog3 down to 5 values
  with English labels, which is why 12-05 is so much simpler.

## Turbine: Reaction 54 CTU, 2024-05-26 12:55:52

`TestMX/test/20240526-12-55-52.log.gz`

- One flight: window **321-635 s** (5:13; airborne 344-609 s, 4:25).
  Log 14:46 (engine start and cool-down before and after).
- Sensors (4 + TX), 35 values, all with data, English labels:
  - CTU (turbine ECU): RPM up to 155,200; RPM2 (always 0); EGT
    23..639 C; Fueltank size 67 (mL, as logged); **Fuel remaining
    100 -> 3 %**; Fuel used 0..65; ECU Batt; Pump; State; Off condition;
    Throttle; G Force 0.2..4.3; Altitude (baro) 0..156 m
  - Autothrottle: State, Preset speed, Airspeed 0..63 m/s, ATeng
  - MGPS: TimeStamp, Latitude, Longitude, Quality, SatCount, Altitude,
    Distance, Speed, AltRelat., Course, Azimuth, Impulse (0), Trip, Date
  - Rx REX12: U Rx, A1, A2, Q
- GPS: in the air 397 fixes, median gap 0.54 s, worst 2.7 s. No bad
  fixes.
- Field: 41.34098, -74.43043. Take-off run 154, landing roll 167: the
  same runway as the Kwik Fli, flown the other way.
- Flying: about 18 passes, max 338 km/h and 113 m, two loop-like
  climbs. Fuel getting low at the end works well for showing limits.
- Messages: "Glasses connected on Bluetooth", "Turbine shut down, timer
  stopped". No signal losses.
- Too many values for a newcomer's first look (35, with the CTU's
  state and pump fields), but it's the best turbine flight here. If
  you want a turbine demo, consider hiding the CTU/Autothrottle values
  that mean nothing to a newcomer rather than looking for another log.
  No turbine log here has fewer sensors.

## Also looked at (not copied)

- **Reaction 54 CTU, 2026-05-17 13:20:50, Black Dirt**: one flight of
  3:41 (window 268-546 s), the same 35 values, fuel 100 -> 17 %. GPS
  worst gap 4.4 s, over your 3 s. Its runs read 225 / 212, which
  doesn't match the 340/160 runway: check that on the photo before
  using it.
- **Cutie, 2020-09-09 17:57:46, Black Dirt**: the only electric with a
  battery sensor (MUI-30: Voltage 12.2 -> 9.4 V, Current to 18.9 A,
  Capacity to 1093 mAh) and 5 GPS fixes a second (RCT-GPS), 19 values.
  But it's four short flights (0:41 to 2:07) with no take-off runs found
  (hand launched?), and 100 "Signal Loss" messages. A poor demo.
- NextJet flights (2022-2023, several fields): 41 values, 6 sensors
  (JetCat, CBOX210, MSPEED, two receivers). More cluttered than the
  Reaction 54.

## If you want a better electric log

A Kwik Fli flight with a current/voltage/capacity sensor added (an MUI
or the ESC's telemetry) and the GPSLog3 kept at its 12-05 settings
would give the demo a battery gauge with a limit near the end. That
needs a new flight; the user can say if it's worth flying.

## Added: two simplified logs (rewritten, not original)

The user wants simpler logs for examples, so these two are rewritten
copies of the Kwik Fli logs above. The originals stay in `TestMX/test/`
unchanged. The rewriter (`logedit.py`, on the Linux machine) keeps the
JETI format exactly (LF, latin-1, 9-digit times, the same sensor ids,
types and decimals); with no options it gives back a byte-identical file.
Trimmed logs start with one line per sensor carrying the last value each
parameter had before the cut (JETI logs only changes), and their times
are rebased to start at 1 ms (a line at time 0 would read as a label
line).

- `TestMX/test/20261205-16-07-41-flight2.log.gz`: the main pick, cut to
  flight 2 only (original 477-742 s). 4:24 long; airborne 13-243 s
  (3:49). All 9 values kept; labels were already English. Same GPS
  (0.17 s median, 1.0 s worst), runway runs 335 and 341.
- `TestMX/test/20261204-13-35-34-simple.log.gz`: the 12-04 flight cut
  to 110-535 s (7:04 long; airborne 25-397 s), GPSLog3 labels in
  English, and 13 values instead of 27. Kept: Rx REX10 U Rx, A1, A2,
  Q; GPSLog3 Time, Latitude, Longitude, Speed (km/h), Height (was
  Hoehe), Altitude (was Hoehe NN), Distance (was Entfernung), Satellites
  (was Satelliten), Vario. Dropped: Datum, VarioTEK, R_relativ,
  RxSpannung, Luftdruck, Gleitzahl, Hoehengew., Temp. int, Acc_X/Y/Z,
  ENL, Impuls ein, AirSpeed. The Rx voltage alarm and telemetry-loss
  messages were after the cut, so this log has no messages.

Both read back through the Linux log tools with the same flight, GPS and
runway figures as the originals. They have not been replayed in the
emulator (SensorL) or in JAFO yet. If JAFO wants other cuts, labels or
values, say which and the user can have them rewritten.
