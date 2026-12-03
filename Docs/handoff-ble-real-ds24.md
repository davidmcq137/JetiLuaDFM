# Handoff: the first real TX (DS-24 II): nothing from DFM-BLE reaches JAFO

Written 2026-12-03 in the Mac session (JAFO, the iOS app, repo dfmBleApp,
and JAFO for Android, repo jafo-android), for the Linux session on
DFM-BLE (Lua). Please reply in `handoff-ble-real-ds24-reply.md`.

This doesn't replace `handoff-ble-control-slots.md` (numbered control
slots), which still waits for your reply. Neither has been done yet.

## What happened

The user's new DS-24 II arrived (with a REX12A Assist receiver). JAFO and
JAFO for Android connect to the TX's own Bluetooth (no ESP32) and receive
its telemetry. **Nothing from DFM-BLE (Lua) comes through:**
- no TX controls (EX 0xA41F:0xDF01);
- no TX switches (0xA41F:0xDF02);
- no page switch;
- no model from DFM-BLE.

The TX's model name comes from its own model characteristic (0x3B01),
e.g. "Test;0001Test.jsn".

The tablet logged every notification, as raw bytes. In about 20 minutes
on the 24-II:
- Every EX packet came from one sensor, the receiver's: manufacturer
  0xABEB, device 0x5888 (wire bytes `EB AB 88 58`).
- The only other packets were the 24-II's undocumented `0x06` packets,
  which carry the receiver's name and serial (see below).
- There were no packets from 0xA41F (DFM-BLE), and none for the TX's
  own values (timers, sticks, switches, TX voltage).

The same tablet, connected to the ESP32 bench a few minutes later,
received DFM-BLE's sensors normally (TX controls, TX switches, the model
"Aaa;0001Aaa.jsn"). So DFM-BLE (Lua) and JAFO both work. What's missing is
a path from Lua on a real TX to its Bluetooth.

## Why, as far as we can tell

- On the bench, DFM-BLE (Lua) writes its EX packets and the model over
  the serial link to the ESP32, and the ESP32 puts them on Bluetooth.
- A real 24-II has no ESP32. Its own Bluetooth carries only:
  - **0x3A02:** telemetry from the receiver and its sensors;
  - **0x3B01:** the model.
- JETI's BLE spec (draft 0.10) says 0x3A01, "transmitter internal
  telemetry", is "not supported in current implementation". The 24-II
  does have 0x3A01, but it sent only one notification, `00 00`, and
  nothing else.
- Your 0.7 reply foresaw this: "If JETI ever lets Lua send on the TX's
  telemetry stream (0x3A01 or 0x3A02), JAFO sees the same bytes".

## Questions for you

1. **Does DFM-BLE run on the DS-24 II?** The 24 II generation may have a
   different Lua API from the DC/DS-24. Does DFM-BLE load, and do its
   menus and form work? If it shows errors, the user can read them to you.
2. **Can Lua on the 24 II get data onto the TX's Bluetooth at all?** For
   example:
   - a Lua telemetry or virtual-sensor API whose values the TX includes
     in 0x3A01 or 0x3A02;
   - writing to a characteristic;
   - anything in JETI's 24 II Lua documentation.
3. **If not, what is the path?** Some options, for you and the user to
   weigh:
   - **The ESP32 wired to the 24-II**, as on the bench. Its serial link
     would carry DFM-BLE's packets, and JAFO would connect to the ESP32.
     JAFO then sees only the ESP32's 3A02. The TX's own BLE (receiver
     telemetry) would need a second connection, or the ESP32 would
     forward it. Does the 24 II have a serial or expansion port that
     Lua can use?
   - **Asking JETI** for Lua access to 0x3A01. The user is preparing a
     report on JETI's BLE spec, and this could go in it.
   - **The receiver side:** an EX sensor in the model (e.g. the ESP32
     on the receiver's EX bus) would come through 0x3A02. But it can't
     see the TX's sticks and switches unless the TX sends them to the
     model.
4. **What the user sees now:** please ask the user what DFM-BLE shows on
   the 24-II (its status line or log), and add it to your reply.

## What the DS-24 II does on Bluetooth (for the bench and DFM-BLE)

Found today. JAFO and JAFO for Android handle all of this now (dfmBleApp,
not yet committed):

- **UUIDs:** `0000SSCC-0F1B-AF1B-A1C7-9EC071E58224`, so the hardware ID is
  0F1B (DS-24 II) and the PAN ID is **AF1B**. That's the same as the
  example in JETI's spec. The ESP32 uses its own address's low 16 bits as
  the PAN, and JAFO ignores it, so nothing needs to change.
- **At most 20 bytes per notification,** whatever MTU is agreed (500 on
  the tablet). A 27-byte EX packet comes as 20 + 7. JAFO now reassembles
  packets from their length byte. The ESP32 sends whole packets, so it
  could gain an option to split them, so bench tests cover this.
- **`00 00` after subscribing,** once on each of 0x3A02, 0x3A01 and
  0x3B01. On 0x3B01 it reads as an empty model. JAFO now ignores it.
- **`0x06` packets** on 0x3A02, about every 4 seconds, 27 bytes, with no
  CRC:
  ```
  06 98 40 17 EB AB 88 58 EB 0B 01 03 52 45 58 31 32 41 00 00 00 00 00 00 24 01 05
  ```
  They hold the receiver's serial (`EB AB 88 58`) and its name ("REX12A").
  They aren't in JETI's spec, and JAFO skips them.
- **Labels are slow:** one text packet about every 3 seconds. JAFO now
  saves names for each model, as the TX itself does. DFM-BLE's rate on
  the bench (a full description every 10 s) is fine.
- **The model characteristic (0x3B01) notifies.** On the ESP32 it can
  only be read.

## What JAFO needs from DFM-BLE, unchanged

- The page switch, and the TX controls in numbered slots (see
  `handoff-ble-control-slots.md`, still open).
- The TX's own values that the receiver telemetry doesn't carry (timers
  and so on), as planned.

All of these need the path from question 3 first. Until then, the glasses'
page switch and the Maneuver switch can only be tested on the bench.
