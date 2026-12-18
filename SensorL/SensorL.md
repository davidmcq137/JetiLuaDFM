# SensorL: replay a flight log as telemetry in the JETI emulator

SensorL is a Lua app for the JETI Studio DC/DS emulator. It reads a
JETI transmitter log file and replaces the telemetry calls
(`system.getSensors`, `system.getSensorByID` and others) with its own,
which return the sensors and values of that flight, at the speed it was
flown. The app you are testing is not changed in any way: it calls the
normal JETI API and "flies" the recorded flight, with the model's real
sensor names, IDs, update rates and GPS noise.

Its companion app [SensorE](../SensorE/SensorE.md) does the same job
with simulated sensors, whose values you choose yourself. Use SensorL
to see how an app behaves on a real flight, SensorE to set up a
particular situation. Run one or the other, not both.

SensorL also logs the audio, vibration and message-box calls to the
console (the emulator plays no sound).

On a real transmitter SensorL does nothing, and says so.

Contents:
[1 Quick start](#1-quick-start) ·
[2 SensorL.jsn](#2-sensorljsn) ·
[3 How the replay behaves](#3-how-the-replay-behaves) ·
[4 What SensorL replaces](#4-what-sensorl-replaces) ·
[5 The telemetry window](#5-the-telemetry-window) ·
[6 Use with the test tools](#6-use-with-the-test-tools) ·
[7 Console messages and problems](#7-console-messages-and-problems) ·
[8 Ideas](#8-ideas) ·
[9 History and licence](#9-history-and-licence)

Paths that start with `Apps/` or `Log/` are from the emulator's folder,
the parent of `Apps/`.

---

## 1. Quick start

To try SensorL on a real flight first, copy
`SensorL/examples/jungmeister.jsn` (every sensor) or
`SensorL/examples/jungmeister-battery.jsn` (the MUI-75 only) over
`Apps/SensorL/SensorL.jsn`. The log they name,
`SensorL/examples/jungmeister-2021-08-28.log`, is Harry Curzon's
Jungmeister, used with his permission.

1. Put SensorL where the emulator loads apps from. Copy
   `SensorL/SensorL.lua` to `Apps/SensorL.lua`, or link it:
   ```sh
   cd Apps && ln -s SensorL/SensorL.lua SensorL.lua
   ```
2. Copy a log file from your transmitter's `Log/` folder into the
   emulator's `Log/` folder, keeping its date folder, for example
   `Log/20190926/16-56-45.log`.
3. Name it in `Apps/SensorL/SensorL.jsn`:
   ```json
   {"logFile": "Log/20190926/16-56-45.log"}
   ```
4. In the emulator, add SensorL and your app to the model's Lua
   applications. The order doesn't matter (section 4). Your app's
   sensor menus now list the sensors of the logged model, and their
   values follow the flight.

The console shows SensorL's version and what it read:

```
SensorL: version 1.0.1208a
SensorL: Header line: # Tomahawk VJ
SensorL: Using Log file: Log/20190926/16-56-45.log
```

SensorL has a telemetry window, "Sensor LogFile Emulator", that shows
values as they play and the log time (section 5).

If you have no log to hand, this repo has one from a jet flight,
gzipped, as `TestMX/test/16-56-45.log.gz`. Unpack it to
`Log/20190926/16-56-45.log`.

---

## 2. SensorL.jsn

All settings are in `Apps/SensorL/SensorL.jsn`. Only `logFile` is
needed.

| Key | Meaning |
|---|---|
| `logFile` | the log to replay, as a path from the emulator's folder |
| `fastForward` | seconds of log to skip at the start, to get past engine start and taxiing. 0 or absent: start at the beginning |
| `selectedSensors` | which values to replay. Absent: all of them. See below |
| `showSensors` | values to keep in SensorL's telemetry window (section 5) |

A complete file:

```json
{
  "logFile": "Log/20190926/16-56-45.log",
  "fastForward": 300,
  "showSensors": ["MGPS_Speed", "CTU_EGT"],
  "selectedSensors": {
    "MGPS_Latitude":      true,
    "MGPS_Longitude":     true,
    "MGPS_AltRelat.":     true,
    "MGPS_Speed":         true,
    "CTU_EGT":            true,
    "CTU_Fuel_remaining": true
  }
}
```

**Naming a value.** `selectedSensors` and `showSensors` name a value as
the sensor's name, an underscore, and the value's label, with every
space replaced by an underscore: the CTU's "Fuel remaining" is
`CTU_Fuel_remaining`.

**`selectedSensors`** is an object whose keys are the values to replay,
each set to `true`. Only those appear in `getSensors()`; the others
don't exist for the app. Use it to cut a model with many sensors down
to the few a test needs. With the file above, the 92 list entries of
the example log become 8.

**When it is read.** The file and the log's header are read once, when
the apps start. After changing `SensorL.jsn`, reload the Lua apps: F2
on the emulator's User Applications screen, or Reload on its Lua
console. There is no need to close the emulator.

---

## 3. How the replay behaves

**Time.** Log time starts at 0 at the log's first data line, or at
`fastForward`, and runs in real time from when the apps start. SensorL
keeps reading the log even when no app reads a sensor.

**The sensor list.** `getSensors()` returns the sensors in the log's
header, in the transmitter's format: a header entry (`param` 0) for
each sensor, then its values. IDs and params are the logged model's, so
an app's saved sensor choices for that model still match. Differences
from a transmitter:

- The list is sorted by sensor name, then by label.
- A space in a sensor's name becomes an underscore. Labels keep their
  spaces.
- If two sensors have the same name (two MSPEEDs, say), the second is
  renamed `MSPEED(1)`, the third `MSPEED(2)`. The console says which
  ID got which name. Use these names in `selectedSensors`.
- **Types come from the data, not the header.** The log's header
  doesn't give the sensor types, but every data line does. So when it
  starts, SensorL reads ahead through the first data lines (up to 60 s
  of log time) and takes the types from there: 9 for a GPS coordinate,
  5 for a time or date, and so on. In practice every value has its
  real type in the list. The exceptions are a value first logged later
  than that, which has type 1 in the list until the replay reaches it,
  and a value that is in the header but never logged, which keeps
  type 1.

**Values.** `getSensorByID` returns the value most recently logged at
the current log time, with `value`, `decimals`, `type`, `min` and `max`
(since the start of the log) as on a transmitter. GPS coordinates have
`valGPS`; times and dates have `valHour`/`valMin`/`valSec` or
`valYear`/`valMonth`/`valDay`.

**`valid`.** A value is valid from its first appearance in the log
until the log ends. Before that it is returned with `valid` false and
a value of 0. JETI logs a value only when it changes, so a gap in the
log is not a dropout, and **signal dropouts are not replayed**: values
stay valid through them.

**Messages.** Messages the transmitter showed during the flight (for
example "Signal Loss") are in the log. SensorL prints each to the
console and shows it in a message box as it is reached.

**While fast-forwarding, and after the end.** While SensorL skips ahead
(`fastForward`, or a test's `setTime`) `getSensorByID` returns nil and
the log's messages are not shown. The console then says how far it
went. At the end of the log the console says `end of the log`, and from
then on `getSensorByID` returns nil: to the app, the sensors have gone.
To play again, reload the Lua apps.

**Position.** `gps.getPosition(id, paramLat, paramLon)` returns a GPS
point made from the logged coordinates, exact to the 0.001 minute the
sensor sent.

---

## 4. What SensorL replaces

In the emulator SensorL replaces these as its file is loaded. The order
of the apps in the model's list doesn't matter (and the emulator
chooses it, not you): the emulator loads every app's file before it
calls any app's `init()`.

| Call | With SensorL |
|---|---|
| `system.getSensors()` | the sensors in the log's header |
| `system.getSensorByID(id, param)` | the value at the current log time |
| `system.getSensorValueByID(id, param)` | the same table as `getSensorByID` |
| `gps.getPosition(id, paramLat, paramLon)` | a GPS point from the logged coordinates |
| `system.getTxTelemetry()` | receiver values from the log, see below |
| `system.playFile()`, `system.playNumber()`, `system.vibration()` | nothing is played; a line is printed, for example `SensorL - playFile: <alarm.wav> type: AUDIO_QUEUE` |
| `system.messageBox()` | the message is printed to the console as well as shown |

`system.playBeep()` and the clock (`getDateTime`, `getTime`) are the
emulator's own. SensorE replaces those; SensorL does not.

**`getTxTelemetry()`** is filled from the receivers' own entries in the
log, which JETI names `Rx` (or `Rx1`), `Rx2` and `RxB`:

| Field | From the log |
|---|---|
| `rx1Percent`, `rx2Percent` | the receiver's `Q` |
| `rx1Voltage`, `rx2Voltage`, `rxBVoltage` | `U Rx`, `U Rx2`, `U RxB` |
| `RSSI[1]`, `RSSI[2]` | Rx1's `A1`, `A2`, times 10 |
| `RSSI[3]`, `RSSI[4]` | Rx2's `A1`, `A2`, times 10 |
| `RSSI[5]`, `RSSI[6]` | RxB's `A1`, `A2`, times 10 |

`RSSI` always has six numbers, 0 where the log has no such receiver. A
percent or voltage field is absent when the log has no such receiver.

---

## 5. The telemetry window

"Sensor LogFile Emulator" shows up to 8 values, each with its unit,
current value, maximum and minimum, and at the bottom the log time,
with "(fast-forward)" or "(end)" when that applies. The 8 are chosen in
this order:

1. the values your apps have read, in the order they first read them,
   marked with `*`;
2. the values listed in `showSensors`;
3. values that changed recently in the log. Receivers, times and dates
   are left out of these, as they change all the time.

A label that several sensors share (A1, EGT) is shown with its sensor's
name in front.

SensorL also adds "Log File Player" to the Applications menu. That form
shows only SensorL's version in its title: it is a placeholder for the
ideas in section 8.

---

## 6. Use with the test tools

SensorL is one of the two sensor sources for this repo's automated
tests. The guide to those is [`TestMX/README.md`](../TestMX/README.md);
this section only says how SensorL fits in.

- **UIDriver** drives an app from a JSON script (reference:
  [`UIDriver.md`](../UIDriver/UIDriver.md)). It can choose the log: `"sensorLog"` in
  the target app's `UIDriver/config.jsn` is used instead of
  `SensorL.jsn`'s `logFile`. The other settings still come from
  `SensorL.jsn`. The console then shows `SensorL: log file from
  UIDriver: ...`. `DFM-TimG/UIDriver/` is an example.
- **TestMitter** runs apps and scripts unattended. SensorL runs in it
  as in the emulator; `testmx-uid.lua --sensor SensorL` loads it in
  place of SensorE.

**`system.SensorL`** lets a test control the replay, with the same
names as `system.SensorE`. UIDriver's `sensorPause`, `sensorTime` and
`waitSensorTime` steps call it; your own test code can too. Times are
seconds of log time. Each call returns true, or false and a message.

| Call | Does |
|---|---|
| `getState()` | a table: `t` (log time reached), `paused`, `seeking` (true while going to a time), `target` (where to), `done` (the log has ended), `tEnd` (the log's length, once the end has been reached), `logFile` |
| `pause(on)` | freeze (true) or resume log time. Values stay as they are, and valid, while paused |
| `setTime(sec)` | go to that log time, forward or back. Sensors read as absent until it gets there (`getState().seeking`). A pause stays in force |

Going to a time is quick: in the example log, from the start to 10
minutes takes about a third of a second under TestMitter. SensorL keeps
a snapshot of all values every 10 s of log time, so going back, or
forward again, reads at most 10 s of log.

---

## 7. Console messages and problems

| Message | Meaning |
|---|---|
| `SensorL: version 1.0.1208a` | the version, as major.minor.MMDDx: the date and a letter for each change that day. It is also the title of the "Log File Player" form |
| `SensorL: Header line: # <model>` | the model name in the log's first line |
| `SensorL: Using Log file: <file>` | the log in use |
| `SensorL: Cannot read Apps/SensorL/SensorL.jsn` | the settings file is missing |
| `SensorL: Cannot read logfile: <file>` | wrong `logFile`? The path is from the emulator's folder, not from `Apps/` |
| `SensorL: Duplicate sensor name <name>` / `Using <name>(1) for <id>` | two sensors share a name; the second was renamed (section 3) |
| `SensorL: went from 0:00.0 to 4:59.9 log time (...)` | a fast-forward or `setTime` finished |
| `SensorL: end of the log at 16:09 log time` | the log has ended; sensors now read as absent |
| `SensorL - message in log: <text>` | a message the transmitter showed in the flight |
| `SensorL: showSensors: no sensor <name> in the log` | a name in `showSensors` doesn't match; check the spelling and the underscores |
| `SensorL: runs only in the emulator; doing nothing on <device>` | it was started on a transmitter |

Other things that go wrong:

- **The app's sensor menu is empty.** Is the `Using Log file` line on
  the console? If `selectedSensors` is set, do its names match? A name
  that matches nothing is ignored without a message.
- **The app finds no GPS.** If it chooses sensors by `type` 9 from the
  list: was the GPS switched on more than 60 s into the log? Then its
  type isn't known at the start (section 3).
- **The settings file has no effect.** JSON allows no comma after the
  last item. Then reload the Lua apps.
- **Everything stops after a while.** The log has ended. Reload the Lua
  apps to play it again.
- **The values don't change for the first minutes.** Most logs start
  long before take-off. Set `fastForward`.

---

## 8. Ideas

Not built. Kept here from the original notes, with what has changed
since.

1. **Playback speed and transport keys.** Fast-forward, rewind and
   pause from the emulator's keys or a slider, and playback faster than
   real time. The machinery now exists (`fastForward`, and `pause` and
   `setTime` in `system.SensorL`); what is missing is a way to use it
   by hand. The empty "Log File Player" form is the place for it.
2. **Replaying switches and controls.** If the app under test logged
   the controls it cares about, SensorL could move them during the
   replay.
3. **Signal loss.** Dropouts are not replayed, because how a real
   dropout appears in a log is not known yet (section 3). It needs an
   experiment on a transmitter.
4. **A menu instead of a JSON file.** Choose the log and the sensors on
   a form, which writes `SensorL.jsn` and asks for a reload.
5. **A table of known sensors.** The types now come from the log
   (section 3), but a type doesn't say what a value means: which
   height is above sea level, whether "Course" is the course over
   ground. A table of well-known sensors by JETI manufacturer and
   device code could say, for apps as well as for SensorL.

---

## 9. History and licence

SensorL was written by Dave McQueeney (DFM) in 2019, as the companion
to SensorE. Reading in chunks, snapshots, `fastForward` without
waiting, sensor types in the list, the telemetry window's choice of
values, the test API and this document were added in 2026 with Claude
Code.

SensorE.lua and SensorL.lua are released under the MIT licence; the
text is at the top of `SensorL.lua`.
