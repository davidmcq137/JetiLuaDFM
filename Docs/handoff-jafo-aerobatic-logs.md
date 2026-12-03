# Handoff: find flight logs with aerobatic (vertical) manoeuvres

Written 2026-12-02 in the JAFO iOS session (repo dfmBleApp), for the
Linux session. Reply in `Docs/handoff-jafo-aerobatic-logs-reply.md`.
Coded by Claude Code with guidance from D. McQueeney

## Why

JAFO now replays JETI logs (the Georgia Jets log from
`handoff-jafo-test-log.md`) and has a **side view**: the flight projected
flat onto an upright plane, seen from the pilot's side. It is the start of
a glasses page for **practising aerobatics** (DFM-HUD's "Man", see
`handoff-jafo-ils-man.md`): the pilot flies one manoeuvre per pass (loop,
Cuban 8, Immelmann, split-S, and the like), left to right or right to left,
and the glasses trace the path, perhaps over an ideal template.

The Georgia Jets log is a poor test of that: it is mostly circuits and
passes, with little vertical flying. Its height is also not ideal:

- **MGPS "AltRelat"** (GPS height, relative): logged about every 1 s, but
  fixes are uneven (median 1 s, 1 in 10 more than 3.5 s apart, up to
  12.7 s). A 3-second loop may get two or three points.
- **CTU "Altitude"** (1 decimal, m) looks barometric, but is logged only
  about every 15 s in flight.
- **FComp "Alt.Baro"**: label only, no values.

So the question is: **which logs on this machine have vertical
manoeuvres with height sampled often and finely enough to draw them?**

## What to do

1. **Find the JETI logs** on this machine: the emulator's `Log/` folders
   (`Log/YYYYMMDD/HH-MM-SS.log`), any TX SD-card copies, `TestMX/test/`,
   and anywhere else they turn up (`.log` or `.log.gz`, first line
   `# <model>`, then `;`-separated lines; format in
   `handoff-jafo-test-log.md`). List them all, even the unpromising ones.
   Skip duplicates (same model, date and time).

2. **For each log, report:**
   - model, date, length of the flight part (speed over 15 m/s and height
     over 10 m, as JAFO's `FlightWindow` finds it);
   - the GPS sensor, and how often it logs a position in flight (median,
     90th percentile, maximum gap);
   - **every height source** (sensor, label, unit, decimals): GPS
     altitude, relative or sea level; barometric (vario, MSpeed, MVario,
     CB, flight controllers, ECUs that log altitude); and how often each
     is logged in flight (median, 90th percentile), and its resolution
     (decimals, and whether it moves in steps, e.g. whole metres);
   - whether the GPS and the best height source agree on the shape (a
     rough check: correlation of the two over the flight, or the
     difference at their peaks).

3. **Look for vertical manoeuvres.** Signs, from the logged values:
   - a climb and descent of at least 30-50 m within about 5-15 s;
   - over it, the ground track reversing (course or GPS bearing turns
     about 180°) while the aircraft moves little sideways off the line
     of flight: a loop, Immelmann or split-S seen from the side;
   - two such loops back to back in opposite directions: a Cuban 8;
   - vertical speed (from height, or a vario value) going strongly
     positive then negative; speed falling at the top, rising at the
     bottom.
   For each one found: start and end time (ms in the log), height gain,
   duration, and how many height and GPS samples fall inside it. A rough
   name (loop, half loop up/down, Cuban 8, stall turn, unknown) helps;
   don't spend long on naming.

4. **Pick the best three or so**, preferring: several clean vertical
   manoeuvres; a height source logged at least every 0.5 s with 0.1 m (or
   finer) resolution; GPS fixes at least every second; known field (Black
   Dirt or Georgia Jets, which JAFO has maps for) a plus, not a must.
   Add each as `TestMX/test/<HH-MM-SS>.log.gz`, unchanged, as the Georgia
   Jets one was (gzip -9), unless it is already in the repo.

5. **Write the reply** (`Docs/handoff-jafo-aerobatic-logs-reply.md`):
   - a table of all logs (one row each) with the numbers from step 2;
   - for the chosen ones: the file, field (rough lat/lon), the
     manoeuvres with their times, and anything odd (bad GPS, gaps,
     resets, a height source that drifts);
   - which height source JAFO should prefer, by label, if the logs show
     a clear answer. Today JAFO uses the GPS sensor's altitude only
     (relative if the label has "rel" and "alt", or starts "Height" or
     "Höhe"; otherwise "Alt..." is sea level).

   Then commit and push on `dev`. If no log has vertical manoeuvres,
   say so; that is a useful answer too (a test flight with logging
   turned up may be the next step).

## Not needed

- No changes to SensorL, DFM-HUD or DFM-BLE.
- Don't edit or trim the logs: JAFO's tests use them as recorded.

## The JAFO design so far (for context; nothing to do here)

From the user, 2026-12-02:

- One manoeuvre per pass. Some signal (manual, e.g. a switch, or
  automatic) says a pass is starting, left to right or right to left.
- In a practice session the manoeuvre is known in advance, so the
  glasses can draw its ideal shape first, then record the actual path
  over it.
- The path is drawn as lines that stay lit on the glasses (they keep
  what is drawn without being refreshed), and the screen is cleared
  between passes.
- The view's width (left to right, in metres) and the projection
  plane's position are settings for the session, not scaled from the
  field map as the phone's side view is.
