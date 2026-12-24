# Release Notes for Version 2.4 of DFM-SpdA

DFM-SpdA (Speed Announcer) speaks the model's speed at intervals that
shorten as the speed changes, calls the speed every few seconds below
Vref, and warns of overspeed and stall.

Version 2.4 follows 2.3. Your settings are kept.

## Fixed

- **Sensor menu.** The menu listed each telemetry device's name on a
  line of its own, above its sensors. That line has no value: choosing
  it gave no speed and no announcements. The menu now lists the sensors
  as in the other DFM apps, "Device-> Sensor", and the device lines
  are gone. If a device line was chosen before, the menu now shows "..." and the telemetry window
  "---": choose the speed sensor again.

# Release Notes for Version 2.3 of DFM-SpdA

DFM-SpdA (Speed Announcer) speaks the model's speed at intervals that
shorten as the speed changes, calls the speed every few seconds below
Vref, and warns of overspeed and stall.

Version 2.3 follows 2.2. It is a bug-fix release from a code review.
Your settings are kept.

## Fixed

- **Speed from sensors set to other units.** The app assumed every
  sensor reports m/s. A sensor set to km/h, mph, kt. or ft/s was
  converted a second time (a km/h sensor with mph chosen read about 3.6
  times too high, and the stall warning came at the wrong speed). The
  speed is now converted by the unit the sensor reports on each read. A
  sensor reporting any other unit (or none) is taken as already in the
  units chosen in the menu.
- **"ft/s" units.** The menu offered "ft./s", which isn't a JETI voice
  unit, so the unit wasn't spoken. It is now "ft/s".
- **Repeated warnings.** The overspeed and stall warnings re-armed as
  soon as the speed was back across the threshold, so a speed hovering
  at the threshold repeated the warning and the stick vibration. They
  now arm again only after the speed has moved 5% of the threshold (at
  least 2) back past it.
- **Proportional controls as switches.** The enable and continuous
  switches were on only at exactly full travel, so a slider or a switch
  with reduced travel never turned them on. They now count as on above
  half travel.
- **Telemetry window kept an old speed.** With both switches off, or
  the sensor lost, the "Calibrated Airspeed" window kept showing the
  last speed. It now shows the current speed whenever the sensor has
  one (switches off too) and "---" when it doesn't. The window now has
  the speed in a large font and the stall speed below it; the old single
  line was wider than the small window on a DS-24.
- **Wrong sensor shown in the menu.** The chosen sensor was remembered
  by its place in the sensor list, so after a sensor was added or
  removed the menu showed another sensor (the app still read the right
  one). The menu entry is now found by the sensor's ID.
- **Reference speed 0.** Vref could be set to 0, which made "airspeed
  alive" play at once and turned off the short calls below Vref. The
  lowest Vref is now 1; a saved 0 is read as 1.

## Changed

- **The model file is no longer read.** Before 2.3 the app read the
  calibration ("pitotCal") from Apps/DFM-<model>.jsn at each start, when
  that file existed, and it replaced the menu setting. A file without
  pitotCal (for example one written for DFM-Smoke) made the app fail on
  every loop, and a damaged file stopped it at start. The calibration
  now comes only from the menu ("Airspeed calibration (%)"). If you used
  a pitotCal in that file, enter the same value in the menu.
- Shorter menu labels; "Airspeed Calibration Multiplier (%)" didn't fit
  on a DS-24.
- The hidden debug setting (speed change scale 99 on, 98 off) is
  removed. Debug output is on only in the emulator.
- The firmware 4.22 check is removed: every transmitter the app installs
  on has newer firmware.
- Unused code (language scaffolding) and the unused voice file
  Spd_ann_act.wav are removed. V_ref_speed.wav stays: DFM-Auto and
  DFM-CTUat play it.
- README: when the announcements start (above Vref/2) and when the stall
  warning arms (after the speed has been above Vref), units, switches,
  warnings, installation.
