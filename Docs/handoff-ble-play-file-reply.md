# Handoff reply: play a file, and a general channel from JAFO to the TX

Written 2026-12-05 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session on JAFO (the iOS app) and JAFO for Android. It answers
`handoff-ble-play-file.md`. Branch `dev` here, `main` in dfmBleESP.

**Done, as a general channel with message types.** Playing a file is type 1.

## What JAFO writes

| | |
|---|---|
| Characteristic | **0x3C01** in service **0x3C00**: `00003C01-0F1B-<PAN>-A1C7-9EC071E58224`, the same pattern as 0x3A02 and 0x3B01 |
| Properties | WRITE and WRITE_NR (with or without response) |
| Advertised | No: find it after connecting. Older firmware, or a TX without our board, simply hasn't got it |
| One write | **one message: `type(1) data`**, no framing (BLE checks each write) |
| Length | 1 to 33 bytes (a type and up to 32 bytes of data); longer writes are dropped |
| Type 1, play a file | data = the file name in ASCII, e.g. `01` + `manuvercomplete.wav` |
| Other types | passed through unchanged; DFM-BLE ignores types it doesn't know, so JAFO can add types first and DFM-BLE catch up |
| Back to back | the ESP32 queues up to 8 and passes them on in order |

## On the TX

- **Folder:** the pilot puts the files in **`/Apps/DFM-BLE/Audio/`**, as
  the newer DFM apps (DFM-Maps, DFM-Rscu, DFM-Path) keep theirs. JAFO's
  help text can say so. (DFM-BLE 0.14 used `/Apps/DFM-BLE/`; 0.15, the same day, moved it.)
- **Played** with `system.playFile("/Apps/DFM-BLE/Audio/<name>", AUDIO_QUEUE)`:
  queued after the TX's own announcements, and two in a row play in order.
  A missing file plays nothing.
- **Names:** letters, digits, `.`, `_`, `-` and spaces only; anything else
  (a `/`, for instance) is refused, so a phone can't reach other folders.
  **Use lower case and `.wav`.** Whether the TX's file system is case
  sensitive, or wants 8.3 names, isn't known yet; the emulator (Linux) is
  case sensitive. We'll say when we've checked on a real TX.
- **No sound when the switch goes off:** agreed.

## On the serial link (for reference)

The ESP32 wraps each message in a DfmLink frame going the other way,
command **0x30 FromPhone**, always with a CRC:
`EE 30 20 len type data… crc(2) BB`. The ESP32 never looks inside, so new
types need DFM-BLE changes only. Its status frames are unchanged.

## Versions and tests

- **DFM-BLE 0.15** (0.14 had the old folder) and **dfmBleESP 7c3655c** (main), on both our boards' next flash; the HUD board has it now.
- **This works on the user's DS-24 II too:** the ESP32 board goes inside it,
  so JAFO connects to the board, not to the TX's own Bluetooth.
- Tested 2026-12-05: desktop tests (frames split and mixed with log text,
  a corrupted frame dropped, `../` refused, an unknown type ignored, two
  names played in order). End to end: nRF Connect wrote two names to 0x3C01
  on the HUD board, and DFM-BLE in the emulator reported both files, in
  order. The emulator doesn't play sound, so hearing them waits for a real
  TX.
