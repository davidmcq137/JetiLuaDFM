# JetiLuaTest: automated tests for JETI DC/DS Lua apps

JetiLuaTest lets you test a JETI transmitter Lua app on your computer
without a person at the keys. You can run it unattended, faster than
real time, on Linux, macOS and Windows, and in CI on every push.

It has four parts:

- **TestMitter** (`TestMX/`) is a fake DC/DS firmware written in Lua. It
  loads your app and calls `init`, `loop` and the form and telemetry
  callbacks as a transmitter does. It runs them on a virtual clock and
  plays a chosen transmitter: the emulator, a DS-24 II on 6.06, a DS-24
  on 5.08 or a DS-16 on 5.06. Those profiles were measured on real
  transmitters.
- **UIDriver** (`UIDriver/`) drives your app from a JSON script. It
  presses keys, sets widgets, follows links, moves sticks and switches,
  and checks what the app shows, announces and saves.
- **SensorE** (`SensorE/`) gives your app simulated sensors, including a
  GPS flight simulator. You choose the values in a config file.
- **SensorL** (`SensorL/`) gives your app a real flight instead, by
  replaying a transmitter log file.

UIDriver, SensorE and SensorL are ordinary Lua apps. The same scripts
also run in the JETI Studio emulator, where you can watch them.

```
           your script (Apps/<App>/UIDriver/*.jsn)
                          |
                      UIDriver ---- presses keys, sets widgets,
                          |         checks screens, sounds and files
          +---------------+----------------+
          |                                |
     your app                   SensorE (simulated flight)
                                or SensorL (a flight log)

   all inside TestMitter (unattended, fast)
   or the JETI Studio emulator (by hand, in real time)
```

## An example: a battery tracker on a real flight

The example app is **DFM-Batt**, which tracks flight-pack capacity and
cycles. Its test `DFM-Batt/UIDriver/jungmeister.jsn` does the following:

1. It sets up a 5000 mAh pack with warnings at 50% and 30% left.
2. It picks the mAh sensor from the sensor list. SensorL builds that
   list from the header of a real log: a Jungmeister on a 6S pack with
   an MUI-75 that used 3792 mAh in ten minutes.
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

## Quick start

### 1. Get the `testmx` program

`testmx` is stock Lua 5.3.1 from lua.org. It is built with the two
settings that make it count like a JETI transmitter: `LUA_32BITS`
(32-bit integers and floats) and `LUA_FLOORN2I` (so `0.5 == 0` is
true). TestMitter's C helper and Lua CJSON are built in.

- **Download it** from this repo's Releases page:
  - `testmx-linux-x86_64`: any 64-bit Intel or AMD Linux (static)
  - `testmx-macos-arm64`: Macs with Apple silicon
  - `testmx-windows-x86_64.exe`: 64-bit Windows

  `SHA256SUMS.txt` holds the checksums. You'll rename the file in step 2.
  On macOS, a file downloaded with a browser is quarantined. Clear the
  flag once with `xattr -d com.apple.quarantine testmx` after renaming.
- **Or build it** (see "Building testmx" below). On an Intel Mac, build
  it.

### 2. Lay out the folders

TestMitter expects the JETI Studio layout: an emulator folder with your
apps in `Apps/`. Clone this repo as the `Apps` folder of a fresh one, and put the program
in `Apps/TestMX/` as `testmx` (`testmx.exe` on Windows):

```sh
mkdir -p ~/jlt/Emulator
git clone https://github.com/davidmcq137/JetiLuaTest.git ~/jlt/Emulator/Apps
cp testmx-linux-x86_64 ~/jlt/Emulator/Apps/TestMX/testmx   # your system's file
chmod +x ~/jlt/Emulator/Apps/TestMX/testmx                # not on Windows
```

### 3. Run the tests

Run them from the emulator folder:

```sh
cd ~/jlt/Emulator
Apps/TestMX/test/run-tests.sh "$PWD/Apps/TestMX/testmx"
```

Each test prints `PASS:` or `FAIL:`, and the last line is
`TestMitter tests: 0 failed`. Besides DFM-Batt, the suite checks
TestMitter itself against dumps from real transmitters:
- **GpsTest:** GPS maths
- **EnvDump:** the globals, libraries and constants an app sees
- **FontDump:** text sizes in every font
- **JsonProbe:** the JSON library

