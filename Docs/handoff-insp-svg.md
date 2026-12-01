# Handoff: panel artwork as SVG

Written 2026-11-30 in the Linux session on DFM-InsP and the website, for the
sessions working on JAFO (repo dfmBleApp). Branch `dev`, commit 6de043c. JAFO
code was read at dfmBleApp de14cf1.

## Why

JAFO draws a panel's artwork from its PNG (318 x 159, or 456 x 342 for a
DS/DC-24 II), so it blurs when the panel is drawn larger. The website now also
makes an **SVG of the same artwork**. JAFO should use it when it is there, and
the PNG when it isn't. TXs use only the PNG.

## What the website does now

- "Create app source" adds `Apps/DFM-InsP/Panels/<name>.svg` to Apps.json
  beside the .json and .png, with its SHA-1.
- **A panel may have no SVG**: if it has an uploaded background image, if it
  uses drawing the recorder can't write, or if its source predates this. The
  PNG is always there.
- Same area as the PNG: the SVG's width, height and viewBox (`0 0 w h`) are
  the PNG's size, so it maps onto the panel exactly as the PNG does.
- It is **transparent** where the PNG is. The panel's background (a colour or
  an image) must show through. A panel with no fixed artwork (GlassCockpit)
  has an SVG with nothing in it.
- It is on dev only: staging doesn't have it until dev goes to beta. JETI
  Studio on Linux installed a source with an .svg on a TX (user, 2026-11-30).

Today's JAFO is not affected: `PanelStore.panelFile` takes only .json and .png.

The recorder is `Gauges/resources/gauges/svgrec.js`; its header comment
gives the subset. template.js is unchanged, and the PNG and panel JSON are
identical with and without the recorder.

## What is in an SVG

Machine written and deliberately small. Only these elements:

| Element | Attributes |
|---|---|
| `svg` | `width height viewBox` |
| `path` | `d`; `fill`, or `fill="none" stroke stroke-width` and `stroke-miterlimit="10"` (or `stroke-linejoin`, round or bevel) |
| `rect` | `x y width height fill` |
| `text` | `x y fill font-family font-size font-weight text-anchor dominant-baseline` |
| `radialGradient`, in `defs` | `id gradientUnits="userSpaceOnUse" cx cy r`, with `stop` (`offset stop-color stop-opacity`) |

- `d` has absolute **M, L, A and Z** only. A number follows its command letter
  directly (`M316 140L310 140`). A path can have several subpaths.
- **A** is always a circle: `A r r 0 0 sweep x y`, 90 degrees or less, so
  the large-arc flag is always 0.
- Fill rule: nonzero. A fill path usually has no Z; close it when filling.
  Stroke caps are butt, joins miter with limit 10.
- Colours are `#rrggbb`, with `fill-opacity`, `stroke-opacity` or
  `stop-opacity` if not opaque. None of the 62 test panels had any.
- `fill` (or, in principle, `stroke`) may be `url(#g0)`. In the test panels
  only fills were gradients.
- Gradients have no focal point. Outside the first and last stop the end
  colours continue (pad). The first stop may be above 0: the ring gradient
  starts at 0.927.
- `text-anchor` is start, middle or end. `dominant-baseline="central"` is the
  canvas's textBaseline "middle", or "alphabetic". The text's entities are
  `&amp; &lt; &gt; &quot;`. Only the chart recorder's min and max and the
  altimeter have text: labels and values are not in the artwork.
- No transforms, groups, clips, images, styles, scripts or external links.

Across the 62 test panels: 4358 paths, 21 rects, 12 texts, 198 gradients; at
most 217 drawn elements and 30 KB in one panel.

## Gradients (decided: draw real ones)

Round gauges use two concentric radial gradients, the face and the bezel ring.
The user was asked whether to draw real gradients or flat circles and
approved **real gradients**, so the sharp version looks like the PNG.

## Suggested JAFO work

1. **Download** (`PanelStore.update`, `panelFile`): accept .svg as an
   optional third file. A panel still needs its .json and .png. Put the SVG's
   hash in `newHashes` too, so the cleanup after a download removes an SVG
   that has gone from the repository. An unreadable SVG must not fail a download.
   `delete` should also remove the .svg if there is one. The panels built
   into the app (Demo/Panels) have no SVGs; they could get some.
2. **Parse**: a small shared Swift parser of the subset above into shapes
   (no Foundation XML dependency needed, which helps on Android). **Anything
   unknown: no SVG, use the PNG.** Never draw half of one.
3. **Draw** on `PanelSurface`, so Android shares it. It has no arcs and no
   gradient:
   - arcs: flatten to lines, with a tolerance in output pixels (say 0.1),
     since the scale is known. No new operation needed.
   - gradient: one new operation, filling the current path with a concentric
     radial gradient (cx, cy, r, stops). iOS: save, clip to the path,
     `drawRadialGradient` with both extend options, restore. Android: a new
     `DisplayList.Op` **at the end of the enum** (opcodes must match Kotlin's
     PanelPainter) and a RadialGradient shader with CLAMP.
   - Check the miter limit of 10 (Android's Paint has 4) and the butt cap.
   - text: baseline from the font's ascent and descent for "central".
4. **Rasterize, don't redraw.** `PanelCanvas` redraws 10 times a second, so
   keep the artwork as a bitmap at screen pixels (size x display scale), with
   alpha, as `PanelArtwork` does for the PNG. Key its cache by file, date and
   pixel size, and bound it: one per panel and size in use.
   **While the divider is dragged (`frozen`), stretch the bitmap there is.
   Make a new one at the end of the drag**, ideally off the main thread, and
   show the old one until it is ready. Thumbnails can keep using the PNG.

The user wants the panel sharp as the center bar is dragged, so check whether
redrawing during the drag is fast enough on a phone; if so, do that.

## Samples and checks

`Docs/insp-svg-samples/` has four panels, each .svg with the PNG installed
on the Linux machine: TurbineL (456 x 342, round gauges), Concentric
and PreFlightCBox (318 x 159, the latter the largest of the four), and
ChartRecorder (text). Rendered by Chrome at 1x, these differ clearly (a
channel by more than 32 of 255) from the PNGs on 0.22 %, 0.06 %, 0.09 % and
0.36 % of pixels respectively. The PNGs come from an earlier website
(the 318 ones from 2023), so not all of that is the SVG.

Worth testing in JAFO: each sample at 1x against its PNG; an unknown element
or a truncated file falls back to the PNG; a panel without an SVG; the
background showing through; download, update and delete with and without
an SVG.

## Not tested

- JAFO itself: nothing has read one of these yet.
- The other App Manager platforms (Windows, Mac).
- An SVG with partly transparent colours or gradient stops.
