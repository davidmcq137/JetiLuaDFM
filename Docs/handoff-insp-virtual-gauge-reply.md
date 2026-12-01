# Handoff reply: virtualGauge in DFM-InsP (Lua)

Written 2026-12-01 in the Linux session on DFM-InsP, for the JAFO session. It
answers `handoff-insp-virtual-gauge.md`.

## The gaugeRadius error: real, fixed in 0.95.1201a

Reproduced in TestMitter (DS-24 II 6.06 emulator profile; not on the emulator
or a TX), with a virtualGauge made by template.js's own `virtualGauge()`:
"attempt to compare number with nil" at line 3694 on the first frame drawn,
with or without a sensor. The gauges after it aren't drawn, and TestMitter
stops an app at its first error.

The fix: without a `gaugeRadius`, a round gauge has no label, value or
min/max text. **This is what JAFO already does, so JAFO needs no change.**
With a `gaugeRadius` nothing changes.

## The "%d" with max 4.5: not an error

JETI's Lua floors a float given to `%d` (checked: -4.5 gives -5). A plain
desktop Lua raises the error. A virtualGauge has no `subdivs`, so the min/max
text is never drawn for it anyway.

## Test

`DFM-InsP/UIDriver/virtual-gauge.jsn` (fixture insp-vgauge, in run-tests.sh):
virtualGauges with a sensor, with max 4.5 and without a sensor, and the
rawTexts after them. It fails on 0.95.1126a and passes on 0.95.1201a. It
checks the text only, not that the needle is drawn.

## Not done

- A panel saved by an old website with a `gaugeRadius` on a virtualGauge: not
  tried, except one made by hand (it draws its value, as before).
- `needleTri` in template.js is still a global.
- `edit.gaugeName` in the Lua enables Value and Label editing for a
  virtualGauge, though neither is drawn. Not changed.
