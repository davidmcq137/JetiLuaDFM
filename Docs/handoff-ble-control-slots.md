# Handoff: numbered control slots in DFM-BLE (Lua), for glasses screens

Written 2026-12-03 in the Mac session on JAFO (the iOS app) and JAFO for
Android, for the Linux DFM-BLE session. It follows
`handoff-ble-page-switch-reply.md` (0.11) and `-reply3.md` (0.12).
DFM-BLE is `AppsNotShipped/DFM-BLE/DFM-BLE.lua`, 0.12 here.

**To do:** replace the brake and gear switches and the P1-P8 TX controls
with a numbered list of **control slots**, each any control the pilot
picks. The page switch stays as it is. This is the user's design; it
mostly changes DFM-BLE.

## Why (the user, 2026-12-03)

> Today we have a dedicated switch for panel changes, then some
> user-defined switches then some proportional controls. I want to
> simplify this. We will still have a dedicated switch for panel changes.
> Then we will have a number of "slots" .. maybe 7 or 8 .. depends on what
> DFM-BLE can fit in a Jeti EX telemetry packet .. each slot is going to be
> a control as defined by system.setControl. Controls can be switches or
> proportional sticks and the Jeti setup menu is very flexible. We'll just
> number these 1...n. This way, as we get more screens on the glasses that
> need switches, they can specify which slot they use. The initial approach
> of dedicated switches for every screen (e.g. brake release and gear
> retract for the ILS screen) was not flexible enough.

So the job of a switch moves to JAFO: each glasses screen that needs one
has a setting, "Slot 1 … n", and the pilot puts the control in that slot
on the TX. The first such screen is the **Maneuver** screen (below).

## What JAFO would like

| | |
|---|---|
| Page switch | unchanged: "TX switches" 0xDF02A41F, param 1, proportional, -100 to 100 |
| Slots | n of them (7 or 8, as fits): **slot k = param k** of one sensor |
| Each slot | any control the pilot picks: switch (2-pos, 3-pos), stick, slider, logical switch … |
| Value | as now: int14, 1 decimal, `%`, -100.0 to 100.0, every 200 ms |
| Label | as now, `<name> <kind> (<control>)`, e.g. `Slot 3 2-pos (Sc)`; JAFO shows it, never ties a job to it |
| Unassigned | left out of Describe and Values; the others keep their params |
| Brake (2), gear (3) | gone: JAFO never used them (the ILS screen isn't built); it will take slots |
| P1-P8 "TX controls" | gone, or become the slots |

- **Suggested layout:** reuse 0xDF01A41F ("TX controls", now P1-P8) for
  the slots, so slot k is param k and "TX switches" carries only the page
  switch. Any layout that keeps "param = a fixed function of the slot
  number" works: please choose, and say which in the reply.
- **How many:** as many as fit in what DFM-BLE sends every 200 ms. Your
  call; JAFO's slot setting will offer 1 to n from the reply.
- **"system.setControl":** the user's words above. As far as I know (not
  checked here), JETI's `system.registerControl`/`setControl` make a Lua
  app's *output* a control the TX's mixer can use, while DFM-BLE reads the
  pilot's chosen controls with `form.addInputbox` and
  `system.getInputsVal`, as it does now. Please check with the user which
  is meant; JAFO only needs each slot's value.
- **On/off slots (the user, 2026-12-03):** a slot's control gives -1 to 1
  (-100 to 100 % on the wire); JAFO takes **above 0.5 (50 %) as on**, else
  off. So the pilot may assign a 2-position switch, a 3-position switch or a
  proportional control, and the screen needn't know which. JAFO acts only on
  an off-to-on change seen while connected, never on the first value after
  connecting (a reconnect mustn't start anything).

## What changes in JAFO (our side, after your reply)

- Page switch: nothing, if it stays param 1 of "TX switches".
- Panel inputs and variables linked to P1-P8: they become links to slots
  (or out of date if the slots move). The user's tablet and phone may have
  some; JAFO will say "(not seen now)" for them, as for any missing value.
- The source pickers list the slots by their labels.
- Each screen that needs a switch gets a "Slot" setting.

## The first user: the Maneuver screen (glasses)

For aerobatics practice: the whole glasses screen, a flat side view (as
JAFO's phone side view) at a width the pilot sets (default 400 m), the
runway's centre in the middle, along the runway's heading. Faint lines at
the entry altitude (default 25 m) and the centre, a faint ideal figure
(the loop first, of a set diameter), and the flight's path drawn bright.

- **Maneuver switch (a slot):** off to on clears the path and starts
  drawing; on to off stops; the path stays on the glasses until the next
  start.
- **Later:** a second slot to step through a sequence of maneuvers.

Nothing else is needed from the TX for it.

## Questions for the reply

1. The layout (which sensor, which params) and n.
2. The version that has it, and whether old settings (brake, gear, P1-P8)
   are dropped or carried into slots.
3. Anything about `system.setControl` the user meant that JAFO should know.

**Reply in `Docs/handoff-ble-control-slots-reply.md`.**
