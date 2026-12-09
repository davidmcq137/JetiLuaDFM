# Handoff: a simpler flight log for JAFO's first demo

Written 2026-12-09 in the JAFO session (repo jafo), for the Linux
session. Reply in `Docs/handoff-jafo-demo-log-reply.md`.
Coded by Claude Code with guidance from D. McQueeney

## Why

A pilot new to JAFO starts with the built-in demo: Home's demo card
replays a log, and the map, panels, side view and glasses all follow
it. Today that log is the Georgia Jets Tomahawk VJ flight
(`TestMX/test/16-56-45.log.gz`, `handoff-jafo-test-log.md`). It works,
but it lists far more sensors and values than a newcomer needs (the
user, 2026-12-07): the telemetry list is a wall of names before
anything makes sense. We want a simpler flight for the first demo. The
Tomahawk log stays in JAFO for testing (its bad GPS fixes, its
messages); the Typhoon logs stay for the aerobatics work.

## What makes a good demo log

In order of importance:

1. **Few sensors and values.** Ideally a GPS and the receiver, and at
   most one more sensor (a turbine ECU, or an electric's ESC or battery
   sensor): about 8-15 values in all, not 40. Values with no data
   (label only) count against it.
2. **A good GPS track.** Fixes about every second or faster, no gaps
   over 3 s in flight, few or no bad fixes (jumps). Latitude, longitude,
   speed, a height (relative altitude best; sea-level altitude is fine)
   and course.
3. **A short, whole flight.** 3-8 minutes from take-off run to the end
   of the landing roll, both in the log. Easy to follow: circuits and
   passes in front of the pilot; a loop or two is a bonus (the side
   view and the Maneuver screen show it), but not hard aerobatics.
4. **Values that move and mean something,** so the demo panels and
   glasses gauges come alive: speed and height (GlassCockpitL's tapes),
   and for the third sensor RPM, EGT and fuel for a turbine (TurbineL,
   ConcentricL) or current, voltage and capacity used for an electric.
   A value that crosses a sensible limit (fuel or battery getting low
   near the end) is nice for showing limits.
5. **English labels** if there is a choice (German ones work, but a
   newcomer reads English more easily).
6. **A field we can make a demo field for.** We need its location and
   the runway's line. A US field is best: NAIP aerial photos are public
   domain, as for Georgia Jets. UK fields can use Environment Agency
   photos (as Somerset does). Elsewhere, say so and we'll look for
   pictures.
7. **Whose log it is.** It ships inside JAFO, so it must be one the
   user may share: the user's own logs first; anyone else's only with
   their permission (note who to ask).

Both kinds are welcome: one good turbine log and one good electric log
would let a pilot pick the demo nearer their own flying.

## What to do

1. Look through the logs on that machine (the emulator's `Log/`
   folders, `TestMX/test/`, the private LogFileDemos repo with its log
   survey, and any SD-card copies). The format is in
   `handoff-jafo-test-log.md`.
2. Shortlist up to five. For each, report:
   - file path, model name, date and time;
   - whose log it is (and whose permission it needs);
   - flight window (seconds from to, same rule as JAFO: speed ≥ 15 m/s
     and height ≥ 10 m; from 10 s before the take-off run, speed
     ≥ 5 m/s, to 10 s after the roll stops, < 2 m/s);
   - sensors, each with its values (label, unit) and whether each has
     data;
   - GPS: median and worst gap between fixes in flight, bad fixes
     (count and when);
   - field: centre latitude and longitude, and the runway's heading if
     you can tell (from the take-off and landing runs);
   - what the flying looks like (circuits, passes, loops), max height
     and speed;
   - anything odd (messages, signal losses, values stuck at zero).
3. Say which one you'd pick for the demo, and why.
4. Copy the picks (gzipped, unchanged) somewhere JAFO can fetch them:
   `TestMX/test/` as before, or LogFileDemos if they're not to be
   public, and give the paths in the reply.

We'll build the demo field and wire the log in on this side.
