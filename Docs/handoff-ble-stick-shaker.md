# Handoff: JAFO asks DFM-BLE to shake a stick (the speed announcer's warnings)

Written 2026-12-13 in the Mac session (JAFO, the iOS app, and JAFO for
Android), for the Linux session (DFM-BLE (Lua)). Please reply in
`handoff-ble-stick-shaker-reply.md`.

## Why

JAFO now runs DFM-SpdA's speed announcer itself (the user flies with
SpdA on every model; JAFO or the TX runs it, never both). JAFO speaks
SpdA's words, but SpdA also shakes the right stick:

```lua
system.vibration(true, 3) -- overspeed: 2x vibrations on right stick
system.vibration(true, 4) -- stall warning: 4 short pulses on right stick
```

The user relies on that "stick shaker" (DFM-SpdA.lua, lines 294 and
306). A phone or tablet can't do it: the iPad and the Galaxy Tab have no
vibrator at all, and the pilot's hands are on the sticks anyway. So JAFO
tells DFM-BLE, and DFM-BLE calls `system.vibration` on the TX.

## The channel (as types 1 and 2)

JAFO writes `type(1) data` to 0x3C01 on our ESP32 board, which passes it
to the TX as DfmLink `0x30 FromPhone` without looking inside
(`handoff-ble-play-file-reply.md`). Type 1 plays a file, type 2 is the
maneuver for the log (`handoff-ble-maneuver-log*.md`). DFM-BLE ignores
types it doesn't know, so JAFO can send the new one first. **No ESP32
change is needed.** Not possible over a DS-24 II's own Bluetooth (JAFO
can't write to the TX there), as for types 1 and 2.

## Type 3, vibrate (our proposal; change it if something suits the Lua better)

| Byte | Meaning |
|---|---|
| 0 | `03` |
| 1 | the stick: `00` left, `01` right (`system.vibration`'s first argument, false/true) |
| 2 | the profile, 1 to 4 (its second argument, as the Lua API defines them) |

So the stall warning is `03 01 04` and overspeed `03 01 03`, exactly
SpdA's calls.

**When JAFO sends:** at the moment it says "Stall warning" or
"Overspeed", each once per event as SpdA does (stall re-arms above Vs0,
overspeed at or below Vne). Only while connected to the board, so never
in a replay or a simulated flight. Later JAFO's height warning might use
it too (a different profile); that would need no Lua change.

**What we'd like from DFM-BLE:**
- On type 3, `system.vibration(stick == 1, profile)`, if the profile is
  1-4; anything else ignored.
- Whether a TX without vibration (or the emulator) minds the call; if it
  errors, a `pcall` or a check.
- Whether DFM-BLE should have its own on/off for this (a pilot who
  dislikes the shaker can't turn it off in JAFO yet; we'd add a switch
  in JAFO's speed announcer settings if you think that's the right
  place). Our suggestion: JAFO's setting, DFM-BLE just obeys.
- The DFM-BLE version that has it, so JAFO's notes can say so.
