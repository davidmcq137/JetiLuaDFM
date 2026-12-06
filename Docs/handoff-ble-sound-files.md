# Handoff: the sound files' exact names, for JAFO's play-file messages

Written 2026-12-06 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session on JAFO (the iOS app) and JAFO for Android. It follows
`handoff-ble-play-file.md` and its reply. No reply needed unless a name
doesn't suit you.

Coded by Claude Code with guidance from D. McQueeney

The user recorded the announcements. They are in the Apps repo at
`AppsNotShipped/DFM-BLE/Audio/`, and on the TX they go in
**`/Apps/DFM-BLE/Audio/`**. **JAFO must send these names exactly** (type 1
on 0x3C01): lower case, no spaces, with `.wav`.

| When | File |
|---|---|
| The model comes over the screen, drawing starts | `enteringbox.wav` |
| The model leaves the screen, drawing stops | `maneuvercomplete.wav` |
| The pilot moves to the next maneuver (then the figure's name) | `nextmaneuver.wav` |
| The glasses' battery drops below the threshold (`handoff-glasses-battery-gesture.md`) | `glassesbatterylow.wav` |

| Figure | File |
|---|---|
| Loop | `loop.wav` |
| Avalanche | `avalanche.wav` |
| Cuban 8 | `cuban8.wav` |
| Half Cuban 8 | `halfcuban8.wav` |
| Reverse Cuban 8 | `reversecuban8.wav` |
| Reverse half Cuban 8 | `reversehalfcuban8.wav` |

- **Note the spelling:** `maneuvercomplete.wav`, not the
  `manuvercomplete.wav` of the first handoff's example; and no spaces
  ("cuban 8" in the first handoff would be `cuban8.wav`).
- **Figures:** the simplest rule is one file per figure, named from the
  figure's name in lower case with spaces removed. A figure added to JAFO
  later then needs only its file. A figure without a file is just silent.
- **"Next maneuver" then the figure:** two writes back to back; they play
  in that order (AUDIO_QUEUE).
- Format: 8-bit mono 44.1 kHz WAV, as DFM-Rscu's sounds, which play on the
  TX. Hearing them on a real TX is still to come (the emulator doesn't
  play sound).
