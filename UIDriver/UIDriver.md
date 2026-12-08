# UIDriver: drive a JETI Lua app from a script

UIDriver is a Lua app for the JETI Studio DC/DS emulator. It operates
another app (the *target*) from a JSON script, as if a person were
pressing the keys: it opens subforms, sets widgets, presses keys and
telemetry buttons, moves sticks and switches, and fakes sensor values
and faults. It checks what the target then does: the values in its
form, the text and images it draws, what it announces, the controls it
outputs, and any internal state the app chooses to show.

It can also record your own key presses and edits as a script.

The same script runs by hand in the emulator and unattended under
TestMitter, this repo's fake transmitter. The guide to the whole test
system (TestMitter, fixtures, CI, how to write a test) is
[`TestMX/README.md`](../TestMX/README.md). This document is the
reference for UIDriver itself.

On a real transmitter UIDriver does nothing, and says so. It could
otherwise feed an app fake controls and move real servos.

Contents:
[1 Quick start](#1-quick-start) ·
[2 The menu and the files](#2-the-menu-and-the-files) ·
[3 config.jsn](#3-configjsn) ·
[4 Script basics](#4-script-basics) ·
[5 Steps](#5-steps) ·
[6 App hooks](#6-app-hooks) ·
[7 Recording](#7-recording) ·
[8 Results](#8-results) ·
[9 Limits](#9-limits) ·
[10 Problems](#10-problems) ·
[11 Examples in this repo](#11-examples-in-this-repo) ·
[12 How it works and history](#12-how-it-works-and-history)

Paths that start with `Apps/` are from the emulator's folder, the parent
of `Apps/`. The examples drive `SpikeTgt`, a small app in this repo
that exists to test UIDriver: a form with one widget of each kind, a
telemetry window, and one of each announcement.

---

## 1. Quick start

1. Put UIDriver and the target where the emulator loads apps from. Copy
   or link them:
   ```sh
   cd Apps
   ln -s UIDriver/UIDriver.lua UIDriver.lua
   ln -s SpikeTgt/SpikeTgt.lua SpikeTgt.lua
   ```
2. Scripts live in the target's own folder, `Apps/<App>/UIDriver/`.
   Save this as `Apps/SpikeTgt/UIDriver/first.jsn`:
   ```json
   {"steps": [
     {"waitForm": true},
     {"set": "Spike Int", "value": 42},
     {"expect": "Spike Int", "value": 42},
     {"expectText": "int=42"},
     {"close": true}
   ]}
   ```
3. In the emulator, add UIDriver, SensorE and SpikeTgt to the model's
   Lua applications. The order doesn't matter.
4. Open **Applications > UIDriver**. Choose App `SpikeTgt`, Script
   `first.jsn` and Mode `play`, then leave the menu.
5. Open **Applications > SpikeTgt**. The script was waiting for that
   (`waitForm`): it sets the intbox, checks it, checks the text the app
   draws, and closes the form. The step counter shows in the form's
   title.

The result is in `Apps/SpikeTgt/UIDriver/result.log` and on the
console, each line starting `[UID]`:

```
[UID]   1 ok   waitForm   form open, subform 1
[UID]   2 PASS set        Spike Int: 10 -> 42 (getValue 42)
[UID]   3 PASS expect     Spike Int = 42, expected 42
[UID]   4 PASS expectText 'int=42 sel=1 chk=false int2=0' at 4,3
[UID]   5 ok   close      close requested
[UID]   6 ok   waitClosed form closed
[UID] ==== DONE: 6 steps run, 3 PASS, 0 FAIL, 3 ok; app checks: 1 passed, 0 failed ====
```

Set Mode back to `off` when you are done, or the script runs again the
next time the apps load.

**Unattended.** The same script under TestMitter, from the emulator's
folder:

```sh
~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/testmx-uid.lua \
    --app SpikeTgt --script first.jsn
```

TestMitter opens the target's form itself, one second in. See the
testing guide for its setup and options.

---

## 2. The menu and the files

### 2.1 The menu

**Applications > UIDriver** has:

| Row | Meaning |
|---|---|
| App | the app to drive: any app that registered a form or a telemetry window |
| Script | a script from that app's `UIDriver/` folder |
| Mode | `off`, `play` or `record` |
| SensorE | which SensorE config the app uses: "default", or another app's SensorE folder or variant. It is written to the app's `config.jsn` as `sensorConfig` |

The choice is applied when you leave the menu. A changed choice, or one
whose run has finished, starts a fresh run; otherwise the run carries
on. The choice is saved in `Apps/UIDriver/selection.jsn` and applied
again when the apps next load. The menu's title shows UIDriver's
version (as major.minor.MMDDx: the date and a letter for each change
that day), and so does the first line of each run in the log.

An app is named by its file: `Apps/DFM-Maps.lua` is "DFM-Maps", and its
scripts are in `Apps/DFM-Maps/UIDriver/`.

### 2.2 Files in `Apps/<App>/UIDriver/`

| File | What it is |
|---|---|
| `*.jsn` | scripts: any `.jsn` except `config.jsn` |
| `config.jsn` | optional settings for this app (section 3) |
| `result.log` | the results of the current or last run, also sent to the console as `[UID]` lines |
| `result.prev.log` | the run before, kept when a new run starts (unless that one did next to nothing) |
| `rec-<date>-<time>.jsn` | a recording (section 7). It is a playable script; rename it to keep it |

While no app is chosen, log lines go to `Apps/UIDriver/result.log`.

---

## 3. config.jsn

Settings for one app, in `Apps/<App>/UIDriver/config.jsn`. Every item
is optional. A script can carry its own `"config": {...}` beside
`"steps"`, which wins over the file.

| Setting | Default | Meaning |
|---|---|---|
| `stepGap` | 500 ms | pause after each step |
| `stepTimeout` | 10 s | how long a step may wait before it fails |
| `stopOnFail` | true | stop the run at the first FAIL |
| `overlay` | true | the step counter. `true`: added to the form's title ("GPS Maps [UID 12/55]"). `"box"`: a white box at the top right. `false`: none. Unless false, a full-screen telemetry window also shows it in a box |
| `sensorConfig` | none | the SensorE config to use, in the forms SensorE's `configDir` takes: `"DFM-Rscu"`, `"DFM-Rscu/maps"`, or a path from the emulator's folder. Without it: the app's own `Apps/<App>/SensorE` if that has a config, else SensorE's sample |
| `sensorLog` | none | the log SensorL replays, in place of the one in `SensorL.jsn` |
| `logAnnouncements` | true | log the target's announcements |
| `logControls` | true | log changes to the target's `setControl` outputs |
| `logEvents` | false | log every `uid.event` (section 6) |
| `suppressMessageBox` | false | true: log the target's message boxes but don't show them |
| `maxMessage` | 26 | a target message box longer than this many characters gets a WARN, once per text. The box is one centred line, clipped at both ends; about 26 characters fit a DS-24, 42 a DS-24 II. 0: no check |
| `messageTooLong` | "warn" | `"fail"`: an over-long message box is a FAIL charged to the running step |
| `confirmWidth` | 30 | characters per line of a `confirm` question |
| `confirmLook` | 5 s | how long a `confirm` shows before its yes/no pop-up, when no form is open |
| `recordRotary` | false | record mode: record KEY_UP and KEY_DOWN too |
| `recordAnnouncements` | false | record mode: add a wait step for each announcement |

SensorE and SensorL read `sensorConfig` and `sensorLog` when the apps
load, so reload the Lua apps after changing them.

---

## 4. Script basics

A script is a JSON object with a `steps` array. Each step is one
object. Its first key is the step's name; the other keys are options.

```json
{"steps": [
  {"log": "a comment for the log"},
  {"set": "Spike Int", "value": 42, "timeout": "5s"}
]}
```

**Where steps run.** UIDriver runs form steps inside the target's own
form callbacks, so the target's form must be open for them. Steps that
don't touch the form (inputs, sensors, state, waits) run whether it is
open or not.

**Opening the form.** Nothing in Lua can open an app's menu on the
emulator, so a person opens it once and the script begins with
`waitForm`. Under TestMitter the runner opens it.

**Stay in the menu.** While a script is working in the target's form,
don't leave it. If the form closes and the script didn't ask for that,
the run STOPS: the steps after it would act on the wrong screen. The
exceptions are a `waitClosed`, `waitForm` or `note` step, which expect
you to act.

**Finding a widget.** A widget is named by the label in its row
(`form.addLabel`), and a link by its own text. `"nth": 2` takes the
second widget with that label, and `"#12"` is the widget with component
index 12. If a label isn't found, the log lists the labels that are on
the form. When a subform opens, the log lists its widgets:

```
[UID] subform 1: int#2:'Spike Int', sel#5:'Spike Sel', chk#8:'Spike Chk', input#11:'Spike Switch', link#12:'Sub 2 >>'
```

**Options any step can take:**

| Option | Meaning |
|---|---|
| `"timeout"` | how long this step may wait, in place of `stepTimeout` |
| `"gap"` | the pause after this step, in place of `stepGap` (for example `"gap": 100` for quick key presses) |
| `"onlyIf"` | run the step only if an app state matches: `"onlyIf": {"state": "maps.imageWidth", "value": 458}` (or `"oneOf": [...]`). Otherwise it is logged as SKIP with the reason. For checks that apply only to some transmitters or data |

**Durations** (`timeout`, `gap`, `wait`, `for`, and the config times):
a number is milliseconds; a string carries its unit: `"500ms"`,
`"90s"`, `"7m"`, `"1m30s"`, `"1h"`, or minutes and seconds as `"2:55"`
or `"4:34.6"`.

**Numbers.** Every step that checks a number takes `"value"` (with
`"tol"` for a tolerance), `"min"` (at least) and `"max"` (at most).
Give both `min` and `max` for a range.

**Remembered values.** `remember` and some other steps save a value
under a name (`"as": "alt"`). Later steps use it as `"$alt"` wherever a
value or text is expected.

**Text matches** ignore case and match part of the text. `"exact":
true` requires the whole text.

**Action steps and waits.** The steps that wait for something the app
does in response (`waitEvent`, `waitMessage`, `waitAudio` and the
others in 5.6) count what has happened *since the last action step
started*. The action steps are `set`, `link`, `key`, `button`,
`telemKey`, `telemButton`, `close`, `setInput` and `setSensor`. So
several waits can follow one action, in any order, and each thing the
app does satisfies one wait. `"anyTime": true` accepts something that
happened earlier.

---

## 5. Steps

### 5.1 Waiting for the UI

| Step | Does |
|---|---|
| `{"waitForm": true}` | wait until someone opens the target's form. No timeout unless `"timeout"` is given |
| `{"waitSub": 7}` | wait until subform 7 is showing |
| `{"waitClosed": true}` | wait until the form has closed (the way to have the tester close it) |
| `{"waitTelem": 1}` | wait until the target's telemetry window 1 is showing. No timeout unless given |
| `{"wait": 1000}` | pause: 1000 ms, or `"2s"`, `"1:30"`. Any length; the step timeout doesn't apply |

### 5.2 Operating a form

| Step | Does |
|---|---|
| `{"set": label, "value": v}` | set a widget, through its change callback, as the firmware reports a person's edit. PASS if the widget then reads `v` |
| `{"expect": label, "value": v}` | check a widget's value |
| `{"expect": "#1", "contains": "Cap 500"}` | check a widget's label text |
| `{"expectSub": 10}` | check which subform is showing |
| `{"link": "Sub 2 >>"}` | click a link. Follow it with `waitSub` |
| `{"key": "KEY_2"}` | press and release a key in the form. KEY_5 and KEY_ESC close the form unless the target calls `form.preventDefault`, as on a transmitter |
| `{"button": "Show"}` | press the F key whose label is "Show" |
| `{"focus": 3}` | move the focus to form row 3 (row 1 is the first `form.addRow`), for keys that act on the focused row. Set it right before the key |
| `{"answer": true}` | answer the next `form.question` yes (or `false` for no). Put it before the step that causes the question |
| `{"restore": true}` | put this subform's widgets back to the values they had when UIDriver first saw them, through the target's callbacks. `{"restore": "label"}` for one widget |
| `{"close": true}` | `form.close()`, then wait for the form to close |

What `set` takes, by widget:

| Widget | `"value"` |
|---|---|
| intbox | the raw integer: `30` |
| selectbox | the item's text (`"BDS"`, which must match one item exactly) or its index (`2`) |
| checkbox | `true` or `false` |
| textbox | the text |
| inputbox | a control name (`"SA"`), or `{"switch": "SC", "mode": "S", "activeOn": -1}` with `system.createSwitch`'s modes (S P I C E). `false` unassigns it |

`"noReadback": true` on a `set` is for a widget whose app may refuse
the value and put the old one back: the step passes unless the callback
errors. Check the outcome with `expect`.

An example with each kind:

```json
{"steps": [
  {"waitForm": true},
  {"set": "Spike Sel", "value": "C"},
  {"set": "Spike Chk", "value": true},
  {"set": "Spike Switch", "value": {"switch": "SC", "mode": "S", "activeOn": -1}},
  {"expect": "Spike Switch", "value": "SC"},
  {"key": "KEY_1"},
  {"expectState": "tgt.lastKey", "value": "1"},
  {"answer": true},
  {"link": "Sub 2 >>"},
  {"waitSub": 2},
  {"set": "Spike Int2", "value": -7},
  {"link": "<< Back"},
  {"waitSub": 1},
  {"expect": "Spike Sel", "value": "C"},
  {"restore": true},
  {"expect": "Spike Sel", "value": "A"},
  {"close": true}
]}
```

### 5.3 Telemetry windows

| Step | Does |
|---|---|
| `{"telemKey": "KEY_3", "win": 1}` | send a key to the target's telemetry window 1. Only while that window is showing |
| `{"telemButton": "NoFly", "win": 1}` | press a telemetry user button by its label (`setTelemetryButton`, DS-24 II). FAIL if the button is hidden |
| `{"expectTelemButton": "NFAnn", "win": 1, "state": "highlighted"}` | check a button's state: `"disabled"`, `"enabled"`, `"highlighted"`, `"hidden"` (or 0, 1, 2, 3) |
| `{"expectTelemButton": 4, "win": 1, "text": "T4"}` | check the label of button 4 |

### 5.4 Text and images on screen

These look at what the target draws with `lcd.drawText`,
`lcd.drawNumber` and `lcd.drawImage`, on the next frame.

| Step | Does |
|---|---|
| `{"expectText": "Loading"}` | PASS if the next frame shows it. On a FAIL the log lists what is on screen |
| `{"expectNoText": "Error"}` | the reverse |
| `{"waitText": "Lap 2"}` | PASS when a frame shows it; FAIL on timeout |
| `{"expectImage": "BDS458/17.png"}`, `expectNoImage`, `waitImage` | the same for images, named by the file `lcd.loadImage` loaded them from. An image from `lcd.createImage` is named like `created 480x320` |
| `{"dumpText": true}` | log every text and image of the next frame with its x, y. Handy when writing a script |

Options:

| Option | Meaning |
|---|---|
| `"win": 2` | look at telemetry window 2; `"win": "form"` for the form. Default: the form if it is open, else telemetry window 1 |
| `"region": [x, y, w, h]` | only text drawn starting inside that box. Leave a few pixels of margin: x, y are what the app passed, and fonts differ a little between radios |
| `"exact": true` | match the whole text |

```json
{"steps": [
  {"waitForm": true},
  {"dumpText": true},
  {"expectText": "sel=1", "region": [0, 0, 160, 14]},
  {"expectNoText": "error"},
  {"expectImage": "small_green_circle"},
  {"set": "Spike Chk", "value": true},
  {"waitImage": "small_red_circle"},
  {"key": "KEY_2"},
  {"waitText": "lastKey=2"},
  {"close": true},
  {"waitTelem": 1},
  {"expectText": "SpikeTgt telemetry", "exact": true, "win": 1}
]}
```

UIDriver sees only text drawn through `lcd.drawText` itself. An app
that keeps its own copy (`local drawText = lcd.drawText`) can't be
seen.

### 5.5 App state

These read what the app exposes through its hooks (section 6). SpikeTgt
exposes its state table as `tgt`.

| Step | Does |
|---|---|
| `{"expectState": "tgt.intVal", "value": 42}` | check a value. Also `min`/`max`, `tol`, `"oneOf": [a, b]`, `"notValue": v`. With none of them it just logs the value |
| `{"remember": "tgt.intVal", "as": "before"}` | save a value as `$before` |
| `{"waitEvent": "imageLoaded"}` | wait for the app to report an event since the last action step. `"value"` to match the event's value |
| `{"sampleState": "rscu.steer", "for": "20s"}` | read a number every loop for that long and log the count, min, max, mean, spread, number of changes and biggest jump. Checks: `"maxSpread"`, `"maxJump"`. `"angle": true` takes differences mod 360. `"as": "st"` saves `$st_spread`, `$st_jump`, `$st_changes`, `$st_min`, `$st_max`, `$st_mean`. `"trace": 500` logs the value every 500 ms |
| `{"setState": "rscuHdg.mode", "value": 2}` | write into a table the app exposes, for test-only settings |

```json
{"steps": [
  {"waitForm": true},
  {"expectState": "tgt.intVal", "value": 10},
  {"remember": "tgt.intVal", "as": "before"},
  {"set": "Spike Int", "value": 55},
  {"expectState": "tgt.intVal", "notValue": "$before"},
  {"expectState": "tgt.intVal", "min": 50, "max": 60},
  {"expectState": "tgt.telButtons", "oneOf": ["yes", "no"]},
  {"link": "Sub 2 >>", "onlyIf": {"state": "tgt.intVal", "value": 99}},
  {"answer": true},
  {"link": "Sub 2 >>"},
  {"waitEvent": "sub", "value": 2},
  {"close": true}
]}
```

The first `link` is skipped, because `tgt.intVal` is 55, not 99.

### 5.6 Announcements

UIDriver logs the target's calls to `system.messageBox`, `playFile`,
`playNumber`, `vibration` and `playBeep`, and passes them on. Calls
from other apps are ignored.

| Step | Does |
|---|---|
| `{"waitMessage": "Restart app"}` | a message box whose text contains this |
| `{"waitAudio": "nofly"}` | a `playFile` whose file name contains this |
| `{"waitNumber": 3}` | a `playNumber` of that value (`"tol"`, default 0.001; `true` for any; `min`/`max`; `"unit"`, `"label"`) |
| `{"waitVibration": "left"}` | `"left"`, `"right"` or `true`; `"profile": 3` |
| `{"waitBeep": true}` | a `playBeep` |

They count announcements since the last action step (section 4), and
each announcement satisfies one wait. On a timeout the log lists what
the app did announce. To require that something is *not* announced, add
`"absent": true` and `"for": "3s"`: a match in that time is a FAIL.

```json
{"steps": [
  {"waitForm": true},
  {"set": "Spike Int", "value": 77},
  {"waitMessage": "int 77"},
  {"waitAudio": "Duration"},
  {"waitNumber": 77},
  {"waitVibration": "right", "profile": 2},
  {"waitBeep": true},
  {"set": "Spike Int", "value": 20},
  {"waitAudio": "Duration", "absent": true, "for": "2s"},
  {"close": true}
]}
```

SpikeTgt makes one of each announcement when its intbox is set to 77.

### 5.7 Inputs and controls

| Step | Does |
|---|---|
| `{"setInput": "P6", "value": 0.5}` | `system.getInputs("P6")` returns 0.5, for the target and for SensorE, so a script can move SensorE's sliders and fly its simulated model. `"for": "target"` leaves SensorE alone |
| `{"clearInput": "P6"}` | back to the real control. `true`: all |
| `{"expectControl": 1, "value": 0.5}` | what the target last passed to `system.setControl`, by control number or registered label. `tol` (default 0.01), `min`, `max`. With none: just log it |
| `{"waitControl": "Flaps", "value": 1}` | wait until it is |

A scripted control also drives `system.getInputsVal` for a switch item
that reads it, and `getSwitchInfo`'s value.

Any `setControl` value outside -1 to 1 from the target is a FAIL,
charged to the step that was running, once per control.

```json
{"steps": [
  {"setInput": "P6", "value": 0.5},
  {"waitControl": "SpikeCtl", "value": 0.5},
  {"expectState": "tgt.p6", "value": 0.5},
  {"setInput": "SA", "value": 1},
  {"expectState": "tgt.sa", "value": 1},
  {"clearInput": true},
  {"expectControl": 1, "min": -1, "max": 1}
]}
```

SpikeTgt outputs P6 on its control 1, "SpikeCtl".

### 5.8 Sensors

These work with SensorE, SensorL or the emulator's own sensors.

| Step | Does |
|---|---|
| `{"setSensor": "Altitude", "value": 120}` | the target's `getSensorByID` and `getSensorValueByID` return 120 for that sensor. Only the target sees it |
| `{"setSensor": "Latitude", "valid": false}` | a sensor fault. While the latitude or longitude is faulted, the target's `gps.getPosition` returns nil |
| `{"clearSensor": "Altitude"}` | back to normal. `true`: all |
| `{"waitSensor": "Speed", "min": 15}` | wait until the sensor reads at least 15, as the target reads it: overrides included, and an invalid sensor counts as "not yet". `"as": "name"` saves the value |
| `{"expectSensor": "Fuel remaining", "max": 50}` | the same, checked once |

A sensor is named by its label. Add `"sensorName": "MGPS"` when several
sensors share the label, or give `"id"` and `"param"`.

```json
{"steps": [
  {"waitSensor": "Altitude", "min": 0, "as": "alt"},
  {"setSensor": "Altitude", "value": 120},
  {"expectState": "tgt.sensVal", "value": 120},
  {"expectSensor": "Altitude", "value": 120},
  {"setSensor": "Latitude", "valid": false},
  {"wait": 500},
  {"expectState": "tgt.posNil", "value": true},
  {"clearSensor": true},
  {"wait": 500},
  {"expectState": "tgt.posNil", "value": false}
]}
```

Overrides stay until cleared.

### 5.9 Controlling SensorE and SensorL

These call `system.SensorE` or `system.SensorL` (see
[SensorE.md](../SensorE/SensorE.md) section 9 and
[SensorL.md](../SensorL/SensorL.md) section 6). Only one of the two may
run.

| Step | Works with | Does |
|---|---|---|
| `{"sensorPause": true}` | both | freeze time and the flight simulator (or the replay). `false` resumes |
| `{"sensorTime": 30}` | both | set `t`, in seconds. For SensorL it is log time, and the step waits until SensorL has got there |
| `{"waitSensorTime": 40}` | both | wait until `t` reaches 40. Set `"timeout"` if that is far off |
| `{"sensorStep": 10}` | SensorE | while paused: run 10 simulator steps of 200 ms, and wait until they have run. SensorE steps when the target reads its GPS position |
| `{"sensorPosition": [120, -40]}` | SensorE | hold the GPS at x, y metres from SensorE's origin. `false` releases |
| `{"sensorPosition": {"lat": "41.340050", "lon": "-74.430933", "north": -3, "east": 5}}` | SensorE | hold it at a latitude and longitude, optionally offset in metres. Write the coordinates as strings: JSON numbers lose about 0.5 m |
| `{"sensorVars": {"xp": 0, "yp": -100, "heading": 90}}` | SensorE | set the simulator's `xp`, `yp`, `zp`, `heading`, `pitch`, or a `vars` variable |
| `{"sensorField": "My Field"}` | SensorE | choose the GPS origin field, by name or index |

The emulator's state is readable with `expectState` as `sensorE.t`,
`sensorE.x`, `sensorE.y`, `sensorE.latStr`, `sensorE.held`, ... and
`sensorL.t`, `sensorL.done`, ... A FAIL line ends with the emulator's
`t` (and SensorE's x, y), which helps to find the moment in the flight.

```json
{"steps": [
  {"sensorPause": true},
  {"sensorPosition": [120, -40]},
  {"wait": 500},
  {"expectState": "sensorE.x", "value": 120},
  {"expectState": "sensorE.held", "value": true},
  {"sensorPosition": false},
  {"sensorTime": 30},
  {"sensorStep": 10},
  {"expectState": "sensorE.t", "value": 32, "tol": 0.01},
  {"sensorPause": false},
  {"waitSensorTime": 35}
]}
```

Ten steps of 200 ms move `t` from 30 to 32.

### 5.10 Files, CPU, structure

| Step | Does |
|---|---|
| `{"expectFile": "Apps/DFM-Dial/DD_Test.jsn", "contains": "[null"}` | PASS if the file contains that text (plain text, not a pattern). `"absent": true`: it must not. No `contains`: the file must exist; `absent` alone: it must not |
| `{"expectFile": file, "path": "Array.2.1.cyc", "value": 9}` | check one value of a JSON file (numbers index arrays). `"count": 2` in place of `value` checks a table's length |
| `{"cpuStart": true}` | start tracking the target's peak CPU |
| `{"cpuCheck": 80}` | stop tracking; FAIL if the peak was over 80%. `true` only reports it |
| `{"log": "text"}` | write a line to the log |
| `{"repeat": 5, "steps": [...]}` | repeat a block |

About CPU: `system.getCPU()` can only be read inside the target's form
and telemetry callbacks and around keys; the target's `loop()` and
`init()` can't be measured. In the emulator the numbers are not real
run time. Only a transmitter tells you for sure.

```json
{"steps": [
  {"waitTelem": 1},
  {"telemKey": "KEY_2", "win": 1},
  {"expectState": "tgt.telemKey", "value": "2"},
  {"telemButton": "T3", "win": 1},
  {"expectTelemButton": "T3", "win": 1, "state": "highlighted"},
  {"expectTelemButton": 4, "win": 1, "text": "T4"},
  {"cpuStart": true},
  {"repeat": 3, "steps": [
    {"telemKey": "KEY_1", "win": 1, "gap": 100}
  ]},
  {"cpuCheck": true},
  {"expectFile": "Apps/SpikeTgt/UIDriver/config.jsn", "contains": "sensorConfig"},
  {"expectFile": "Apps/SpikeTgt/UIDriver/config.jsn", "path": "stopOnFail", "value": false},
  {"sampleState": "tgt.sensVal", "for": "3s", "as": "alt", "maxSpread": 300},
  {"log": "finished"}
]}
```

### 5.11 Steps for the tester

For checks only a person can make. Under TestMitter nobody is there:
`confirm` is logged as SKIP and counted as skipped, never as passed.

| Step | Does |
|---|---|
| `{"confirm": "Did the map zoom in?"}` | ask the tester. While the target's form is open the question shows in a box at the bottom of the form (`"bannerTop": true` for the top) and the tester answers F1 = Yes, F2 = No. With no form open, the box shows for `"look"` (default 5 s), then a yes/no pop-up. Yes is PASS, no is FAIL. Keep the text under about 60 characters; `"title"` sets the pop-up's bold line |
| `{"note": "Press ESC, then F1", "ms": 20000}` | show instructions in a box for that long (default 10 s) |

### 5.12 TestMitter-only steps

On the emulator these are logged as SKIP.

| Step | Does |
|---|---|
| `{"restartApp": "DFM-Dial"}` | restart an app as a transmitter does when you change model and back: `destroy` (where apps save), then load and `init` again. Files and saved values stay. `"model": "B"` changes the model in between |
| `{"openForm": "DFM-Batt"}` | open an app's menu form, or a form by its label, as the pilot would. Follow it with `waitForm` |

---

## 6. App hooks

An app can show UIDriver its internals. UIDriver publishes
`system.UIDriver` when it loads, in every mode including `off`. On a
transmitter, or without UIDriver, it is nil, so a guarded call costs
one test and its arguments are never built:

```lua
local uid = system.UIDriver          -- read it in init()
if uid then uid.expose("browse", function() return browse end) end
if uid then uid.check(browse.Idx >= 1, "browse.Idx in range") end
if uid then uid.event("imageLoaded", currentImage) end
```

| Call | Does |
|---|---|
| `expose(name, getter)` | scripts read `getter().a.b` as `"name.a.b"` with `expectState`. The getter runs only when asked. Return the live table if scripts should `setState` into it |
| `check(cond, msg)` | a false `cond` is a FAIL charged to the step that was running, logged with a traceback. Each message is logged once; repeats are counted. With no script playing, it also shows a message box |
| `event(name, value)` | for `waitEvent` |

Keep checks free of side effects, since they don't run on a
transmitter, and out of tight drawing loops, since they count toward
the app's CPU.

---

## 7. Recording

Mode `record` writes what you do in the target's form to
`rec-<date>-<time>.jsn` in the app's `UIDriver/` folder: key presses,
widget changes, links, and telemetry button presses (by label). The
file is a playable script, and a quick way to start a new test. Rename
it to keep it; `rec-*.jsn` files are ignored by git.

By default the rotary keys (KEY_UP, KEY_DOWN) are not recorded;
`recordRotary` turns that on. `recordAnnouncements` adds a wait step
for each announcement the app makes.

---

## 8. Results

Each step logs one line: its number, an outcome, the step's name and
what happened.

| Outcome | Meaning |
|---|---|
| `PASS` | a check that held |
| `FAIL` | a check that didn't, or a step that timed out. Shown as `##### FAIL #####` |
| `ok` | a step that checks nothing (a wait, a log line, an action without a read-back) |
| `SKIP` | not run: an `onlyIf` that didn't match, an unattended `confirm`, or a TestMitter-only step on the emulator |
| `WARN` | not a step: something worth knowing, such as an over-long message box or a failed image load by the target |

The run ends with a summary:

```
==== DONE: 112 steps run, 26 PASS, 0 FAIL, 69 ok, 17 skipped; app checks: 11 passed, 0 failed ====
```

"app checks" counts the app's own `uid.check` calls. With a FAIL the
line is framed with `#####` and the failed steps are listed after it. A
run that ends early says `STOPPED` and why.

A run fails if any step FAILed, any app check failed, or the script
didn't finish.

---

## 9. Limits

- **Opening the form.** Nothing in Lua can open the target's form in
  the emulator. A person opens it once; begin with `waitForm`.
- **Editing is not tested.** Steps feed values through each widget's
  change callback, the way the firmware reports an edit. They don't
  turn the rotary knob or move the focus, so the firmware's own editing
  is not exercised.
- **Inputbox.** A `set` passes the target a switch item made with
  `system.createSwitch`, as the firmware does after a person assigns a
  control. It doesn't use the firmware's dialog.
- **CPU.** The target's `loop()` and `init()` can't be measured, and
  emulator CPU numbers are not real run time (5.10).
- **Text.** Only text drawn through `lcd.drawText` and
  `lcd.drawNumber` is seen (5.4).
- **A transmitter.** UIDriver doesn't run on one.

---

## 10. Problems

| Symptom | Cause |
|---|---|
| Nothing happens after choosing a script | Mode is `off`, or the script begins with `waitForm` and the target's menu hasn't been opened |
| `STOPPED: ... you left the menu` | the form closed while a form step was due (section 4, "Stay in the menu") |
| A step fails with `no widget '...' on subform 1; have ...` | the log lists the labels on the form; the widget may be on another subform (add a `waitSub`), or two share the label (`"nth"`) |
| A `set` on a selectbox fails | the text matches no item (the log lists them) or several (use the index) |
| A wait times out though the app did announce | the announcement came before the last action step; add `"anyTime": true`, or move the wait |
| `expectText` fails but the text is on screen | the text is in another window (`"win"`), outside the `"region"`, or drawn through the app's own copy of `lcd.drawText` |
| The script runs again every time the apps load | set Mode back to `off` |
| The wrong sensors | check the `SensorE config:` line in the log; `sensorConfig` is read when the apps load |
| A WARN about a misspelt timeout | the key must be exactly `"timeout"` |
| A `confirm` is SKIPped | the run is unattended (TestMitter) |

---

## 11. Examples in this repo

| Script | Shows |
|---|---|
| `SpikeTgt/UIDriver/spike-test.jsn` | each widget, a question, subforms, a telemetry key |
| `SpikeTgt/UIDriver/text-test.jsn`, `image-test.jsn` | text and image checks, including two steps that fail on purpose |
| `SpikeTgt/UIDriver/ann-test.jsn` | every announcement wait |
| `SpikeTgt/UIDriver/inputs-test.jsn`, `inputbox-test.jsn` | controls, switch items, sensor overrides and faults |
| `SpikeTgt/UIDriver/sensore-test.jsn` | pausing, stepping and placing SensorE |
| `SpikeTgt/UIDriver/tele-buttons.jsn` | telemetry user buttons |
| `DFM-Maps/UIDriver/nofly-test.jsn` | a real flight test: SensorE positions, no-fly announcements, stick shake |
| `DFM-TimG/UIDriver/timg-test.jsn` | a test on a replayed log (SensorL) |
| `DFM-Batt/UIDriver/` | `restartApp`, `openForm` and `expectFile` across several flights |
| `DFM-Rscu/UIDriver/` | flying SensorE's model with `setInput`, `sampleState` |

---

## 12. How it works and history

When UIDriver's file loads, it replaces `system.registerForm`,
`system.registerTelemetry` and several `form` functions. Every app that
registers a form or telemetry window then gets wrapped callbacks in
place of its own (except UIDriver, SensorE and SensorL). For every app
but the target the wrappers just call the app's callbacks. For the
target, script steps run inside its own callbacks, so every `form` call
happens while the target's form is the active one. The emulator loads
every app's file before calling any `init()`, so the order of the apps
doesn't matter. It is the same idea as SensorE's.

UIDriver was coded in 2026 by Claude Code with guidance from Dave
McQueeney (DFM).
