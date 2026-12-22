# Release Notes for Version 4.3b of CTU-DFM

CTU-DFM is a turbine dashboard for the CTU and Xicoy telemetry (RPM, EGT,
fuel, pump, status), a modified version of Daniel M's CTU app.

Version 4.3b follows 4.2. It is a bug-fix release from a code review, with
new and corrected turbine curves. Your settings are kept.

## Fixed

- **False low-fuel alarms.** When the fuel reading was missing (lost for
  more than 4 seconds, or never received while the status was), the app
  took it as 0% and, with fuel warnings on, announced low fuel and
  vibrated every repeat interval. No fuel data now gives no alarm.
- **Telemetry window title.** Choosing another turbine in the menu now
  changes the window title ("Turbine: ...") at once, not at the next
  start.
- **Start-up message.** "No ECU controller found" was cut off on a DS-24.
  It now reads "CTU: no ECU sensor"; the console says what to do (detect
  the sensors, then restart the app).
- The app no longer writes an LF_<model>.jsn fuel file into its folder
  when it closes; nothing read it.
- **Fuel warning threshold.** Changing "Low fuel" in the fuel warnings menu
  switched the warning on and didn't change the threshold until the app
  restarted. It now sets the threshold at once.
- **Status announcements that were silent.** 36 voice file names in the ECU
  message lists didn't match any file (a leading space, spaces or dots in
  place of underscores, or ".wav" twice). They were never played. Among
  them: JetCat "No pump", "Accel too slow", "2nd engine comm", the German
  "Power failure", "Prop fail", "2nd engine fail"; ProJET "Slow down",
  "Cal. idle", "Go idle", "Wait acc", "ECU Offline" (German); Kingtech
  German "Burner on", "Stage 1-3", "Ignition", "Low RPM" and others; Xicoy
  "Sticklo!" and German "Ignition", "Startbad". All now play.
  EvoJET "Lock" has no recording and stays silent.
- **Missing turbine file.** If the turbine chosen in the menu no longer had
  its file, the app stopped with a Lua error. It now uses the defaults
  (120 kRPM, 800 C) and prints a note on the console.
- **Turbine "...".** Choosing "..." after a turbine kept showing that
  turbine's thrust. It now shows "---".
- **Missing language file.** A saved language with no text file now falls
  back to English instead of a Lua error.
- **EGT needle** stops just past the end of the dial (as RPM does) instead
  of swinging round.
- The large fuel bar no longer runs 2 pixels past its frame at 100%.
- Saving the message list or the fuel file no longer errors when the file
  can't be written.
- **Status message page.** Ticks changed there were used for the rest of
  the session even when you left without "<< Save & Back". Leaving any
  other way now puts them back as they were. The "Cancel" button, which
  did nothing, is gone.

## Turbines

Thrust is shown in lbf, from idle RPM up. The curves go through the
maker's published idle and full-throttle figures (a cube law in between),
for a standard day; there is no correction for air pressure or
temperature.

- **New: JetCat P100** ("JetcatP100" in the menu): 44 to 154 kRPM, 2 N at
  idle, 100 N (22.5 lbf) at full.
- **JetCat P300 corrected:** it showed 58 lbf at full; rated is 300 N
  (67.4 lbf). Idle is now 35 kRPM (was 30) and 14 N, from the data sheet.
- **New: Merlin M182NG** ("MerlinM182NG"): 30 to 124 kRPM, 5.5 N at idle,
  18.2 kg (178.5 N, 40.1 lbf) at full. From the JetsMunt manual (v1.8, 2023).
- **New: Merlin M210TS** ("MerlinM210TS", sold as XM210NG): 28 to 122 kRPM,
  6 N at idle, 210 N (47.2 lbf) at full. Same manual.
- **Xicoy X95:** its file had no curve, so thrust always showed "---". Now
  48 to 175 kRPM, 3.8 N at idle, 95 N (21.4 lbf) at full.
- The Merlin 200XBL file is now strict JSON (7.0E-05 for 7.E-05); its
  values are unchanged.

## Smaller download

The gauges have been drawn with needles for a while, so the 208 gauge and
fuel images (one per 5%) are no longer needed: one dial image per size and
colour remains. 67 voice files that no message uses were removed. The app
folder is about 16 MB smaller.