### 4. Run one script

```sh
Apps/TestMX/testmx Apps/TestMX/testmx-uid.lua --app DFM-Batt \
    --script jungmeister.jsn --model TestMX \
    --sensor SensorL --fixture batt-jungmeister
```

You'll see each step, then a `DONE` line with the counts, then
TestMitter's report (CPU per callback, `RESULT: PASS` or `FAIL`). The
exit code is 0 only when nothing failed.

**Windows:** use Git Bash or MSYS2. The tests need `cmp` and `diff`.
In MSYS2, install the `diffutils` package.

## Testing your own app

1. Copy `TestMX`, `UIDriver`, `SensorE` and `SensorL` into your
   emulator's `Apps` folder, next to your app's folder.
2. Write a script in `Apps/<YourApp>/UIDriver/<name>.jsn`. The steps are
   listed in [`UIDriver/UIDriver.md`](UIDriver/UIDriver.md). In the
   emulator, UIDriver's *record* mode writes your key presses as a
   script to start from.
3. Give your app sensors:
   - a SensorE config in `Apps/<YourApp>/SensorE/sensorEmulator.jsn`
     ([`SensorE/SensorE.md`](SensorE/SensorE.md)), or
   - a log file for SensorL ([`SensorL/SensorL.md`](SensorL/SensorL.md)).
4. Run it with `testmx-uid.lua` as in step 4 above, or in the emulator
   with UIDriver's menu.

Test data goes in **fixtures** (`TestMX/fixtures/<name>/`). A fixture is
laid out like a transmitter's SD card. A run reads from it but never
writes to it: everything an app writes goes to a temporary folder. That
way tests never see or change your real settings and logs. Use fixtures
for old settings files (upgrade tests), a pilot's saved data, or a
flight log.

The full guide is [`TestMX/README.md`](TestMX/README.md). It covers:
- writing a test
- device profiles
- several apps at once
- faking hardware on a serial port
- the virtual clock
- adding the tests to CI
- what TestMitter doesn't model, such as pixels and real telemetry
  timing

## How close to a real transmitter?

- **Numbers.** On these transmitters integers and floats are 32-bit,
  and `0.5 == 0` is true. `testmx` does the same, so an app's
  arithmetic, overflow and comparisons behave as on the transmitter.
- **Profiles.** EnvDump, FontDump and GpsTest were run on real
  transmitters, and their output is checked into `TestMX/test/`. The
  suite compares TestMitter's output with those dumps on every run.
- **Sorting.** String order uses the emulator's collation. On macOS and
  Windows `testmx` has its own copy of it.
- **Not modelled.** Pixels: TestMitter knows what an app draws, not what
  it looks like. Real telemetry timing. Calibrated CPU cost: CPU use is
  reported, not failed.
- **No `.lc` files.** JetiLuaTest tests your app as `.lua` source.
  Compiling for a transmitter needs JETI's compiler. `.lc` files written
  by `testmx` (for example with `string.dump`) won't load on a
  transmitter.

## Building testmx

You need a C compiler and `sh`. On Windows, use MSYS2 (MINGW64) with
`gcc` and `diffutils`.

```sh
sh Apps/TestMX/build-testmx.sh
```

This does the following:
1. It downloads lua-5.3.1 from lua.org and checks its SHA-256.
2. It compiles it unchanged, except for the two settings above.
3. It links in TestMitter's C helper and Lua CJSON.
4. It checks the result.

The script needs nothing from JETI. Its output is `TestMX/testmx`
(`testmx.exe` on Windows). `.github/workflows/testmx.yml` builds and
tests it on all three systems.

## Licence and credits

MIT, see [LICENSE](LICENSE). Lua CJSON (`TestMX/cjson`) is MIT under its
own licence. Lua 5.3.1 is MIT and is downloaded when you build.

The Jungmeister flight log is Harry Curzon's, used with his
permission.

This is a hobby project. It is not affiliated with or endorsed by JETI
model.

Coded by Claude Code with guidance from D. McQueeney
