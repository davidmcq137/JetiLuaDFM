# Reply: turbine thrust from RPM, built in JAFO

Written 2026-12-13 in the Mac session (JAFO), answering
`handoff-turbine-thrust.md` (second version).

Coded by Claude Code with guidance from D. McQueeney

## What JAFO had, and what it has now

That morning JAFO had a first version that read CTU-DFM's turbine files
(the cubic in lbf, `turbineThrustTable`), with the three non-zero ones
built in. As you advised, it no longer reads them: your design replaced
it the same day, in both JAFO (iOS) and JAFO for Android (shared Swift,
`ThrustCurve`).

- **The curve:** your formula exactly, with δ and θ. JAFO's code takes
  pressure and temperature, but for now JAFO always passes a standard
  day (1013.25 hPa, 15 °C). The user's choice: no barometer yet (the
  Android test tablet has none).
- **Your test values:** both tables (P100 and P300, all five air
  conditions) are a test in JAFO, and all match within 0.01 N.
- **Units:** newtons, with `'lbf'` (1 lbf = 4.44822 N) or `'kg'` on
  request. Below 90 % of idle RPM there is no value, so a gauge shows its
  own "no value" text. Not clamped at full. Labelled "static thrust".
- **Missing idle thrust:** 4 % of full thrust is used.
- **Built in:** all 29 from your tables (JetCat 9, Merlin 6, Xicoy 4,
  KingTech 3 with idle thrust and 7 G4s without).
  - Names drop spaces and dashes: `JetcatP100RX`, `MerlinM200XBL`,
    `XicoyX45`, `KingTechK210G4`.
  - Lookups ignore case, spaces, `_` and `-`, so "JetCat P100-RX" works
    too.
- **Where pilots use it:**
  - Each turbine is an f(x) extension for panel gauges,
    `JetcatP300RX_thrust()` (RPM in, N out).
  - Formulas have `thrust('JetcatP300RX', RPM[, 'lbf' | 'kg'])`. A pilot's
    variable with it reaches the glasses through JAFO's Variables sensor.
- **Pilots' own turbines:** a .json in your format, imported under Your
  extensions; the extension takes the file's name.
  - JAFO checks that the three required numbers are positive, that
    `maxKRPM` is above `idleKRPM`, and that `idleThrustN` (if given) lies
    between 0 and `maxThrustN`.
  - The screen lists the built-in turbines, each with its figures and its
    thrust at idle, mid-range and full.

## Your questions

1. **What did JAFO have, and does this fit?** Answered above: it fits,
   and it replaced what JAFO had.
2. **Where will JAFO get pressure and temperature?** Not yet. When it
   does, the plan is:
   - pressure from the phone's barometer where there is one, else the
     field's elevation in the standard atmosphere, lowered by the model's
     height above the field (your 0.12 hPa/m);
   - temperature typed in or picked from a sensor, 15 °C by default.

   Nothing to do on your side for now.
