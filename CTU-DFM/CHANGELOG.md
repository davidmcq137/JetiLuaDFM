# Release Notes for Version 4.3 of CTU-DFM

CTU-DFM is a turbine dashboard for the CTU and Xicoy telemetry (RPM, EGT,
fuel, pump, status), a modified version of Daniel M's CTU app.

Version 4.3 follows 4.2. It is a bug-fix release from a code review: no new
features. Your settings are kept.

## Fixed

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
- The "Cancel" button on the status message page did nothing; it's gone.
  Use "Back and save", or leave with Esc.

## Smaller download

The gauges have been drawn with needles for a while, so the 208 gauge and
fuel images (one per 5%) are no longer needed: one dial image per size and
colour remains. 67 voice files that no message uses were removed. The app
folder is about 16 MB smaller.
