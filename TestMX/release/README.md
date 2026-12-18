# JetiLuaTest: tools for testing JETI DC/DS Lua apps

JetiLuaTest helps you try out and test a JETI transmitter Lua app on your
computer, in the JETI Studio emulator or without it. It has tools for
three levels of experience. Start with the first and go as far as you
need:

| Level | Tool | What it does |
|---|---|---|
| **Start here** | **SensorE** and **SensorL** | Give your app telemetry sensors in the JETI Studio emulator: values you make up, or a real flight replayed from a log. No command line needed. |
| **Next step** | **jeti-lc** | Compile your app to a `.lc` file for the transmitter. |
| **For experts** | **TestMitter** (called TestMX from here on, after its folder) and **UIDriver** | Run your app unattended, faster than real time, from a test script, on Linux, macOS, Windows and in CI. |

The emulator has no sensors of its own, so an app that reads telemetry
has nothing to show there. SensorE and SensorL fill that gap. They are
ordinary Lua apps: add them to the model next to your app, and your app
sees sensors as it would on a transmitter. Your app needs no changes.

Contents:
[SensorE](#sensore-sensors-you-make-up) ·
[SensorL](#sensorl-a-real-flight-from-a-log) ·
[jeti-lc](#jeti-lc-making-lc-files) ·
[TestMX and UIDriver](#testmx-and-uidriver-automated-tests) ·
[Building](#building-testmx-and-jeti-lc) ·
[Licence and credits](#licence-and-credits)

## Getting the files

Download the repo: on GitHub, **Code**, then **Download ZIP**, and
unpack it. Or clone it:

```sh
git clone https://github.com/davidmcq137/JetiLuaTest.git
```

You'll copy folders from it into the emulator's `Apps` folder, the folder
where the emulator finds Lua apps. To find it, choose **File > Open data
folder** in JETI Studio. The `Apps` folder is inside its `Emulator`
folder:
- **Windows:** `%LOCALAPPDATA%\Jeti-Studio\Emulator\Apps` (that is,
  `C:\Users\<you>\AppData\Local\Jeti-Studio\Emulator\Apps`)
- **macOS:** `~/Library/Preferences/Jeti-Studio/Emulator/Apps`
- **Linux:** `~/.config/JETI-Studio/Emulator/Apps`

In these instructions, *`Apps`* means that folder.

## SensorE: sensors you make up

SensorE gives your app sensors whose values you describe in a small JSON
file: a fixed number, a value that follows a slider, a waveform, a
battery that drains, or a GPS flying a figure of eight.

**Set it up once:**

1. Copy the `SensorE` folder into *`Apps`*.
2. Move `SensorE.lua` out of that folder, up into *`Apps`* itself. The
   emulator only finds apps at the top level of *`Apps`*, not in
   folders inside it. SensorE reads its examples and settings from the
   `SensorE` folder, so you need both:
   ```
   Apps/
     SensorE.lua        <- the app the emulator lists
     SensorE/           <- its folder: the examples and the guide
       SensorE.md
       examples/...
   ```
3. In the emulator, add **SensorE** and your app to the model's Lua
   applications.

**Choose an example.** The examples came with the `SensorE` folder, in
`SensorE/examples/`, one folder each. There's nothing to copy: you tell
SensorE which one to use. Make a file *`Apps`*`/SensorE.jsn` (next to
`SensorE.lua`) with this one line in it:

```json
{"configDir": "Apps/SensorE/examples/slider"}
```

To try another example later, change `slider` to its name.

Then reload the Lua apps (F2 on the emulator's User Applications screen,
or Reload on its Lua console). Your app's sensor menu now lists the
example's sensors. The console says which file SensorE read.

| Example | What it gives you |
|---|---|
| `slider` | One value, "EGT", that follows slider P5 from 0 to 800 °C. The simplest possible setup. |
| `waveforms` | EGT as a slow wave, Airspeed with some noise, Gear from switch SA, and Stage counting 0 to 3. |
| `battery` | A flight pack: Voltage, Current (set with P1, 0 to 40 A) and Capacity used in mAh, which rises as the pack drains. |
| `gps-figure` | An MGPS with position, altitude, speed and course, flying a figure of eight over a field. |

The simplest one, `SensorE/examples/slider/sensorEmulator.jsn`, is all
there is to a sensor:

```json
[
  {"id": 1, "param": 0, "sensorName": "", "label": "Demo"},
  {"id": 1, "param": 1, "type": 1, "decimals": 0,
   "sensorName": "Demo", "label": "EGT", "unit": "°C",
   "luaExp": "P5(0,800)"}
]
```

The first line is the sensor ("Demo"), and each line after it is one of
its values. `luaExp` says what the value is: here, slider P5 scaled from
0 to 800.

**Your own sensors.** Make a folder *`Apps`*`/MyApp/SensorE/`, copy the
example closest to what you need into it, and change it. Then name the
folder: `{"configDir": "MyApp"}`. You can edit the file while the
emulator runs, then reload the Lua apps to see the change.

The full guide is [`SensorE/SensorE.md`](SensorE/SensorE.md): all the
fields, what you can write in `luaExp`, the GPS flight simulator, and
the clock.

## SensorL: a real flight from a log

SensorL replays a transmitter log file. Your app sees the logged model's
real sensors, with their real names and values, at the speed they were
flown. It's the best way to see what your app does in a real flight.

**Set it up once:**

1. Copy the `SensorL` folder into *`Apps`*.
2. Move `SensorL.lua` out of that folder, up into *`Apps`* itself. As
   with SensorE, you need both the file and the folder.
3. In the emulator, add **SensorL** and your app to the model's Lua
   applications. Use SensorL or SensorE, not both.

**Try the example flight.** The repo includes a real ten-minute flight:
a Jungmeister on a 6S pack with an MUI-75 battery sensor and a GPS.
Copy one of these files over *`Apps`*`/SensorL/SensorL.jsn`, then reload
the Lua apps:

| Example | What it gives you |
|---|---|
| `SensorL/examples/jungmeister.jsn` | The whole flight, every sensor in the log: GPS, receiver, MUI-75 and more. |
| `SensorL/examples/jungmeister-battery.jsn` | Only the MUI-75's Voltage, Current and Capacity, starting a minute into the flight. A short sensor list is easier to choose from. |

The second one shows the settings you're most likely to want:

```json
{
  "logFile": "Apps/SensorL/examples/jungmeister-2021-08-28.log",
  "fastForward": 60,
  "showSensors": ["MUI-75_Capacity", "MUI-75_Current", "MUI-75_Voltage"],
  "selectedSensors": {
    "MUI-75_Voltage":  true,
    "MUI-75_Current":  true,
    "MUI-75_Capacity": true
  }
}
```

`fastForward` skips the first 60 seconds of the log. `selectedSensors`
lists the values your app sees, each named as sensor, underscore, label.
`showSensors` puts values in SensorL's telemetry window, so you can
watch them play.

**Your own flights.** Copy a log from your transmitter's `Log` folder
(for example `Log/20240526/14-03-12.log`) into the emulator's `Log`
folder, keeping its date folder, and set `logFile` to
`"Log/20240526/14-03-12.log"`.

The full guide is [`SensorL/SensorL.md`](SensorL/SensorL.md).

## jeti-lc: making .lc files

`jeti-lc` compiles an app to a `.lc` file for the transmitter. Its output
is byte for byte what JETI's own compiler makes; the test suite checks
that on every run.

Download it from this repo's
[Releases page](https://github.com/davidmcq137/JetiLuaTest/releases/latest):
- `jeti-lc-windows-x86_64.exe`: 64-bit Windows
- `jeti-lc-macos-arm64`: Macs with Apple silicon
- `jeti-lc-linux-x86_64`: any 64-bit Intel or AMD Linux

Rename it to `jeti-lc` (`jeti-lc.exe` on Windows). On Linux and macOS,
make it runnable with `chmod +x jeti-lc`.

**On Windows**, drop `.lua` files or a folder on `jeti-lc.exe`. The
`.lc` files appear next to them, and the window stays open until you
press Enter.

**From a command line:**

```sh
jeti-lc DFM-Batt.lua        # writes DFM-Batt.lc next to it
jeti-lc DFM-Batt/           # every .lua in the folder
jeti-lc -g DFM-Batt.lua     # keep debug info
```

- **Stripped by default.** The `.lc` is smaller and uses less of the
  transmitter's memory, but error messages have no line numbers. `-g`
  keeps the debug info, for apps where you want line numbers in errors.
- **Safe.** Each `.lc` is loaded back before it's written, a `.lua` is
  never overwritten, and a syntax error names the file and line.

**The programs aren't signed**, so they come with warnings:
- **Windows:** in Edge, choose **Keep**. In SmartScreen, choose
  **More info** and then **Run anyway**.
- **macOS:** a file downloaded with a browser is quarantined. Clear it
  once with `xattr -d com.apple.quarantine jeti-lc`.

`SHA256SUMS.txt` on the Releases page has the checksums.

## TestMX and UIDriver: automated tests

This part is for developers who are comfortable with a command line and
want tests that run by themselves, for example in CI on every push.

- **TestMX** (`TestMX/`) is a fake DC/DS firmware written in Lua. It
  loads your app and calls `init`, `loop` and the form and telemetry
  callbacks as a transmitter does. It runs them on a virtual clock and
  plays a chosen transmitter: the emulator, a DS-24 II on 6.06, a DS-24
  on 5.08 or a DS-16 on 5.06. Those profiles were measured on real
  transmitters.
- **UIDriver** (`UIDriver/`) drives your app from a JSON script. It
  presses keys, sets widgets, follows links, moves sticks and switches,
  and checks what the app shows, announces and saves.

SensorE and SensorL give the app its sensors in these tests too. The
same scripts also run in the JETI Studio emulator, where you can watch
them.

```
           your script (Apps/<App>/UIDriver/*.jsn)
                          |
                      UIDriver ---- presses keys, sets widgets,
                          |         checks screens, sounds and files
          +---------------+----------------+
          |                                |
     your app                   SensorE (simulated flight)
                                or SensorL (a flight log)

   all inside TestMX (unattended, fast)
   or the JETI Studio emulator (by hand, in real time)
```

### An example: a battery tracker on a real flight

The example app is **DFM-Batt**, which tracks flight-pack capacity and
cycles. Its test `DFM-Batt/UIDriver/jungmeister.jsn` does the following:

1. It sets up a 5000 mAh pack with warnings at 50% and 30% left.
2. It picks the MUI-75's Capacity from the sensor list, which SensorL
   builds from the header of the Jungmeister log.
3. It plays the flight. It checks that the first warning comes when the
   log passes 2500 mAh, that "land now" comes at 3500 mAh, and that
   neither comes early or twice.
4. It restarts the app and checks the saved files: one cycle on the pack
   and the right sensor ID.

The whole ten-minute flight runs in about 2.5 seconds. Part of the
script:

```json
  {"set": "Battery mAh sensor", "value": "MUI-75-> Capacity"},
  ...
  {"waitSensorTime": 320, "timeout": "7m"},
  {"waitAudio": "Lang/en/Low_Battery", "absent": true, "for": "1s"},
  {"waitAudio": "Lang/en/Low_Battery", "timeout": "40s"},
```

DFM-Batt has 13 more scripts that use SensorE:
- a full flight on a simulated pack
- one test for each bug the scripts found and that was then fixed
- a pilot's day with two models
- upgrades from files written by older versions of the app

### Quick start

**1. Get the `testmx` program.** `testmx` is Lua 5.3.1 with JETI model's
changes, published with their permission. It counts like a JETI
transmitter: 32-bit integers and floats, and `0.5 == 0` is true. It
also reads and writes the transmitter's `.lc` format. TestMX's C
helper and Lua CJSON are built in.

Download it from the Releases page, next to `jeti-lc`:
`testmx-linux-x86_64` (static), `testmx-macos-arm64` or
`testmx-windows-x86_64.exe`. On an Intel Mac, build it (see
"Building" below).

**2. Lay out the folders.** TestMX expects the JETI Studio layout:
an emulator folder with your apps in `Apps/`. Clone this repo as the
`Apps` folder of a fresh one, and put the programs in `Apps/TestMX/` as
`testmx` and `jeti-lc` (`.exe` on Windows):

```sh
mkdir -p ~/jlt/Emulator
git clone https://github.com/davidmcq137/JetiLuaTest.git ~/jlt/Emulator/Apps
cp testmx-linux-x86_64 ~/jlt/Emulator/Apps/TestMX/testmx    # your system's files
cp jeti-lc-linux-x86_64 ~/jlt/Emulator/Apps/TestMX/jeti-lc
chmod +x ~/jlt/Emulator/Apps/TestMX/testmx ~/jlt/Emulator/Apps/TestMX/jeti-lc
```

**3. Run the tests,** from the emulator folder:

```sh
cd ~/jlt/Emulator
Apps/TestMX/test/run-tests.sh
```

Each test prints `PASS:` or `FAIL:`, and the last line is
`TestMitter tests: 0 failed`. Besides DFM-Batt and `jeti-lc`, the suite
checks the SensorE and SensorL examples above, and TestMX itself
against dumps from real transmitters:
- **GpsTest:** GPS maths
- **EnvDump:** the globals, libraries and constants an app sees
- **FontDump:** text sizes in every font
- **JsonProbe:** the JSON library

**4. Run one script:**

```sh
Apps/TestMX/testmx Apps/TestMX/testmx-uid.lua --app DFM-Batt \
    --script jungmeister.jsn --model TestMX \
    --sensor SensorL --fixture batt-jungmeister
```

You'll see each step, then a `DONE` line with the counts, then
TestMX's report (CPU per callback, `RESULT: PASS` or `FAIL`). The
exit code is 0 only when nothing failed. Add `--lc` to run the app the
way the transmitter runs its `.lc` file.

**Windows:** use Git Bash or MSYS2. The tests need `cmp` and `diff`; in
MSYS2, install the `diffutils` package. If `git clone` fails with
`unable to get local issuer certificate`, your antivirus (Norton, for
one) or a company proxy is checking HTTPS with its own certificate.
Clone with Windows' certificate store instead:
`git -c http.sslBackend=schannel clone ...`

### Testing your own app

1. Copy `TestMX`, `UIDriver`, `SensorE` and `SensorL` into your
   emulator's `Apps` folder, next to your app's folder.
2. Write a script in `Apps/<YourApp>/UIDriver/<name>.jsn`. The steps are
   listed in [`UIDriver/UIDriver.md`](UIDriver/UIDriver.md). In the
   emulator, UIDriver's *record* mode writes your key presses as a
   script to start from.
3. Give your app sensors with SensorE or SensorL, as above.
4. Run it with `testmx-uid.lua` as in step 4, or in the emulator with
   UIDriver's menu.

Test data goes in **fixtures** (`TestMX/fixtures/<name>/`). A fixture is
laid out like a transmitter's SD card. A run reads from it but never
writes to it: everything an app writes goes to a temporary folder. That
way tests never see or change your real settings and logs.

The full guide is [`TestMX/README.md`](TestMX/README.md). It covers
writing a test, device profiles, several apps at once, faking hardware
on a serial port, the virtual clock, testing the `.lc` you ship, adding
the tests to CI, and what TestMX doesn't model.

### More examples

The tests of the larger apps in
[JetiLuaDFM](https://github.com/davidmcq137/JetiLuaDFM), where these
tools were developed, show more of what TestMX and UIDriver can do:

| Where | What it shows |
|---|---|
| [`DFM-Maps/UIDriver/`](https://github.com/davidmcq137/JetiLuaDFM/tree/dev/DFM-Maps/UIDriver) (`nofly-test.jsn`, `maps-smoke.jsn`) | a large app, with the same script run on two transmitter profiles (DS-24 II and DS-24) |
| [`TestMX/test/`](https://github.com/davidmcq137/JetiLuaDFM/tree/dev/TestMX/test) (`maps-clock.lua`) | a test written in Lua instead of a script: 25 cases from a table |
| [`DFM-InsP/UIDriver/`](https://github.com/davidmcq137/JetiLuaDFM/tree/dev/DFM-InsP/UIDriver) (`panel-list.jsn`, `bad-settings.jsn`) | fixtures with saved settings, a broken settings file, and the app run as bytecode with debug info (`--lc-g`) |
| [`DFM-Rscu/UIDriver/`](https://github.com/davidmcq137/JetiLuaDFM/tree/dev/DFM-Rscu/UIDriver) (`rscu-wind-leg.jsn` and the other `*-leg` scripts) | SensorE flight models, with the app's control outputs checked during a simulated flight |
| [`DFM-HUD/UIDriver/`](https://github.com/davidmcq137/JetiLuaDFM/tree/dev/DFM-HUD/UIDriver) (`engo-test.jsn`) | faking hardware on the serial port (Engo smart glasses) |

They're for reading. Their apps aren't in JetiLuaTest, so they don't
run here: in this repo's suite they print `SKIP:`. To run them, clone
JetiLuaDFM, which has the same layout. Its suite is
`TestMX/test/run-tests.sh` too.

**These are working copies.** JetiLuaDFM's `dev` branch holds the apps
as they're being developed, not the released versions. They're useful
as examples of how to write tests, but at any moment an app or its
tests may be unfinished, and not every script is guaranteed to pass.
For the released apps, use the JETI App Manager or
[jetiluadfm.app](https://jetiluadfm.app).

### How close to a real transmitter?

- **Numbers.** On these transmitters integers and floats are 32-bit,
  and `0.5 == 0` is true. `testmx` does the same, so an app's
  arithmetic, overflow and comparisons behave as on the transmitter.
- **Profiles.** EnvDump, FontDump and GpsTest were run on real
  transmitters, and their output is checked into `TestMX/test/`. The
  suite compares TestMX's output with those dumps on every run.
- **Bytecode.** `testmx` and `jeti-lc` use JETI's Lua, so `.lc` files
  are in the transmitter's format.
- **Sorting.** String order uses the emulator's collation. On macOS and
  Windows `testmx` has its own copy of it.
- **Not modelled.** Pixels: TestMX knows what an app draws, not what
  it looks like. Real telemetry timing. Calibrated CPU cost: CPU use is
  reported, not failed.

## Building testmx and jeti-lc

You need a C compiler, `sh` and `patch`. On Windows, use MSYS2 (MINGW64)
with `gcc`, `diffutils` and `patch`.

```sh
sh Apps/TestMX/build-testmx.sh
```

This does the following:
1. It downloads lua-5.3.1 from lua.org and checks its SHA-256.
2. It applies JETI model's changes, `TestMX/jeti-lua.patch`: 32-bit
   numbers, the transmitter's bytecode format and its type numbers.
   The patch is short and says what each change is for.
3. It links TestMX's C helper and Lua CJSON into `testmx`, and
   builds `jeti-lc`.
4. It checks the results.

The output is `TestMX/testmx` and `TestMX/jeti-lc` (`.exe` on Windows).
`.github/workflows/testmx.yml` builds and tests them on all three
systems.

## Licence and credits

MIT, see [LICENSE](LICENSE). Lua CJSON (`TestMX/cjson`) is MIT under its
own licence. Lua 5.3.1 is MIT and is downloaded when you build. JETI
model's changes to it (`TestMX/jeti-lua.patch`) are published with their
permission, with thanks.

The Jungmeister flight log is Harry Curzon's, used with his
permission.

This is a hobby project. It is not otherwise affiliated with or
endorsed by JETI model.

Coded by Claude Code with guidance from D. McQueeney
