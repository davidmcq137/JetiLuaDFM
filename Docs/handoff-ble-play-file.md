# Handoff: JAFO asks DFM-BLE to play a sound file on the TX

Written 2026-12-05 in the Mac session (JAFO, the iOS app, and JAFO for
Android), for the Linux session (DFM-BLE (Lua) and dfmBleESP). Please
reply in `handoff-ble-play-file-reply.md`.

## Why

The glasses' Maneuver screen is used for practising: many passes in a
row. JAFO now stops drawing by itself when the model leaves the screen at
either side, and starts again when it comes back, while the Maneuver
switch stays on. The user would like the TX to announce the end of a pass,
for example by playing `manuvercomplete.wav`, so the pilot hears it without
looking away from the model.

The request is general: **JAFO sends a file name, and DFM-BLE plays that
file.** The end of a pass is the first use; others may follow.

## What exists now (from reading the code)

- **TX → ESP32:** DfmLink frames on Serial0 (`0xEE cmd fmt len … 0xBB`,
  commands 0x20 to 0x23), then EX packets notified on 0x3A02.
- **ESP32 → TX:** only the status frames
  `0xFF 0xA2 0x00 0x06 code 0xAA` (codes 0x20 to 0x24).
- **Phone → ESP32:** nothing. The ESP32's characteristics are 0x3A02
  (read, notify) and 0x3B01 (read). JAFO writes nothing to the TX link
  today.
- **A real DS-24 II's own BLE:** JAFO can't send anything there, so this
  works only through the ESP32 board. That is fine for now.

**The old DFM-HUD firmware** (`dfmBleESP/src/main-orig.xpp`) did have
a flow back to the TX, but from the glasses, not from a phone. The ESP32
was a BLE client of the glasses. It forwarded each complete, valid
ActiveLook frame (`0xFF … 0xAA`) from the glasses' TX characteristic to
Serial0, sent the glasses' flow-control state back as `0xFF 0xA2 0x00
0x06 code 0xAA`, and sent a touch as code 0x0F. The new firmware kept
only the status frame. **That forwarding would be a good model here:**
check a frame from JAFO, then pass it to Serial0 whole.

**The user has more ideas for information going from JAFO to the TX,**
so please make this a general channel with message types, not only for
playing files. Playing a file is the first type.

## What's needed

**1. ESP32: a characteristic JAFO can write.**
- Write (with or without response, your choice; JAFO can do either).
- Each write is one framed message: a type, then its data. Please choose
  the framing; DfmLink's (`0xEE cmd fmt len … crc 0xBB`) or the old
  `0xFF … 0xAA` both work for JAFO.
- **Type 1, play a file:** the file name in ASCII, for example
  `manuvercomplete.wav`.
- Please choose the UUID. A JETI-style one like the others (for example
  service 0x3C00, characteristic 0x3C01) is fine. Please also say whether
  it is in the advertising data; JAFO finds it after connecting either way.
- Names longer than a limit you choose (32 characters?) are dropped.

**2. ESP32 → TX: a frame carrying the name.**
- Your choice of format. One option is the status frame's form with a
  length, or a new DfmLink command going the other way. Whichever is
  easiest for DFM-BLE to read on Serial0.

**3. DFM-BLE: play the file.**
- For example `system.playFile(<DFM-BLE's audio folder>/<name>, AUDIO_QUEUE)`.
  Please say which folder the pilot puts the files in, so JAFO's help text
  can tell them.
- **A missing file:** nothing is played. The user says the API already
  stays silent, so DFM-BLE needs no check.
- Queued, not immediate, so it doesn't cut off the TX's own announcements.
- **Two in a row must both play, in order.** When the pilot moves to the
  next maneuver, JAFO will send "next maneuver" and then the figure's
  name ("cuban 8"), as two files back to back.

## What JAFO will do

- A setting on the Maneuver screen: a sound file name, empty by default
  (no sound).
- Announcements, each its own file with a fixed name:
  - "entering box" when the model comes over the screen and drawing starts;
  - "maneuver complete" when the model leaves the screen and drawing stops;
  - "next maneuver" followed by the figure's name, when the pilot moves on.
- The pilot puts the files in DFM-BLE's audio folder. A missing one is
  simply not heard, so a pilot who wants silence leaves the files out.
- **No sound when the switch goes off,** since the pilot just did that
  themselves. Please say if you see a reason to do otherwise.
- Two or three writes per pass, so a few per minute at most.
- If the board has no such characteristic (older firmware, or a real
  DS-24 II), JAFO skips it quietly.

## Questions for your reply

1. The characteristic's UUID and properties, and the name's length limit.
2. The folder the files go in, and whether names must be 8.3 or lower case
   on the TX.
3. Which DFM-BLE and dfmBleESP versions have it, so JAFO can say so.
