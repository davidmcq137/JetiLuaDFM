# SensorE: simulated telemetry sensors for the JETI emulator

SensorE is a Lua app for the JETI Studio DC/DS emulator. It replaces the
telemetry calls (`system.getSensors`, `system.getSensorByID` and others)
with its own, which return values you describe in a JSON file: a slider,
a waveform, any Lua expression, or a simulated GPS flight. The app you
are testing is not changed in any way. It calls the normal JETI API and
gets sensors, as it would on a transmitter.

SensorE also logs the audio and vibration calls to the console (the
emulator plays no sound), and gives the emulator a working clock.

On a real transmitter SensorE replaces nothing.

Its companion app [SensorL](../SensorL/SensorL.md) does the same job from a recorded flight: it
replays a transmitter log file through the same calls (section 9).

Contents:
[1 Quick start](#1-quick-start) ·
[2 Where the config is read from](#2-where-the-config-is-read-from) ·
[3 sensorEmulator.jsn](#3-sensoremulatorjsn) ·
[4 Lua expressions](#4-lua-expressions) ·
[5 sensorEmulatorGPS.jsn](#5-sensoremulatorgpsjsn-the-flight-simulator) ·
[6 Time and date](#6-time-and-date) ·
[7 What SensorE replaces](#7-what-sensore-replaces) ·
[8 Examples](#8-examples) ·
[9 Use with the test tools](#9-use-with-the-test-tools) ·
[10 Console messages and problems](#10-console-messages-and-problems) ·
[11 History and licence](#11-history-and-licence)

Paths that start with `Apps/` are from the emulator's folder, the parent
of `Apps/`.

---

## 1. Quick start

Ready-made configs are in `SensorE/examples/`: `slider`, `waveforms`,
`battery` and `gps-figure`. To use one, put
`{"configDir": "Apps/SensorE/examples/slider"}` in `Apps/SensorE.jsn`;
there's nothing to copy. The steps below build a config of your own.

1. Put SensorE where the emulator loads apps from. Copy
   `SensorE/SensorE.lua` to `Apps/SensorE.lua`, or link it:
   ```sh
   cd Apps && ln -s SensorE/SensorE.lua SensorE.lua
   ```
2. Make a folder `Apps/MyApp/SensorE/` for your app (here `MyApp`) and
   put this in it as `sensorEmulator.jsn`:
   ```json
   [
     {"id": 1, "param": 0, "sensorName": "", "label": "Demo"},
     {"id": 1, "param": 1, "type": 1, "decimals": 0,
      "sensorName": "Demo", "label": "EGT", "unit": "°C",
      "luaExp": "P5(0,800)"}
   ]
   ```
   This is one sensor, "Demo", with one value, "EGT", which follows
   slider P5 from 0 to 800.
3. Tell SensorE to use that folder. `Apps/SensorE.jsn`:
   ```json
   {"configDir": "MyApp"}
   ```
4. In the emulator, add SensorE and your app to the model's Lua
   applications. The order doesn't matter (section 7). Your app's
   sensor menu now lists "EGT". Move P5 and the value follows.

The console shows SensorE's version and what it read:

```
SensorE: version 1.0.1208a
SensorE: Sensor config: Apps/MyApp/SensorE/sensorEmulator.jsn
SensorE: Info - No GPS file Apps/MyApp/SensorE/sensorEmulatorGPS.jsn
```

SensorE has two telemetry windows you can put on the main screen:
"Sensor Emulator Sensors" (the first 8 values that were read, with
their minimum and maximum) and "Sensor Emulator Variables" (the numbers
visible to expressions).

To try it with no setup at all, leave `configDir` out. SensorE then uses
its own sample config in `Apps/SensorE/SensorE/`: three analogue
sensors, a GPS flying a figure, and three sequences.

---

## 2. Where the config is read from

A config is a folder with one or two files:

| File | What it holds |
|---|---|
| `sensorEmulator.jsn` | the sensors and their values (section 3) |
| `sensorEmulatorGPS.jsn` | optional: the flight simulator for a GPS (section 5) |

By convention each app keeps its config in `Apps/<App>/SensorE/`.

**Which folder.** `Apps/SensorE.jsn` names it in `configDir`:

| `configDir` | Folder used |
|---|---|
| `"DFM-Maps"` | `Apps/DFM-Maps/SensorE` |
| `"DFM-Rscu/maps"` | `Apps/DFM-Rscu/SensorE/maps` (a variant, see below) |
| `"Apps/anything/at/all"` or `"Apps"` | that folder, as written |
| missing, or no `Apps/SensorE.jsn` | `Apps/SensorE/SensorE`, the sample |

Only the key `configDir` is read, so you can keep other choices in the
file under other names and rename one to switch:

```json
{"configDir": "DFM-Maps", "configDir1": "DFM-HUD", "configDir2": "DFM-InsP"}
```

**Variants.** A subfolder of a `SensorE` folder is a variant. It holds
only the files that differ: a file missing from
`Apps/DFM-Rscu/SensorE/maps/` is read from `Apps/DFM-Rscu/SensorE/`. So
one app can have several flights that share one sensor list.

**Under UIDriver.** When UIDriver runs, it chooses the folder and
`Apps/SensorE.jsn` is not used (section 9).

**When it is read.** The first `system.getSensors()` call loads the
config and starts the simulation (`t` = 0). Later calls return the list
without loading again, unless the folder or the text of a file has
changed; then everything is loaded and the simulation starts again.

**After editing a config.** You can edit the files while the emulator
runs. Then reload the Lua apps: F2 on the emulator's User Applications
screen, or Reload on its Lua console. All apps start again, your app
calls `getSensors()` in its `init`, and SensorE reads the new files.
There is no need to close the emulator. The same applies after
changing `configDir` in `Apps/SensorE.jsn`.

---

## 3. sensorEmulator.jsn

The file is a JSON array with the same entries that
`system.getSensors()` returns on a transmitter: for each sensor one
header entry (`param` 0), followed by one entry for each of its values.
An easy way to start is to dump `getSensors()` from a real model and
add a `luaExp` to each value.

### 3.1 Entry fields

| Field | Needed | Meaning |
|---|---|---|
| `id` | yes | sensor ID; the same for the header and its values |
| `param` | yes | 0 for the header, 1 or more for a value |
| `label` | yes | header: the sensor's name; value: the value's name |
| `sensorName` | yes | the sensor's name on value entries (`""` on the header, as on a TX) |
| `type` | values | 1 = a number, 5 = time or date, 9 = GPS coordinate; other types are treated as numbers |
| `decimals` | values | as on a TX. For type 5: 0 = time, anything else = date. For type 9 SensorE sets it (the hemisphere) |
| `unit` | values | the unit, `""` for none. It must be present |
| `luaExp` | no | a Lua expression; its result is the value (section 4) |
| `luaFunc` | no | Lua statements, run before `luaExp` (section 4) |

A value with no `luaExp` and no `luaFunc` reads 0.

SensorE passes these fields to the app, and adds `value`, `min` and
`max` (lowest and highest value since the config was loaded) and
`valid`, which is always true. `getSensorByID` returns nil for an
ID/param that isn't in the file, and for `param` 0.

**GPS coordinates** must be type 9 with `param` 2 for the latitude and
`param` 3 for the longitude, as on an MGPS. Their values come from the
flight simulator (section 5); a `luaExp` on them is ignored.

### 3.2 Options on the first entry

The first entry of the array (normally the first sensor's header) can
carry options for the whole config:

| Option | Meaning |
|---|---|
| `"initString": "..."` | Lua statements run once, when the config is loaded. Use it to declare variables and functions for the expressions, or to `require` a module |
| `"quiet": true` | don't log the playFile, playNumber, playBeep and vibration calls. Start-up lines, errors and warnings still print. Default: false |
| `"clock": {...}` | the times SensorE reports (section 6) |

```json
{"id": 3, "param": 0, "sensorName": "", "label": "MGPS", "quiet": true,
 "initString": "count = 0"},
```

---

## 4. Lua expressions

`luaExp` is anything that could follow `return`. It is evaluated each
time the app reads that value, and its result is the value:

```json
"luaExp": "P2(10,100) * sin(t/10)"
```

That is a sine wave with a period of 10 seconds, whose amplitude slider
P2 sets between 10 and 100.

`luaFunc` is a chunk of Lua statements, run before `luaExp`. Use it for
code that needs statements (assignments, `if`). It can end with its own
`return`; then leave `luaExp` out. If both give a value, `luaExp`'s is
used and SensorE prints a warning.

A result of `true` or `false` becomes 1 or 0. Anything else that isn't
a number becomes 0.

### 4.1 What an expression can use

Expressions run in their own environment, not in your app's. It has:

| Name | Meaning |
|---|---|
| `t` | seconds since the config was loaded. Frozen while switch SI is on |
| `dt` | seconds since this value was last read (0 the first time) |
| `P1(a,b)` ... `P8(a,b)` | a proportional control (stick, slider or knob), scaled from `a` to `b`. `P5(b)` runs from 0 to `b`; `P5()` gives the raw -1 to 1 |
| `O1(a,b)` ... `O24(a,b)` | a servo output, scaled the same way |
| `SA()` ... `SJ()` | a switch: -1, 0 or 1 |
| `sin(x)`, `cos(x)`, `tan(x)` | trigonometry with a **period of 1**, so `sin(t/10)` has a period of 10 s |
| `tri(x)`, `sq(x)` | triangle and square waves, period 1, from -1 to 1 |
| `tseq(x, {...})` | steps through the list once per period of 1: `tseq(t/20, {1,2,3,4})` gives each number for 5 s, then starts again |
| `swseq("SA", {...})` | steps to the next item of the list each time switch SA changes |
| `math`, `string`, `table` | the Lua libraries. `math.sin` and the others have the usual period of 2π |
| `print`, `tonumber`, `tostring`, `pairs`, `ipairs`, `require` | as in Lua |
| `xp`, `yp`, `zp`, `heading`, `pitch`, `course`, `trueDir` | the flight simulator's state (section 5) |

Things to know:

- There is no `pi`: write `math.pi`. There is no `system`, `io`, `os`
  or `type` either.
- A variable an expression assigns is shared by all expressions of the
  config. Set them up in `initString`. This is how one value can depend
  on another (example 8.2).
- All `swseq` calls share one position counter.
- Expressions are compiled once and then cached, so they are cheap to
  evaluate.

---

## 5. sensorEmulatorGPS.jsn: the flight simulator

With this file in the config folder, the type 9 latitude and longitude
values follow a simulated model. You give its position as x and y in
metres from an origin, and SensorE turns that into EX GPS values.
`gps.getPosition()` then works as on a TX.

### 5.1 Keys

| Key | Needed | Meaning |
|---|---|---|
| `lat0`, `lon0` | yes* | the origin, in decimal degrees |
| `lat0s`, `lon0s` | no | the origin as strings (`"41.340050"`). Used instead of `lat0`/`lon0` when both are given; *then `lat0`/`lon0` can be left out. JSON numbers are 32-bit floats on JETI, 0.2 to 0.3 m off; strings keep full precision |
| `rE` | yes | the earth's radius: use `6378137`. It must be present but no longer sets the units: x and y are always metres |
| `xString`, `yString` | no | Lua expressions for the position, in metres from the origin |
| `zString`, `hString`, `pString` | no | Lua expressions for the height `zp`, the heading and the pitch. SensorE only stores these, for your sensor expressions to use |
| `xp`, `yp`, `zp`, `heading`, `pitch` | no | start values (default 0) |
| `trueDir` | no | turns the x/y frame clockwise by this many degrees. Without it +x is east and +y is north; with it +y points to the true bearing `trueDir` and +x to `trueDir` + 90. Usually the runway's direction |
| `startTime` | no | `t` starts at this many seconds, to begin at a chosen point of the path |
| `latencyMs` | no | the sensor reports the position and course of this long ago, as a real GPS and its telemetry do (in whole steps of 200 ms) |
| `vars` | no | extra state variables (5.3) |
| `exPrecision` | no | `false`: `gps.getPosition()` returns the simulator's exact point. By default it returns what a TX gets from an EX sensor: the point on the sensor's 0.001-minute grid (about 1.9 m north-south, 1.4 m east-west at 41° N), so paths are as jagged as on a TX |

The file must decode and have an origin and `rE`; if not, SensorE says
so and runs without GPS.

### 5.2 How the path is computed

The simulator takes one **step** when the app reads the latitude or
longitude and 200 ms or more have passed since the last step. So it
only moves while an app reads the position. In each step it evaluates
`xString`, `yString`, `hString`, `pString`, `zString` and the `vars`, in
that order, and stores the results as `xp`, `yp`, `heading`, `pitch`,
`zp`. Every formula of a step sees the values of the *previous* step.

The formulas use the same environment as sensor expressions (section
4), plus `Lat0`, `Lon0` and `rE`. There are two ways to write a path:

- **As a function of time.** A closed figure, for example an ellipse
  with a period of 60 s:
  ```json
  "xString": "300 * sin(t/60)",
  "yString": "150 * cos(t/60)"
  ```
- **Step by step**, from the last position. A model that flies where
  the sticks point. Take a step as 0.2 s, so a speed of 20 m/s is 4 m
  per step. (Steps are never closer than 200 ms but are usually a
  little further apart, depending on how often the app reads the
  position, so the model flies a little slower than that.)
  ```json
  "hString": "heading + O1(-8,8)",
  "xString": "xp + 4 * math.sin(math.rad(heading))",
  "yString": "yp + 4 * math.cos(math.rad(heading))"
  ```
  Here `heading` is in degrees in the x/y frame: 0 is along +y.

`course` is the true course over ground, in degrees: the direction of
the last step plus `trueDir`, delayed like the position if `latencyMs`
is set, and held while the model doesn't move. It is what a GPS
receiver reports, so a GPS course value should use it:

```json
{"id": 3, "param": 10, "type": 1, "decimals": 0, "sensorName": "MGPS",
 "label": "Course", "unit": "", "luaExp": "course"}
```

`heading` is the model's attitude, not its track. For a true heading
use `(heading + trueDir) % 360`.

Height, speed and the rest are ordinary values: give them a `luaExp`,
for example `"luaExp": "zp"` for a height from `zString`, or a slider.

### 5.3 Extra state: `vars`

`vars` declares more variables that are carried from step to step, each
with a start value and a formula evaluated once per step:

```json
"vars": {
  "r1": {"init": 0, "step": "r1 + (O1(-25,25) - r1) * 0.15"},
  "r2": {"init": 0, "step": "r2 + (r1 - r2) * 0.15"}
}
```

`r1` follows the aileron output through a lag, and `r2` follows `r1`
through another. The variables are visible by name to every formula and
every sensor expression. `Apps/DFM-Rscu/SensorE/yaw/` uses this to
model a glider whose turn starts about 2 s after it banks.

### 5.4 Choosing the field

SensorE's form ("Sensor Emulator" in the Applications menu) has one
row, "Select Field for GPS Origin". The list comes from
`Apps/SensorFields.jsn`:

```json
{"fields": [
  {"name": "My Field", "lat": 41.3400, "long": -74.4309,
   "runway": {"trueDir": 76}}
]}
```

Choosing a field replaces the config's origin and `trueDir` with the
field's, so the same flight is flown somewhere else. Without that file
the list has one built-in field.

---

## 6. Time and date

**The transmitter's clock.** The emulator's own `system.getDateTime()`
always gives 2012-03-01 12:22, and setting the emulator's clock has no
effect. So SensorE supplies `system.getDateTime()` and
`system.getTime()`, by default from the PC's clock. (The time in the
emulator's title bar is drawn by the emulator and doesn't change.)

**GPS time and date.** A type 5 value gives the GPS time in UTC:
`decimals` 0 is the time (`valHour`, `valMin`, `valSec`), any other
value the date (`valYear`, for example 2026, `valMonth`, `valDay`). As
an MGPS sends them:

```json
{"id": 3, "param": 1, "type": 5, "decimals": 0, "sensorName": "MGPS",
 "label": "TimeStamp", "unit": ""},
{"id": 3, "param": 14, "type": 5, "decimals": 1, "sensorName": "MGPS",
 "label": "Date", "unit": ""}
```

A `luaExp` can replace the value with `{hour, minute, second}` or
`{year, month, day}`. For example `"luaExp": "{2080,1,6}"` is the date
an MGPS sends before it has a fix.

**Setting the times.** `clock` on the first entry (3.2). Every item is
optional:

```json
"clock": {"utc": "2026-12-31 23:50:00", "gpsZone": 0, "txZone": -5,
          "txError": -35}
```

| Item | Meaning | Default |
|---|---|---|
| `utc` | the UTC time when the config is loaded; it then runs on | the PC's clock |
| `gpsZone` | hours from UTC that the GPS sensor is set to (many real ones are not on UTC) | 0 |
| `txZone` | the TX's hours from UTC | the PC's zone, with its daylight saving |
| `txError` | minutes the TX clock is wrong | 0 |
| `tx` | the TX time outright, for example `"2000-01-01 00:05:00"`; `txZone` and `txError` are then not used | not set |

Times are written `"YYYY-MM-DD hh:mm:ss"` (seconds optional), from 2000
to 2037. The clocks run in real time, not with `t`: holding SI, or a
test pausing the simulation, doesn't stop them.

---

## 7. What SensorE replaces

In the emulator SensorE replaces these as its file is loaded. The
order of the apps in the model's list doesn't matter (and the emulator
chooses it, not you): the emulator loads every app's file before it
calls any app's `init()`, and calls every `init()` before any
`loop()`. So the replacements are in place before any app runs.

| Call | With SensorE |
|---|---|
| `system.getSensors()` | the list from `sensorEmulator.jsn`; the first call loads the config |
| `system.getSensorByID(id, param)` | the value's table, with `luaExp` evaluated |
| `system.getSensorValueByID(id, param)` | the same table as `getSensorByID` |
| `gps.getPosition(id, paramLat, paramLon)` | a GPS point from the simulated position (5.1, `exPrecision`) |
| `system.getDateTime()`, `system.getTime()` | SensorE's clock (section 6) |
| `system.playFile()`, `system.playNumber()`, `system.playBeep()`, `system.vibration()` | nothing is played; a line is printed, for example `SensorE - playFile: <alarm.wav> type: AUDIO_QUEUE` |

Everything else (controls, `system.getInputs`, files, the screen) is the
emulator's own.

---

## 8. Examples

Each example is a complete config. Put the files in a folder and point
`configDir` at it. 8.1 and 8.3 are also in `SensorE/examples/`
(`waveforms`, `gps-figure`), with `slider` and `battery`, ready to use.

### 8.1 Waveforms and sequences

`sensorEmulator.jsn`:

```json
[
  {"id": 1, "param": 0, "sensorName": "", "label": "Demo"},
  {"id": 1, "param": 1, "type": 1, "decimals": 0, "sensorName": "Demo",
   "label": "EGT", "unit": "°C",
   "luaExp": "400 + P5(0,400) * sin(t/30)"},
  {"id": 1, "param": 2, "type": 1, "decimals": 1, "sensorName": "Demo",
   "label": "Airspeed", "unit": "m/s",
   "luaExp": "P6(0,50) + 2 * math.random()"},
  {"id": 1, "param": 3, "type": 1, "decimals": 0, "sensorName": "Demo",
   "label": "Gear", "unit": "",
   "luaExp": "SA() > 0"},
  {"id": 1, "param": 4, "type": 1, "decimals": 0, "sensorName": "Demo",
   "label": "Stage", "unit": "",
   "luaExp": "tseq(t/40, {0,1,2,3})"}
]
```

EGT is a 30 s sine wave around 400 whose size P5 sets. Airspeed follows
P6 with some noise. Gear is 1 while switch SA is up, else 0. Stage
counts 0 to 3, 10 s each.

### 8.2 A battery that discharges

Values that depend on each other, through variables declared in
`initString`. `sensorEmulator.jsn`:

```json
[
  {"id": 16819272, "param": 0, "sensorName": "", "label": "Batt",
   "initString": "CapTotal = 5000; CapLeft = 5000; Current = 0"},
  {"id": 16819272, "param": 1, "type": 1, "decimals": 0,
   "sensorName": "Batt", "label": "Current", "unit": "mA",
   "luaFunc": "if CapLeft > 0 then Current = P1(0,40000) + 200 * math.random() else Current = 0 end",
   "luaExp": "Current"},
  {"id": 16819272, "param": 2, "type": 1, "decimals": 0,
   "sensorName": "Batt", "label": "Cap. left", "unit": "mAh",
   "luaFunc": "CapLeft = math.max(0, CapLeft - dt * Current / 3600)",
   "luaExp": "CapLeft"},
  {"id": 16819272, "param": 3, "type": 1, "decimals": 0,
   "sensorName": "Batt", "label": "SOC", "unit": "%",
   "luaExp": "100 * CapLeft / CapTotal"}
]
```

P1 sets the current, from 0 to 40 A. "Cap. left" subtracts the charge
used since it was last read (`dt` is in seconds, so mA × s / 3600 is
mAh). When the pack is empty the current drops to 0. Each value is
updated when the app reads it, so "Cap. left" only falls while
something reads it.

### 8.3 A GPS flying a figure

`sensorEmulator.jsn`, an MGPS with the labels and param numbers a real
one uses:

```json
[
  {"id": 3, "param": 0, "sensorName": "", "label": "MGPS", "quiet": true},
  {"id": 3, "param": 1, "type": 5, "decimals": 0, "sensorName": "MGPS",
   "label": "TimeStamp", "unit": ""},
  {"id": 3, "param": 2, "type": 9, "decimals": 0, "sensorName": "MGPS",
   "label": "Latitude", "unit": ""},
  {"id": 3, "param": 3, "type": 9, "decimals": 0, "sensorName": "MGPS",
   "label": "Longitude", "unit": ""},
  {"id": 3, "param": 5, "type": 1, "decimals": 0, "sensorName": "MGPS",
   "label": "SatCount", "unit": "", "luaExp": "9"},
  {"id": 3, "param": 6, "type": 1, "decimals": 0, "sensorName": "MGPS",
   "label": "Altitude", "unit": "m", "luaExp": "115 + zp"},
  {"id": 3, "param": 8, "type": 1, "decimals": 1, "sensorName": "MGPS",
   "label": "Speed", "unit": "m/s",
   "luaExp": "math.sqrt((31.4 * cos(t/60))^2 + (20.9 * cos(t/30))^2)"},
  {"id": 3, "param": 9, "type": 1, "decimals": 0, "sensorName": "MGPS",
   "label": "AltRelat.", "unit": "m", "luaExp": "zp"},
  {"id": 3, "param": 10, "type": 1, "decimals": 0, "sensorName": "MGPS",
   "label": "Course", "unit": "", "luaExp": "course"},
  {"id": 3, "param": 14, "type": 5, "decimals": 1, "sensorName": "MGPS",
   "label": "Date", "unit": ""}
]
```

`sensorEmulatorGPS.jsn`, a figure of eight along the runway, 600 m long
and 200 m wide, once a minute, climbing and descending between 50 and
150 m:

```json
{
  "lat0s": "41.340050",
  "lon0s": "-74.430933",
  "rE": 6378137,
  "trueDir": 76,
  "yString": "300 * sin(t/60)",
  "xString": "100 * sin(t/30)",
  "zString": "100 + 50 * sin(t/60)"
}
```

"Speed" is the derivative of the path, written out (31.4 = 300 × 2π/60,
20.9 = 100 × 2π/30). "Altitude" adds a field elevation of 115 m to the
height, and "Course" is 76 (`trueDir`) until the model first moves.

### 8.4 A model you fly with the sticks

`sensorEmulatorGPS.jsn` only; use it with the sensor list of 8.3
(give "Speed" the `luaExp` `"P4(0,30)"`):

```json
{
  "lat0s": "41.340050",
  "lon0s": "-74.430933",
  "rE": 6378137,
  "trueDir": 76,
  "zp": 100,
  "heading": 20,
  "hString": "heading + O1(-8,8)",
  "pString": "-O2(-20,20)",
  "xString": "xp + 0.2 * P4(0,30) * math.sin(math.rad(heading))",
  "yString": "yp + 0.2 * P4(0,30) * math.cos(math.rad(heading))",
  "zString": "zp + 3 * math.tan(math.rad(pitch))",
  "latencyMs": 600
}
```

Output 1 (aileron) turns the model up to 8° per step, output 2
(elevator) sets the pitch, and P4 (throttle) the speed, 0 to 30 m/s.
The GPS reports 0.6 s late. This is the pattern of
`Apps/DFM-Rscu/SensorE/`.

### 8.5 A transmitter with the wrong time

For testing code that compares the TX clock with GPS time. First entry
of `sensorEmulator.jsn`:

```json
{"id": 3, "param": 0, "sensorName": "", "label": "MGPS",
 "clock": {"utc": "2026-12-31 23:50:00", "txZone": -5, "txError": -35}},
```

The GPS time starts at 23:50 UTC on New Year's Eve; the TX is in a zone
5 hours behind and its clock is 35 minutes slow, so `getDateTime()`
gives 18:15.

### 8.6 Real configs in this repo

| Folder | Shows |
|---|---|
| `SensorE/SensorE/` | the sample: waveforms, sequences, a GPS figure |
| `DFM-Maps/SensorE/` | an MGPS with every value DFM-Maps uses, a vario and a speed sensor |
| `DFM-Rscu/SensorE/` and its variants | a model flown with the sticks; wind, lag and `vars` in `yaw/` |
| `DFM-Batt/SensorE/` | battery sensors |

---

## 9. Use with the test tools

SensorE is also the sensor source for this repo's automated tests. The
guide to those is [`TestMX/README.md`](../TestMX/README.md); this
section only says how SensorE fits in.

- **UIDriver** is an app that drives another app from a JSON script
  (reference: [`UIDriver.md`](../UIDriver/UIDriver.md)). It chooses
  SensorE's config: `"sensorConfig"` in the target app's
  `UIDriver/config.jsn` if set (same forms as `configDir`), else
  `Apps/<App>/SensorE` if that has a config, else SensorE's sample. So
  DFM-Maps can be tested with Rscu's flight: `"sensorConfig":
  "DFM-Rscu"`. The console then shows `SensorE: configDir from
  UIDriver: ...`.
- **TestMitter** is a fake transmitter that runs apps and scripts
  unattended, faster than real time. SensorE runs in it as in the
  emulator, except that it leaves the clock alone: TestMitter has its
  own, which tests set.
- **[SensorL](../SensorL/SensorL.md)** is the other sensor source, a companion app
  to SensorE. Instead of simulating sensors it replays a JETI
  transmitter log file: it replaces the same telemetry calls, and they
  return the sensors and values of a recorded flight, at the speed the
  flight was flown. Use it to run an app against a real flight, with
  its real sensor names, dropouts and GPS noise; use SensorE when you
  want to choose the values yourself. The log to replay is named in
  `Apps/SensorL/SensorL.jsn`. Run one or the other, not both.

**`system.SensorE`** lets a test control the simulation. UIDriver's
script steps (`sensorPause`, `sensorStep`, `sensorTime`, `sensorField`
and the position steps) call it; your own test code can too. Nothing
changes unless these are called. Each returns true, or false and a
message.

| Call | Does |
|---|---|
| `getState()` | a table: `t`, `paused`, `stepsPending`, `x`, `y` (last position, before the `trueDir` rotation), `lat`, `lon`, `latStr`, `lonStr` (the exact simulated position), `held`, `xp`, `yp`, `zp`, `heading`, `pitch`, `course` (of the last step, not delayed), `vars`, `configDir`, `field`, `gps` (true if a GPS config is loaded) |
| `pause(on)` | freeze (true) or resume `t` and the flight simulator |
| `step(n)` | while paused: run `n` more simulator steps, each 200 ms of simulated time. A step happens when the app next reads the position |
| `setTime(sec)` | set `t`; the path is evaluated once more |
| `setPosition(x, y)` | hold the GPS at x, y (metres, in the `xString`/`yString` frame). `setPosition(nil)` releases it |
| `setPosition({lat=, lon=, north=, east=})` | hold it at a latitude/longitude, optionally offset north/east in metres. Pass `lat`/`lon` as strings for full precision |
| `setVars({name = value, ...})` | set any of `xp`, `yp`, `zp`, `heading`, `pitch` or a `vars` variable; the position is updated without a step |
| `setField(nameOrIndex)` | choose the origin field, as on the form (5.4) |

---

## 10. Console messages and problems

| Message | Meaning |
|---|---|
| `SensorE: version 1.0.1208a` | the version, as major.minor.MMDDx: the date and a letter for each change that day. It is also the title of SensorE's form |
| `SensorE: Sensor config: <file>` | the sensor file in use. Check this first when the sensors are not the ones you expect |
| `SensorE: GPS config: <file>` | the GPS file in use |
| `SensorE: Info - No GPS file <file>` | no flight simulator; fine if you have no GPS |
| `SensorE: Cannot read <file>` | no `sensorEmulator.jsn` in the folder: wrong `configDir`? |
| `SensorE: Cannot read Apps/SensorE.jsn` / `No configDir ...` | the sample config is used |
| `SensorE: <file> not decoded or missing lat0/lon0/rE - GPS disabled` | fix the GPS file |
| `SensorE: load error in luaExp: 3-6 - ...` | a syntax error in the expression of ID 3, param 6. Printed once; the value reads 0 |
| `SensorE: runtime error in luaExp: 3-6 - ...` | the expression failed, often a name that doesn't exist (`pi`, a variable not set in `initString`). Printed at every read; the value reads 0 |
| `SensorE: Warning -- Got return values from both luaFunc and luaExp` | `luaExp`'s is used; drop one |
| `SensorE: bad clock ...` | a `clock` time isn't `"YYYY-MM-DD hh:mm:ss"` or is outside 2000-2037 |
| `SensorE: Info - Cannot open Apps/SensorFields.jsn` | no field list; the built-in field is offered (5.4) |

Other things that go wrong:

- **The app sees no sensors.** Is SensorE in the model's Lua
  applications, and does the console show the `Sensor config` line for
  the folder you expect?
- **A new value, or an edited config, has no effect.** Apps usually
  list sensors once, in `init`. Reload the Lua apps (section 2, "After
  editing a config").
- **The app stops with an error in `SensorE.lua`, at `gsub`.** A value
  entry has no `unit`. Give it `"unit": ""`.
- **The JSON doesn't decode.** The sensor list is then empty and nothing
  else is said. Check the file with a JSON tool; a trailing comma is
  the usual cause.
- **The GPS doesn't move.** It steps only while an app reads the
  latitude or longitude (5.2), and not while switch SI is on.
- **A unit shows two characters for °.** Save the file as UTF-8;
  SensorE converts `°` for the TX's character set.

---

## 11. History and licence

SensorE was written by Dave McQueeney (DFM) in 2019, to get rid of
debug code paths in apps: the app under test should make the same calls
in the emulator as in flight. The Lua-expression idea is from JETI's
V-Sensor app. Thanks to Martin F. at JETI for suggesting it be a
stand-alone app rather than a `require` module, and to Frank Schreiber
for a `getPosition` bug report. The flight simulator's state variables,
latency, the clock, the test API and this document were added in 2026
with Claude Code.

SensorE.lua and SensorL.lua are released under the MIT licence; the
text is at the top of `SensorE.lua`.
