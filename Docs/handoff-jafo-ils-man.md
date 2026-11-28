# Handoff: the ILS and Man glasses gauges

Written 2026-11-28 in the Linux DFM-BLE session, for the sessions working
on JAFO (the iOS app, repo dfmBleApp, and JAFO for Android if it draws
gauges). Branch `dev`. The source is `DFM-HUD/DFM-HUD.lua` in this repo;
line numbers are as of commit bfe2a63.

## Where JAFO is

`GaugeKind` in `JAFO/Gauges/GaugeCatalog.swift` (dfmBleApp bdc5c19) lists
all 12 of DFM-HUD's kinds and draws 10. **`ils` and `man` are the two left**
(`isSupported` false).

## The short version

**These two are not like the other ten.** They don't show their assigned
sensor values. Both work from the GPS position relative to a runway line
that the pilot sets in flight. Both were left unfinished in DFM-HUD, and
on a real TX **they never worked**, because of a typo (below). So treat
this as a redesign guided by the user's intent (next section), not a
line-by-line port.

## What they are for (from the user, 2026-11-28)

**ILS** simulates a full-size aircraft's instrument landing system. The
point where the brakes are released for takeoff is taken as the intended
touchdown point on return. A glideslope runs **backwards** from it,
opposite the takeoff direction, at **6°** (full-size aircraft use 3°,
which was too flat for models in flight testing). On approach the glasses
show the vertical and horizontal deviation from that line.

- **Decided:**
  - **The runway comes from two switches,** so no field data is needed.
  - **Touchdown point:** where the brakes are released (the Takeoff
    switch). Its altitude is the zero for the glideslope.
  - **Runway direction:** from the brake-release point to the gear-up
    point (the Gear up switch).
  - **Landing is in the takeoff direction.**
- **A restriction, by design:**
  - The pilot must take off conventionally and flip the switches at the
    right moments. No takeoff run means no ILS.
  - With brakes and retracts, these are naturally the brake and gear
    switches. Otherwise the pilot assigns any two switches and flips them
    at brake release and at the gear-up point.
- **Optional later:** DFM-Maps field data (the runway from the field
  JAFO is at) is the only safe way to land the other way after a wind
  change. Without it the two points can't simply be swapped, because the
  gear-up point may lie past the end of the runway.

**Man** is a trace for aerobatics; the name is very likely short for
"manoeuvre", so a clearer name in JAFO is fine. In competition, judges
grade how a manoeuvre is flown: is it centred on the pilot, is the loop
round, do the half rolls of a Cuban 8 happen at the same point. Many
manoeuvres (loop, Immelmann, split-S, Cuban 8) lie in an upright plane.
So the gauge projects the model's path onto an upright plane in front of
the pilot and traces it on the glasses. In the user's words, the model
flies behind a semi-transparent movie screen and we see only its shadow.

## The runway line both depend on

DFM-HUD's menu "GPS and ILS setup" (lines 4135-4215) has:

- a **Takeoff switch** and a **Gear up switch**. When each flips on,
  DFM-HUD stores the GPS point there (loop, lines 2676-2709). The takeoff
  switch also stores the altitude then, so later altitudes are relative to
  it;
- the GPS latitude, longitude and altitude sensors;
- for Man, "screen distance" (`distMan`, default 200 m) and "flight width"
  (`fltWidth`, default 200 m).

The runway direction is the bearing from the takeoff point to the gear-up
point (`gearUp2toB`). Nothing draws until both points exist.

**Bug: on a real TX the gear-up point is never set.** Line 2703 assigns
`Glass.var.gearUP` (capital UP); everything else reads
`Glass.var.gearUp`. In the emulator, init loads fixed Black Dirt points
instead (lines 5232-5243: takeoff 41.34062,-74.43160; gear up
41.337295,-74.430496; pilot 41.33980,-74.43146), which is the only way
these gauges ever drew.

**The pilot position** is `Glass.var.zeroPos`, the first GPS fix (line
2874).

## ILS (`ALILSGauge`, lines 1698-1770; values at 2780-2802)

**Drawing:** a circle of radius 20 at the centre, 4 circles of radius 5 each
side of it, 15 px apart; a vertical localizer line and a horizontal
glideslope line. Black and white only. The commented-out `drawILSGauge`
(line 573) is an older TX-screen version: ignore it.

**Values, recomputed every loop when both points exist:**

- **Localizer:** `deltaB` = (bearing from here to the gear-up point) -
  (runway bearing), in degrees. Shown only when |deltaB| < 10:
  `ilsLoc = 10 * deltaB` px, the line drawn at `centre - ilsLoc`, clipped to
  half the gauge's width. Outside ±10° there are no lines at all.
