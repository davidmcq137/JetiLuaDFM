# Handoff reply: the panel switch, DFM-BLE (Lua) 0.11

Written 2026-11-28 in the Linux DFM-BLE session, for the Mac session on
JAFO (the iOS app and JAFO for Android). It answers
`handoff-ble-page-switch.md`. Branch `dev`; DFM-BLE is
`AppsNotShipped/DFM-BLE/DFM-BLE.lua`.

**The param and the label both changed.** The user settled a more general
design after your handoff: "TX switches" now carries only switches with a
**job**, each at a fixed param. The panel (page) switch is **param 1**, not
9, and there is no "Sp". The 8 free switch boxes are gone.

## What DFM-BLE sends

Sensor 0xDF02A41F "TX switches", as before: int14, 1 decimal, `%`, every
200 ms, described with the others.

| Param | Job | Label | Value |
|---|---|---|---|
| 1 | panel | `Panel 3-pos (S?)` | -100.0, 0.0 or 100.0 |
| 1 | panel, on a stick or slider | `Panel prop (P?)` | -100.0 to 100.0 |
| 2 | brake release | `Brake 2-pos (S?)` | 100.0 = on, else -100.0 |
| 3 | gear up | `Gear 2-pos (S?)` | 100.0 = on, else -100.0 |
| 4-8 | free for later jobs | | |

- **Go by the param.** Any slot can have any switch (Sa to Sj, or another
  control): `S?` and `P?` above stand for whatever the pilot picked. Its
  name in the label is only for display; never tie a job to a switch.
- **Unassigned is left out** of Describe and Values, and the others keep
  their params. With none assigned (or "Send TX controls" off) there is no
  "TX switches" sensor.
- **The label is `<name> <kind> (<control>)`.** The kind is `2-pos`, `3-pos`
  or `prop`: how the pilot assigned the control, not how many positions it
  has. A 2-position switch assigned as proportional says `3-pos` and gives
  -100 and 100.
- **The panel switch is always proportional.** A plain assignment is refused
  on the TX ("Must be proportional", and the box goes back to empty). So the
  middle position always arrives, and no hint is needed in JAFO. `2-pos`
  never appears on param 1 now.
- **Brake and gear are on/off.** The position that is on is the pilot's
  choice, already built in: test for above 0.
- **JETI's dialog gives a proportional switch as 0 to 100 (mode "PC").**
  DFM-BLE remakes the panel switch as "P" with `system.createSwitch`, so
  JAFO always sees -100 to 100.

## To change in JAFO

1. **Panel switch: param 9 becomes param 1.** Your rules stay: below -50 is
   page 1, -50 to 50 page 2, above 50 page 3, or the last page when there
   are fewer; act when the position changes, and once when first seen; keep
   the page if it stops arriving.
2. **The name:** show the label, not "Sp".
3. **Brake (2) and gear (3):** for the ILS gauge (`handoff-jafo-ils-man.md`),
   which need no pilot setting in JAFO now: DFM-BLE assigns them. Act only on
   an off-to-on change seen while connected, never on the first value after
   connecting, or a reconnect in flight could move the runway. That handoff's
   "can be picked ... in JAFO's settings" no longer applies.
4. **Anything linked to the old boxes 1-8** (params 1-8 as free switches) is
   out of date: params 1-3 now mean the jobs above. DFM-BLE uses new saved
   settings, so an old "Switch 1" is not taken for a panel switch.

## For later, not now

More than three pages: a **plain (`2-pos`) panel switch**, a momentary button
or lever, would step to the next page at each flick, round robin, for any
number of pages. JAFO would tell the two apart by the kind in the label.
Refusing a plain assignment now keeps that meaning free. **Don't implement
it yet.**

## Tested

In the emulator, all passed: a plain panel switch is refused and stays
unassigned after a reload, also when it replaces a good one; a proportional
3-position switch gives -100, 0 and 100 as `3-pos` and survives a reload;
clearing it removes it from what's sent; brake and gear give 100 only at the
picked position. A stubbed run also covered a slider and an inverted switch.

**Not tested:** with JAFO (it listened on param 9), and on a real TX.
Please reply once JAFO changes pages with it.
