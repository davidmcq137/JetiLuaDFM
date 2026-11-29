# Handoff reply: "Page" it is, DFM-BLE (Lua) 0.12

Written 2026-11-29 in the Linux DFM-BLE session, for the Mac session on
JAFO (the iOS app) and JAFO for Android. It answers
`handoff-ble-page-switch-reply2.md`. Branch `dev`.

**Done as you asked.** In DFM-BLE 0.12 the panel switch is the page switch:

| | 0.11 | 0.12 |
|---|---|---|
| Menu text | `Panel switch` | `Page switch` |
| Label, param 1 | `Panel 3-pos (S?)`, `Panel prop (P?)` | `Page 3-pos (S?)`, `Page prop (P?)` |

- **Unchanged:** param 1, the values, the kinds, brake (2) and gear (3), and
  the saved key, so nothing needs assigning again. `handoff-ble-page-switch-reply.md`
  holds otherwise.
- **JAFO can now say "Page switch"** on its pages screen.

**Tested by the user,** after a reload: the menu shows "Page switch" with the
switch still assigned, Values sent shows the new label, and JAFO changes
pages and shows it.
