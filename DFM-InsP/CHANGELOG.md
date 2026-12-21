# Release Notes for Version 0.95 of DFM-InsP

Version 0.95 (build 0.95.1221b) follows 0.89, the last version on the
website. Its main change is support for the full screen of the DC/DS-24 II.
Pilots with older transmitters get the bug fixes and the other new features
too.

Many thanks to Harry Curzon for testing on his DS-24 II and for his
detailed reports.

## What you need to do

1. **Make a new repo and reinstall the app.** Go to the instrument panel
   website, reload the page so you have the latest website code, and create
   a new Jeti repo with your panels. Check that your repo URL is still in
   Jeti Studio's configuration (File/Configuration/App sources), then use
   Studio's Lua App Manager to uninstall and re-install the app. Your
   panels, Lua variables and settings on the transmitter are kept.

2. **DC/DS-24 II owners: make large screen panels.** Each panel on the
   website shows its screen, "Screen: Standard (320x160)" or "Screen:
   Large screen (458x343)". Press "Convert to large screen" to make a
   standard panel full size, then adjust the gauges' positions and sizes.
   A repo with at least one large screen panel installs as "DFM-InsP
   (large screen)", for the DC/DS-24 II only. Standard panels still work on
   a DS-24 II, in the TX's compatibility mode, but they don't use the full
   screen. Large panels don't work on older transmitters.

3. **Check your Lua variables that read sensors.** They are now in your
   default units (Settings/Units), as the gauges already were (see #11). If
   you converted units by hand in an expression, for example `spd / 3.6`,
   remove that conversion.

4. **No change to the Lua time limit is needed.** DFM-InsP is designed to
   run with the transmitter's default time limit multiplier (150% on
   current firmware). Raise it only if the transmitter stops (kills)
   DFM-InsP, for example when you open Edit Panel: Applications, User
   Applications, press F1, then F1 again for the Lua runtime settings, and
   set Time limit multiplier.

5. **A QR code on the website's repo screen.** It is for JAFO, the phone
   app: JAFO scans it to load your panels. You don't need it for the
   transmitter.

## New features/changes - DC/DS-24 II

6. **Full screen panels.** Large screen panels use the whole 458 x 343
   pixel screen of the DC/DS-24 II. The app switches the screen between
   full size and compatibility mode to suit each panel's image.

7. **Images load in steps.** When a window changes panel, the panel image
   and the background image are loaded in separate steps (a black panel
   shows for a moment), so the transmitter isn't asked to do it all at
   once.

## New features/changes - General

8. **Renaming a Lua variable updates everything that uses it.** If
   variable *ratio* is `spd / vario` and you rename *spd* to *airspeed*,
   *ratio* becomes `airspeed / vario`. The same goes for gauges whose input
   is a Lua expression, on every panel. Only whole names change: renaming
   *S1* doesn't touch *S10*. Text on a panel that shows a variable comes
   from the website, so change it there. Extensions that need a particular
   name (GlideRatio needs *vario*) aren't changed. Logs use the new name
   after the app restarts.

9. **Lua variable names are checked.** A name must start with a letter or
    `_` and contain only letters, digits and `_`, and must not already be
    used by another variable or a built-in function (such as `abs`,
    `sqrt`, `minV`). Otherwise the name stays as it was, and the app says
    "InsP: name in use" or "InsP: not a valid name".

10. **A Lua variable that is in use can't be deleted.** The app says, for
    example, "InsP: vario used by ratio" or "InsP: T1 used by a gauge".
    Change or delete those first. Before, the delete went through and the
    variables that used it quietly read 0. The Lua expression editor also
    no longer offers a variable its own name.

11. **Lua variables from sensors are in your default units**, as the
    gauges are. They also keep reading the same sensor if the
    transmitter's sensor list changes.

12. **The sequencer (Edit Links) follows your panels.** Deleting a panel,
    or clearing its image to ---, removes the sequencer entries that name
    it, with a message; changing a panel's image makes its entries follow.
    At startup, one message tells you if entries name panels that are gone,
    so you can fix them in Edit Links.

13. **"+" skips panels without an image.** A sequencer "+" (next panel) and
    the rotate panels switch step to the next panel that has an image,
    instead of stopping on "No Panel Image". A new sequencer entry's To is
    "+", as the screen shows.

14. **Each panel has its own image.** Choosing an image another panel
    already uses is refused ("Image used by panel 2").

15. **Window 2 remembers its panel** (or off) across a restart.

16. The app's full version is shown in the title of its Settings screen
    (the transmitter's app list shows only the first 7 characters), and its
    messages start with "InsP:" and fit on a DS-24 screen; details go to
    the Lua console.

17. **Website panel editor:** the Auto and Manual color buttons no longer
    close the gauge editor; Manual colors start at the gauge's minimum
    (they were wrong unless the minimum was 0); an invalid color is outlined
    in red and the gauge keeps its last good color; each gauge box shows its
    type; a new vertical bar fits the standard screen. Panels are also saved
    as SVG for JAFO, so they stay sharp at any size (the transmitter uses
    the PNG). A privacy policy page is at /privacy.

## Bug fixes

18. A virtual gauge (a needle over your own background) made the
    transmitter stop the app. It now draws its needle, and the gauges after
    it on the panel are drawn.

19. A gauge without warning limits could stop the app as soon as it had a
    value. The limits now default to the gauge's minimum and maximum, as
    the gauge edit screen sets them.

20. A sequencer entry naming a panel that was gone, or a new entry with To
    "*", could blank telemetry window 1 in flight. Such an entry now leaves
    the window where it is.

21. Deleting a sequencer entry gave the entries below it the wrong switches
    after a restart.

22. Deleting a panel could leave windows 1 and 2 on the wrong panels, and
    leaving Edit Panel could leave window 1 blank.

23. mph readings were 1.4% off.

24. A Lua variable that wasn't a number (a ratio while its divisor read 0)
    could leave the settings file empty when the app closed.

25. Transmitter telemetry (RSSI and the like) was never read when the
    transmitter's clock started below zero (as the emulator's often does).