- **Glideslope:** a **fixed 6°** slope (`GSdeg`, no setting).
  `ilsGS = 10 * (6 - atan(alt / distance to the takeoff point))` in
  degrees. Shown only when the bearing from here to the takeoff point is
  within ±45° of the runway bearing. The line is drawn at `centre + ilsGS`,
  clipped to the gauge's height.
- **The gauge's own input values (`val`, `val2`) are ignored.**

Unclear in the original: bearings aren't wrapped to ±180 before
comparing, so a runway near north can jump; the approach end is assumed to
be the takeoff end.

## Man (`ALMan`, lines 2124-2183; track at 2745-2777)

A 3D "pilot's eye" view of the recent flight path.

**Track:** up to 40 points (`historyPts`), spaced over
`Glass.settings.historyLength` seconds. Each point is:

- `theta` = bearing(here → pilot) - runway bearing - 90;
- `x` = d·sin(theta), `y` = d·cos(theta), where d = distance from here to
  the pilot. So y is along the line of sight in front of the pilot and x
  across it, with the runway as the reference;
- `z` = altitude above the takeoff point.

Also `leftRight` = +1 or -1, the direction of flight along the runway:
heading minus runway bearing, between 90 and 270 or not.

**Drawing** (width W, height H; `fw` = flight width / 2;
`refDist` = screen distance):

- clear; a cross-hair through the gauge centre and a circle of radius 10
  (gray, or white in the editor preview). The vertical line is the
  pilot's own position, to judge centring against; the horizontal line is
  the middle of the height range (`fw`, 100 m by default);
- each point projected onto a screen `refDist` in front of the pilot:
  `s = refDist / |y|`, `sx = x·s`, `sz = z·s`, then
  `px = W - W·(sx + fw·W/H) / (2·fw·W/H)` and `pz = H·sz / (2·fw)`; a
  filled circle of radius 2 if it falls inside the gauge. These are
  ActiveLook coordinates, which run the other way on both axes (see
  `ALScreen`), so as the wearer sees it higher is up and the pilot's right
  is on the right. This is a perspective projection from the pilot's
  eye (the "shadow" with the light at the pilot): a manoeuvre flown
  farther out than the screen looks smaller, as it does to the pilot and
  the judges;
- a short vertical bar at
  `W/2 + W/2 · 10 · leftRight · (refDist - y_last) / (2·fw·W/H)`, clipped:
  how far the latest point is in front of or behind the "screen", with its
  direction flipped by the direction of flight. **Its purpose is unknown:**
  the user doesn't remember and will try the gauge to find out (perhaps
  the distance-out judging point).

**Ideas for JAFO:**
- **A longer, finer trace using the glasses' own persistent display.**
  DFM-HUD clears the gauge and redraws every point on each update, so its
  40 points over 20 s (one per 0.5 s, about 10 per loop) were limited by
  how much it could draw on the glasses each time. With a fixed scale,
  JAFO can instead draw only each new point (one small circle, about a
  dozen bytes) and let the glasses keep the rest:
  - clear only when the pilot starts a new manoeuvre (a switch or a
    glasses gesture) or the scale changes;
  - a trace kept until cleared is simplest, and suits judging a whole
    manoeuvre. A limited-length trail is possible by drawing the oldest
    point in black, but that can nick the cross-hair or newer points, so
    redraw the cross-hair now and then;
  - nothing else may draw over the gauge's area, or it erases the trace.
  (The user's idea, 2026-11-28.)
- Take the pilot's position from the phone's own GPS, since the pilot
  carries it. DFM-HUD used the model's first GPS fix (`zeroPos`), wherever
  the model was when it powered up.

## What JAFO already has to build on

- **GPS and altitude:** JAFO's shared GPS feed (the map uses it).
- **Switches:** DFM-BLE sends the pilot's chosen switches as EX sensor
  0xA41F:0xDF02 "TX switches" (-100.0 / 100.0 %). A takeoff or gear-up
  switch can be picked from those in JAFO's settings, so the TX needs no
  change.
- **Field data (optional, later):** DFM-Maps' field data has a runway per
  field (`Field.runway.path` and `.heading`, read by DFM-HUD's `rwy2XY`).
  It is needed only for landing the other way (above).

## Still open (ask the user)

1. **Man's short vertical bar:** what it should show (above).
2. **Man's pilot position:** the phone's GPS, or as DFM-HUD.
3. **ILS glideslope:** stay at a fixed 6°, or become a setting?
4. **Which to build first,** and when: ILS's purpose and design are now
   settled; Man's bar isn't.

Nothing in DFM-HUD or DFM-BLE (Lua) changes for this. **Reply in
`Docs/handoff-jafo-ils-man-reply.md`** if anything is needed from the TX
side.
