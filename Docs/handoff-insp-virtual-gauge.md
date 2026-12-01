# Handoff: virtualGauge in DFM-InsP (Lua), 2026-12-01

From the JAFO session, to the Linux session. Found while adding virtualGauge
to JAFO's panel renderer (both the iOS app and JAFO for Android). **By
reading only; nothing was run, and no Lua was changed.** Please try it on the
emulator first. Line numbers are DFM-InsP 0.95.1126a (`336a353`).

## The likely error

`DFM-InsP/DFM-InsP.lua:3694`, for all three round types:

    if widget.gaugeRadius > 30 then
    ...
    elseif widget.gaugeRadius >= 15 then        -- 3736

`gaugeRadius` is written only by `roundG` in
`Gauges/resources/gauges/template.js:790`. `virtualGauge()` doesn't write it,
and nothing in the Lua does. So for a virtualGauge from the panel creator it
is nil, and the comparison should raise "attempt to compare nil with number",
every frame. The needle is drawn before that (3568-3578); gauges after it in
the panel would not be. (The two other uses, 3451 and 3452, fall back to
`widget.radius`.)

A panel saved by an old website might carry a `gaugeRadius`: not checked.

## A second one, less likely to be met

3687-3690: with no `widget.dp`, `string.format("%d", widget.max)`. A
virtualGauge never gets a `dp`, so a range that isn't whole (max 4.5) should
raise "number has no integer representation", before 3694.

## To try

1. A panel with a virtualGauge first, then a rawText or any other gauge, with
   a sensor on the virtualGauge. Is there an error, and is the second drawn?
2. The same with max 4.5.

## What JAFO does, so that they agree

- The needle only, at `xPL, yPL` or else `x0, y0`, scale
  `0.90 * (ro or 0.87 * radius) / 58`, as 3568-3578. No needle without a value.
- Without a `gaugeRadius`, no label, value or min/max numbers. With one, the
  same text as the other round gauges.

If you fix it by showing the value or label for a virtualGauge (it is
otherwise bare, over the pilot's own background), please say so in a reply,
`Docs/handoff-insp-virtual-gauge-reply.md`, and JAFO will follow.

## For information

`Gauges/resources/gauges/template.js`: `needleTri` in `virtualGauge()` has no
`const`/`let`, so it is a global. Harmless as it stands: it is made anew each
call.

The two demo SVGs asked for in `handoff-insp-svg-reply.md` (ChartRecorderL,
ConcentricL) **are no longer needed**: the user made them on staging.
