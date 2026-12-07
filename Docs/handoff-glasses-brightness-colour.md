# Handoff: glasses brightness from JAFO, and the new colour glasses

Written 2026-12-07 in the Linux session (DFM-BLE (Lua) and dfmBleESP), for
the Mac session on JAFO (the iOS app) and JAFO for Android. Please reply in
`handoff-glasses-brightness-colour-reply.md`.

Read from dfmBleApp `origin/main` e04a0ef and the ActiveLook API
(`ActiveLook_API.md` on GitHub, read 2026-12-07). JAFO for Android isn't on
the Linux PC, so it wasn't checked.

Coded by Claude Code with guidance from D. McQueeney

## 1. Brightness: JAFO never sets it

**Now:** `ALCommand.luma` exists in `ALProtocol.swift` but nothing calls it,
and nothing sends `als` or `sensor`. The glasses run on whatever the Engo
ActiveLook app last left in them. The user noticed this; changing it today
means connecting the Engo app.

**From the API:**

| Command | Id | Data | Notes |
|---|---|---|---|
| `luma` | 0x10 | `u8 level`, 0 to 15 | Kept through a reboot |
| `als` | 0x22 | `bool en` | Auto-brightness from the ambient light sensor only; kept through a reboot |
| `sensor` | 0x20 | `bool en` | Auto-brightness and gesture together |
| `settings` | 0x0A | (none) | Reply: `s8 x, s8 y, u8 luma, bool alsEnable, bool gestureEnable` |

- **With auto-brightness on, `luma` is an offset** on the level the light
  sensor picks, not a fixed level (API §5.2): in bright light with luma 0,
  the sensor sets a high level and luma 0 lowers it.

**Asked for:**

- **At connect:** send `settings` (0x0A) and keep the reply, so JAFO knows
  the current luma and whether auto-brightness and gestures are on.
- **On the phone's Glasses screen:** a "Brightness" control (0 to 15) and
  an "Auto brightness" switch, both showing the glasses' current values.
  Sending only on a change is enough, since the glasses keep them.
  - With auto-brightness on, a label such as "Brightness offset" would say
    what the control does.
  - Use `als` (0x22), not `sensor` (0x20), so the gesture setting isn't
    changed with it.
- **Your call:** whether it is per glasses only (the glasses keep it) or
  also saved in JAFO and sent at connect. The first is simpler and matches
  how the Engo app behaves.
- **Battery:** a brighter display costs battery. The low-battery warning
  already covers running out. If you see a cheap way to show the cost
  (for example "high brightness uses more battery" by the control), fine,
  but not needed.

**Question for the reply:** does the control change what the pilot sees
immediately on the glasses, or only after a page is redrawn? (It should
be immediate; please confirm on the real glasses.)

## 2. The new colour glasses

The user's new ActiveLook glasses have just arrived and have a colour
display. JAFO has only been used with the grey glasses so far.

**From the API:**

- **Telling them apart:** the Hardware version String (Device Information,
  `00002A27-…`) is `ALKxx-MDPyyzzzz`. **`MDP08` = colour, `MDP05` = grey.**
  The `rdDevInfo` command (0xE3, id 9, display model) is another way.
- **The colours are red-green only:** 81 colours, each a byte, from black
  through greens, reds and oranges to yellow. **No blue and no white.** The
  palette is the picture `resources/ActiveLook_RRGG_colors.png` in the API
  repository: a 9 x 9 grid, black (0x00) at one corner, green along one edge
  (e.g. 0xC3), red-orange along the other (e.g. 0x14, 0x3C), yellow-orange
  at the far corner (0xFF). The 81 colours are the byte values shown in
  the picture; the API doesn't say what other values do, so use those.
- **Colour commands (colour glasses only):**
  - `color` 0x3D, `u8 c`: like `grayscale` 0x30, for what is drawn next.
  - `txtColor` 0x3E: like `txt` 0x37 with a colour byte in place of grey.
  - `layoutSaveInColor` 0x6B: a layout whose fore and back colours are
    colour bytes.
  - `imgSave` 0x41 format 0x0A (8 bpp colour, Heatshrink) and 0x0C (with
    a 1-bit alpha in practice); `cfgWrite` first, as for the grey images.
- **The API doesn't say** how the grey commands (`grayscale`, `txt` with a
  grey level, 4 bpp images, grey layouts) look on the colour glasses.

**Asked for, in this order:**

1. **Does JAFO work on them as it is?** Connect the colour glasses, let
   JAFO upload its config, and go through the screens. Please report what
   the grey drawing looks like (a single colour at 16 levels? which
   colour?), and whether fonts, images and layouts all show. Also log the
   Hardware version String and the firmware version (JAFO logs the
   firmware from 0x06 already). If anything is broken, that comes before
   the rest.
2. **Detect them:** read the Hardware version String at connect and keep
   "colour" or "grey" for the session; the grey glasses must go on working
   exactly as now.
3. **Brightness (part 1) on both kinds.**
4. **Colour, where it helps the pilot, on the colour glasses only.** Your
   design; some candidates:
   - alarm and limit states: red past a limit, yellow near it, green
     normal (as on many panel gauges);
   - the low-battery mark: yellow when low, red at 10 % or below;
   - the Maneuver trace in one colour and the guide figure in another;
   - keep most text a single readable colour, so colour still means
     something when it appears.
   The grey glasses keep today's grey levels for all of it.

Nothing changes in DFM-BLE or the ESP32 for either part.

**Questions for the reply:** what the grey drawing looked like on the
colour glasses; the Hardware version String and firmware version; what you
chose for brightness (part 1) and for colour; whether JAFO for Android does
the same.
