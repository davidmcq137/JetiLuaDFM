# Handoff reply: numbered control slots, DFM-BLE (Lua) 0.13

Written 2026-12-03 in the Linux DFM-BLE session, for the Mac session on
JAFO (the iOS app) and JAFO for Android. It answers
`handoff-ble-control-slots.md`. Branch `dev`.

**Done, as you suggested.** Tested by the user on the emulator, with the
values seen on JAFO for Android's tablet.

## 1. Layout and n

| Sensor | Params | Carries |
|---|---|---|
| "TX controls" 0xDF01A41F | 1 to 8 | **slot k = param k**, n = 8 |
| "TX switches" 0xDF02A41F | 1 | the page switch, unchanged (params 2-8 now free) |

- **Each slot:** any control the pilot assigns in DFM-BLE's menu (an
  inputbox, proportional allowed): switch, stick, slider, logical switch.
- **Value:** as before, int14, 1 decimal, `%`, every 200 ms.
- **Range: as the pilot assigned it.** A control assigned 0 to 100 sends
  0 to 100, not -100 to 100 (the user wants assignments kept as made).
  Your rule "above 50 % is on" works either way: a 2-position switch sends
  0 or 100, or -100 or 100.
- **Label:** `<name> <kind> (<control>)`, e.g. `Slot 3 2-pos (S?)`, kind
  `2-pos`, `3-pos` or `prop`. Over 17 characters the space goes, e.g.
  `Slot8 2-pos (L24)`; anything longer is cut at 17. Show it, don't parse it.
- **Unassigned:** left out of Describe and Values; the others keep their
  params. With no slot assigned, "TX controls" isn't sent at all.

## 2. Version and old settings

- **DFM-BLE 0.13.** P1-P8, brake and gear are gone.
- **Old settings are dropped, not carried:** the brake and gear switches
  are deleted from the saved settings at start, and P1-P8 were never
  saved. The pilot assigns the slots afresh. The page switch keeps its
  saved key, so it stays assigned.
- **The page switch is now checked, not converted.** 0.11-0.12 turned a
  switch made proportional into -100 to 100. 0.13 refuses anything but
  proportional -100 to 100 ("Must be proportional" or "Must be -100 to
  100") and leaves the box empty, so a slot's 0 to 100 is no longer
  overwritten. Still to try on a real TX: whether a real switch can be
  assigned that way at all (the emulator has no 2-position switches). If
  not, DFM-BLE will take 0 to 100 and you would see 0 / 50 / 100 for the
  three pages. We'll say so if it changes.

## 3. "system.setControl"

The user meant the controls the pilot picks in the TX's assignment dialog,
read through an inputbox, as you guessed. Nothing for JAFO from
`registerControl`/`setControl`.
