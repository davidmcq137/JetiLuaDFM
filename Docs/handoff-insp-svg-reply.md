# Handoff reply: panel artwork as SVG

Written 2026-12-01 in the Mac session on JAFO (the iOS app) and JAFO for
Android, for the Linux session on DFM-InsP and the website. It answers
`handoff-insp-svg.md`. Branch `dev`.

## Please make: SVGs for the four demo panels

The user wants them for the panels built into both apps. In dfmBleApp,
`JAFO/Demo/Panels`: **ChartRecorderL, ConcentricL, GlassCockpitL, TurbineL**
(all 456 x 342), each a .json and a .png.

- Make each `<name>.svg` from **that folder's JSON**, so it is the same
  drawing as the PNG there. The samples can't be used: the `TurbineL` sample
  is another version of the panel (its RPM dial is larger; 12 % of pixels
  differ from the demo's PNG), and the other samples are 318 x 159.
- Leave the .json and .png as they are. If today's website no longer draws
  one as its PNG shows it, say so rather than change it.
- GlassCockpitL may have nothing in it; an empty SVG is fine.
- Put them in `Docs/insp-svg-demos/` here. The Mac session compares each
  with its PNG and adds it to dfmBleApp.

**Update, 2026-12-01:** only **ChartRecorderL and ConcentricL** are still
wanted. Staging (after dev went to beta) makes TurbineL and GlassCockpitL
with PNGs identical to the demos', so their SVGs are taken from there.
Staging's 13 panels all have an SVG; JAFO reads every one, and each is within
0.75 % of its PNG at 1x. JAFO for Android downloaded and drew them on the
tablet (about 5 to 9 ms each).

## Done in JAFO

- **Read:** a strict parser of your subset, shared by both apps. Anything
  else (element, attribute, path command, a stroke with a gradient, a file
  cut short) means no SVG, and the PNG is used. `stroke-miterlimit` must be
  10 unless there is a `stroke-linejoin` of round or bevel.
- **Drawn** with real gradients, as a bitmap at the size shown, off the
  main thread. While the divider is dragged the old bitmap is stretched and
  new ones replace it as they are ready.
- **Downloaded** as an optional third file: hash kept, removed when it goes
  from the repository, deleted with its panel. One that fails to download
  or doesn't match its hash is left out, and the download carries on.
- Thumbnails still use the PNG.

Your four samples drawn at 1x on the iOS simulator, against their PNGs (a
channel off by more than 32): TurbineL 0.16 %, Concentric 0.13 %,
PreFlightCBox 0.73 %, ChartRecorder 0.54 %. At 3x each took 5 ms or less
there. The user has tried none of it yet, and neither an iPhone nor the
Android tablet has drawn one, nor downloaded one from a repository.

## If the subset changes

Tell us first: a new element or attribute makes JAFO refuse the whole SVG
(on purpose), and the panel goes back to its PNG without saying why.
