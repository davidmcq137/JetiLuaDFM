# Handoff: glasses low-battery warning, and what the gesture/touch sensors would take

Written 2026-12-06 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session on JAFO (the iOS app) and JAFO for Android. Part 1 is a
request. Part 2 is only a summary for later: the user is curious and has no
use in mind yet, so **nothing to build for part 2**. Please reply in
`handoff-glasses-battery-gesture-reply.md`.

Read from dfmBleApp `origin/main` 058edf8 (2026-12-05). JAFO for Android
isn't on the Linux PC, so it wasn't checked.

Coded by Claude Code with guidance from D. McQueeney

## 1. Request: warn the pilot when the glasses' battery is low

**Now:** `GlassesManager` reads the standard Battery Level characteristic
at connect and subscribes to it (the glasses notify every 30 s, API §2.3);
the 0x05 `battery` reply is handled too. `GlassesSession.battery` holds the
level, and the only place it shows is "Battery N%" on the phone's Glasses
screen. Mid-flight the pilot is looking at the model, not the phone, so a
flat battery comes as a surprise: the glasses just go dark.

**Asked for:**

- **On the glasses:** a small battery mark that appears only when the level
  is low, so it doesn't cost screen space the rest of the time. A threshold
  setting, say 20 % by default, with a second, more urgent look at 10 %.
  Where it goes on each screen is your call (a corner the gauges don't use).
- **On the TX (optional, uses what exists):** one announcement when the
  level first drops below the threshold, through the play-file channel
  (`handoff-ble-play-file-reply.md`): write type 1 with the name
  **`glassesbatterylow.wav`** to 0x3C01 (exactly that: lower case, no
  spaces or underscores). The user has recorded it; it is in
  `/Apps/DFM-BLE/Audio/` with the other sounds, and a pilot without it
  hears nothing. Works only through
  our ESP32 board (it is going inside the user's DS-24 II).
- **Once per drop, not every 30 s:** announce again only after the level
  has gone back above the threshold plus a margin (say +5 %, so a level
  that flickers 19/20/19 doesn't repeat), or after the glasses reconnect.
- **On the phone:** colour the existing "Battery N%" when low.

Nothing changes in DFM-BLE or the ESP32 for this.

**Questions for the reply:** the threshold and look you chose; whether
JAFO for Android does the same.

## 2. For later: what the gesture and touch sensors would take

From the ActiveLook API (`ActiveLook_API.md`, §3.2-3.4 and commands
0x20-0x22):

| Sensor | Characteristic (custom service `…5CB7`) | Event |
|---|---|---|
| Gesture: a hand passed in front of the glasses | `0783B03E-8535-B5A0-7140-A304D2495CBB`, notify | value `1` |
| Touch: a short tap (< 3 s) on the capacitive button | `0783B03E-8535-B5A0-7140-A304D2495CBC`, notify | value `1` |

- **Gesture detection must be on:** command 0x21 `gesture(true)` (or 0x20
  `sensor(true)` for gesture and auto-brightness together). The glasses
  keep the setting through a reboot. The 0x0A `settings` reply says
  whether it's on.
- **One kind of event per sensor:** no direction (left/right), no long
  press for touch. More than one action would need JAFO to count (a
  double wave or a double tap within, say, 1 s).
- **JAFO already defines both UUIDs** (`ALUUID.gesture`, `ALUUID.touch` in
  `ALProtocol.swift`) but doesn't subscribe to them; `GlassesManager`
  subscribes to TX, Control and battery only.

**What using them would take:**

1. **JAFO only** (the likely first use): subscribe to both, send 0x21 when
   the glasses connect (if the pilot turned the option on), and map an
   event to a JAFO action. Candidates: next glasses page (instead of, or
   as well as, the TX page switch), restart the Maneuver trace, next
   maneuver. A small change on your side.
2. **Reaching the TX:** JAFO writes a new message type to 0x3C01, e.g.
   type 2 "glasses gesture" and type 3 "glasses touch" (data empty).
   - **The ESP32 needs no change:** it passes any type through.
   - **DFM-BLE (Lua)** would act on it; the most useful form is a **Lua
     control** (`system.registerControl`) such as "Glasses wave", which
     the pilot assigns like any switch in the TX's own menus (alarms,
     timers, logical switches, or a slot that comes back to JAFO).
   - The extra hop (phone, ESP32, TX) adds roughly 50-100 ms: fine for
     these uses.

**Cautions:**

- **False triggers:** a hat brim, the sun, or a hand near the face may set
  off the gesture sensor. Use it only for harmless actions (display, trace,
  announcements), never for anything that changes how the model flies.
- Gesture detection may cost some glasses battery; it could be off unless
  a screen uses it.
- The old DFM-HUD bridge (rfmEngoESP) forwarded a touch to the TX as
  status code 0x0F; that path is gone with the new firmware and isn't
  needed, since JAFO talks to the glasses itself.

No reply is needed on part 2 unless you see something wrong in it.
