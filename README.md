# JetiLuaDFM

Lua apps for JETI DC and DS transmitters, by Dave McQueeney (DFM), many
of them built with Harry Curzon. This repository holds the source of
the apps, the tools used to test them, and the code of the website that
delivers them, [www.jetiluadfm.app](http://www.jetiluadfm.app).

- [Getting the apps](#getting-the-apps) (pilots: start here)
- [The apps](#the-apps)
- [For developers: the test tools](#for-developers-the-test-tools)
- [Repository layout](#repository-layout)
- [Building and releasing](#building-and-releasing)
- [Reference documents](#reference-documents)
- [Credits, licence and contact](#credits-licence-and-contact)

## Getting the apps

You don't need anything from this repository to use the apps. JETI
Studio installs them on your transmitter.

**Maps and Instrument Panel.** These two carry content that is yours
alone: the maps of your fields, the panels you design. Go to
[www.jetiluadfm.app](http://www.jetiluadfm.app). It explains how to set
up your fields or panels and how to have JETI Studio download the app
and your content to the transmitter. There are also links to Harry
Curzon's YouTube training videos.

**All the other apps.** Add these lines to JETI Studio, in the
Configuration menu's Apps Sources tab:

```
http://www.jetiluadfm.app/staticrepo/DFMHC/Apps.json
http://www.jetiluadfm.app/staticrepo/DFM/Apps.json
```

The first is the DFMHC set, a collaboration with Harry Curzon. The
second is the DFM set: other apps, less thoroughly tested, but you are
welcome to use them. The apps then appear at the bottom of JETI
Studio's list, below JETI's own.

## The apps

From the website, with your own content:

| App | What it does |
|---|---|
| DFM-Maps | Shows the model's flight path on the transmitter screen over a map image of your field, zooming to fit. No-fly zones with warnings, and a triangle racecourse |
| DFM-InsP | Instrument panels: gauges and displays that you design on the website, shown as telemetry windows |

The DFMHC set, with Harry Curzon:

| App | What it does |
|---|---|
| DFM-Amix | Builds the two mixing curves that correct knife-edge trim on aileron and elevator |
| DFM-Batt | Battery tracker: define groups of packs, choose the packs for each flight, and keep their cycle counts |
| DFM-Crow | Builds a mixing curve that corrects pitch trim over the range of crow braking |
| DFM-Dial | Configurable dials, bar graphs and charts for telemetry values |
| DFM-GRat | Computes and announces glide ratio |
| DFM-SWT | Up to four different announcements from one momentary button, chosen by pressing it several short times or once long |
| DFM-Temp | Temperature display, with pictures of the engines and where the probes are |
| DFM-TimV | Variable-rate count-down timers: they run at full speed at full throttle and slow down as the stick comes back |
| DFM-Watt | Computes and announces the power drawn by an electric motor |
| V-SensXF | JETI's V-Sensor app with extended functions: any number of named variables made from telemetry |

The DFM set:

| App | What it does |
|---|---|
| CTU-DFM | A turbine dashboard for the CTU (RPM, EGT, fuel, pump, status), a modified version of Daniel M's CTU app |
| DFM-HUD | Drives Engo (ActiveLook) glasses as a head-up display. Needs extra ESP32 hardware in the transmitter |
| DFM-Smoke | Smoke pump controller: by switch, knob or voice command, in Morse or other patterns, or with a duty cycle set by telemetry |
| DFM-SpdA | Announces speed at intervals, which can shorten as the speed changes |
| DFM-TimG | The "geriatric timer": a flight timer and fuel display in a large font, with announcements |

These one-line descriptions are the `summary` in each app's `App.json`.
Each app's folder also has a description page (`<App>.html`), which is
what JETI Studio shows.

## For developers: the test tools

JETI's emulator runs an app but gives it no sensors and no way to
script a test. These tools fill the gap. They work in the emulator, and
unattended on any PC, so the tests run on every push.

| Tool | What it is | Document |
|---|---|---|
| SensorE | simulated telemetry sensors: sliders, Lua expressions, a GPS flight simulator, a settable clock | [SensorE/SensorE.md](SensorE/SensorE.md) |
| SensorL | replays a transmitter log file as live telemetry | [SensorL/SensorL.md](SensorL/SensorL.md) |
| UIDriver | drives an app from a JSON script (keys, forms, sticks, sensor faults) and checks what it shows, announces and outputs | [UIDriver/UIDriver.md](UIDriver/UIDriver.md) |
| TestMitter | a fake transmitter written in Lua: runs apps and scripts off the emulator, faster than real time, as a DS-24 II, DS-24 or DS-16 | [TestMX/README.md](TestMX/README.md) |

Start with [TestMX/README.md](TestMX/README.md): it explains how the
four fit together, how to run the test suite, and how to write a test.
It also has a list of transmitter differences and Lua pitfalls that
have bitten these apps ("Gotchas").

SensorE and SensorL are useful by themselves, with no testing in mind:
they let you develop any telemetry app in the emulator, with no change
to the app.

Smaller tools, each in its own folder: GpsTest, EnvDump, FontDump,
JsonProbe, ImgTest and others measure what a real transmitter does, so
that TestMitter can copy it. SpikeTgt is the app UIDriver is tested
against.

## Repository layout

The repository is the JETI Studio emulator's `Apps/` folder. The
emulator lists the `.lua` files at the top of that folder, so the top
level holds only links into the app folders (`DFM-Maps.lua ->
DFM-Maps/DFM-Maps.lua`), which git ignores. The `appset` script chooses
which apps are linked.

| Where | What |
|---|---|
| `DFM-*/`, `CTU-DFM/`, `V-SensXF/` with an `App.json` | the apps the build packages: code, language files, audio, description page. An app's `SensorE/` and `UIDriver/` subfolders are its test configs and scripts |
| `TestMX/`, `UIDriver/`, `SensorE/`, `SensorL/`, and the small tool folders | the test tools |
| `build/`, `sh/`, `.github/` | building and releasing; zips go to `zip/` |
| `dynamic-repo-server/`, `maps-web/`, `common-resources/` | the website |
| `Docs/` | reference documents and working notes |
| `AppsNotShipped/` | older apps and projects that aren't distributed from here, kept for reference. They may not run as they are. To try one in the emulator: `appset add <App>` |

Anything in an app's folder ships to pilots, so test data lives under
`TestMX/fixtures/`, not beside the app.

## Building and releasing

`build/script.lua` builds every folder that has an `App.json`. CI
(`.github/workflows/main.yml`) runs the test suite on every push to
`dev`, `beta` and `master` and on pull requests. Work happens on `dev`.
A push to `beta` that passes the tests publishes to the staging
website, where testers try it; the production website is then promoted
from staging.

To run the tests yourself, see section 2 of
[TestMX/README.md](TestMX/README.md).

## Reference documents

In `Docs/`:

- JETI's Lua API documents for the DC/DS transmitters (versions 1.5 and
  1.7, PDF).
- Working notes between development sessions (`handoff-*.md`,
  `claude-sessions.md`). These are a record, not documentation.

## Credits, licence and contact

- **Harry Curzon** conceived several of these apps, tests them all in
  the air, and makes the training videos.
- **Russell McQueeney** wrote most of the website and much of the
  build.
- **JETI model** provide the transmitters, the Lua API and the
  emulator, and answered many questions.
- Much of the 2026 work, including the test tools and their documents,
  was done with Claude Code.

The code is released under the MIT licence: see [LICENSE](LICENSE).
Parts that came from elsewhere belong to their authors and keep their
own terms: Lua CJSON in `TestMX/cjson/` (its own `LICENSE`), JETI's
documents in `Docs/`, and the apps this work builds on (Daniel M's CTU
app, JETI's V-Sensor).

Have fun, and please feel free to raise any issues here.

Dave McQ
