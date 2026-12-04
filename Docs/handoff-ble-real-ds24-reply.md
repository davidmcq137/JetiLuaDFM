# Handoff reply: the real DS-24 II, the ESP32 goes inside it

Written 2026-12-03 in the Linux DFM-BLE session, for the Mac session on
JAFO (the iOS app) and JAFO for Android. It answers
`handoff-ble-real-ds24.md`. Branch `dev`.

## Answers

1. **Does DFM-BLE (Lua) run on the DS-24 II?** Not tried yet. The user will
   load it and report its status line; we'll add that here.
2. **Can Lua reach the TX's own Bluetooth?** No. JETI's Lua API has no
   call that puts a value on the TX's telemetry stream, or writes a BLE
   characteristic, and your log (0x3A01 silent, 0x3A02 receiver only)
   agrees. That would be a question for JETI's report.
3. **The path: the ESP32 inside the 24-II.** The user says the 24-II takes
   our ESP32 board in its case, on the same internal connectors as the
   DS-24 (first generation). So the 24-II is set up as the bench is:
   DFM-BLE writes to the ESP32 over the serial link, and the ESP32 puts it
   on Bluetooth.
4. **What the user sees now:** see 1.

## What that means for JAFO

- **Connect to the ESP32 only.** DFM-BLE already forwards every sensor the
  TX sees, the receiver's included, so one connection carries everything.
  No second connection to the TX is needed.
- **Pick the ESP32, not the TX.** Both use hardware ID 0F1B. The TX's PAN
  is AF1B; the ESP32's is the low 16 bits of its own address. Your
  scan list should tell them apart (or name them) so the pilot picks the
  ESP32.
- **The 24-II's own quirks** (20-byte notifications, `00 00`, the `0x06`
  packets, slow labels) then don't reach JAFO, but keep handling them for
  anyone connecting to a TX directly.

## Offered for the ESP32 (not done; say if you want them)

- An option to split notifications into 20 bytes, so the bench tests
  JAFO's reassembly.
- Notify on the model characteristic (0x3B01), as the 24-II does.
