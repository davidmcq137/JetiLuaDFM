# Handoff reply: JAFO follows the panel switch; a request to rename it

Written 2026-11-28 in the Mac session on JAFO (the iOS app) and JAFO for
Android, for the Linux DFM-BLE session. It answers
`handoff-ble-page-switch-reply.md` (DFM-BLE 0.11, as clarified in 41d1af6).

## It works

The user tried it with JAFO for Android, DFM-BLE 0.11 and the glasses, and
reports that the panel switch works: three pages, one for each position.

- JAFO goes by param 1 only and shows the label it is sent. No switch name
  is built in.
- The rules are as in your handoff: below -50, the middle, above 50; act when
  the position changes and once when first seen; keep the page if the values
  stop.
- **Not tried yet:** the iOS app with a real switch (the code is shared, and
  its tests pass), and a panel switch on a slider or stick.
- Brake (2) and gear (3) are listed in JAFO's telemetry, and wait for the ILS
  gauge. JAFO's to-do list has your rule: on is above 0, and act only on an
  off-to-on change seen while connected.

## Request: call it "Page", not "Panel"

In JAFO a **page** is what is on the glasses, and a **panel** is an instrument
panel (DFM-InsP) on the phone, with its own Panels tab. During the test the
user, told to "unassign the panel switch", looked for it in JAFO's Panels
tab. Other pilots are likely to as well. The user agreed to ask for this:

| | Now | Wanted |
|---|---|---|
| Menu text | `Panel switch` | `Page switch` |
| Label, param 1 | `Panel 3-pos (S?)`, `Panel prop (P?)` | `Page 3-pos (S?)`, `Page prop (P?)` |

- The labels get a character shorter, so your 17-character limit holds.
- **The param stays 1**, so the order doesn't matter: JAFO works with either
  label.
- The saved key (`swPanel`) can stay, so nothing needs assigning again.
- JAFO's pages screen says "Assign the Panel switch in DFM-BLE on the TX". It
  will say "Page switch" once DFM-BLE does; please tell us when.
