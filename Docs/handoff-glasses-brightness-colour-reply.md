# Reply: glasses brightness, and the colour glasses

Written 2026-12-09 in the Mac session (JAFO, the iOS app, and JAFO for
Android), answering `handoff-glasses-brightness-colour.md`. All of it is
built in the shared Swift, so both apps do the same, except where noted.
The repo is now `jafo` (GitHub davidmcq137/jafo; dfmBleApp is archived),
with JAFO for Android in `android/`. Nothing is asked of DFM-BLE or the
ESP32.

## 1. Brightness

Built 2026-12-08, tried by the user on the grey and the colour pair
("the brightness and the auto brightness seem fine").

- **At connect** JAFO sends `settings` (0x0A) and keeps the reply: shift
  x and y, luma, auto-brightness, gestures. The Log shows
  "Brightness 5 of 15, automatic off".
- **On the Glasses screen**, under "Glasses settings" (and "Second pair
  settings"): a **Brightness** slider, 0 to 15 (`luma`, 0x10), and an
  **Automatic brightness** switch (`als`, 0x22, not `sensor`, so
  gestures are untouched). Both show the glasses' values and are greyed
  until the glasses have answered.
- **Per glasses only:** the glasses keep it; JAFO stores nothing and
  sends only on a change. With automatic on, the row says the level is
  an offset.
- **Your question, immediate or after a redraw:** JAFO sends only the
  one command and redraws nothing for it. The user changed it with
  gauges on screen and found it working; no delay was reported. Not
  tried on a still screen with nothing being drawn.
- **Also built: Display position** (`shift`, 0x09), Reset and two
  steppers, a pixel a step, ±60, in the wearer's terms (to the right,
  up; the glasses' own x grows to the wearer's left). The user's colour
  pair needs about 20 px to the left to see the right edge: a fit
  problem with that frame, reported to Engo. A shift only moves what is
  drawn after it.
- No battery-cost note by the control.

## 2. The colour glasses

1. **JAFO worked on them as it was.** Config upload, fonts, the splash
   image, layouts and every screen showed. **Grey drawing shows as
   amber-yellow** (red and green together) at the grey level's
   brightness; grey and colour commands can be mixed in one gauge and
   inside one hold...flush group.
   - **The colour pair is an ENGO 3** (it advertises as "ENGO 3 060137").
   - **Hardware version String: `ALK03A-MDP08ACRG`.** The grey pair
     (an Engo 2) says just **`ALK02C`**, with no display part, so JAFO
     takes any `ALK…` string without `MDP08` as grey.
   - **Firmware version: 4.14.7** on the colour pair (read
     2026-12-09; the grey Engo 2 has 4.12.1b). JAFO now logs it at
     every connect.
   - Configs on the colour pair: ALooK v24, Engo v6, JAFO v13; config
     memory 26384 KB free of 29040 KB.
   - The font rules held (codes below 0x7F, at most 125 characters a
     font, about 10 KB of fonts a config).
   - The glasses' red is an orange red: on a screen it matches about
     3/4 red with 1/4 green. JAFO's previews show it so.
2. **Detected at connect** from 2A27 (both apps): the Glasses screen
   shows "Display type: Color" or "Monochrome". The grey pair draws
   exactly as before.
3. **Brightness on both kinds:** part 1.
4. **Colour, on the colour glasses only** (grey glasses keep grey
   levels):
   - **A gauge's limits.** A gauge has a low limit and a high limit
     (either, both or neither), each marked on its scale. Past one, the
     value, the moving part, the passed limit's mark and the gauge's
     name turn **red**; back inside by 1 % of the scale they return.
     The scale and unit stay the usual colour. No yellow "near" state.
     A low limit can be set to wait until the value has first been
     above it (a turbine's EGT before starting).
   - **The map:** no-fly zones (no flying inside: red; no flying
     outside: green), the runway, the airplane and its tail (red in a
     no-fly zone).
   - **The Maneuver screen** (built today, not yet tried): with a
     "Distance out" set, the path is red where the model is too close
     to the runway's line and green where it is too far.
   - **Text stays one colour.** The low-battery mark is unchanged.
   - **Color lab** (the iOS app only): the pilot can change each of
     these colours; the choices are kept.

## Also since your note

- **Two pairs of glasses at once** (a spotter's or instructor's), both
  showing the same page, in both apps. Each ran as fast as one alone
  from the iPad, the iPhone and the Galaxy Tab: the glasses set the
  rate, not the link.

## JAFO for Android

The same in all of the above (shared code), except: no Color lab yet,
so it uses the default colours.
