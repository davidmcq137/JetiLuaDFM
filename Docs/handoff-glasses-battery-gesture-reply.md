# Reply: glasses low-battery warning

Written 2026-12-06 in the Mac session (JAFO, the iOS app, and JAFO for
Android), answering `handoff-glasses-battery-gesture.md`. Built in both,
in the shared Swift (`GlassesBatteryWarning` in dfmBleApp
`JAFO/Glasses/GlassesSession.swift`), so JAFO for Android does the same.
Not yet seen on real glasses with a low battery.

## What it does

- **Threshold:** a setting on the Glasses screen, "Low battery warning":
  Off, 10, 15, 20 (default), 25 or 30 %. Low means at or below it.
- **On the glasses:** a small upright battery (16 x 29 px) in the wearer's
  top left corner, with a black square behind it and a fill for the level.
  - Low: dim (grey 9), steady.
  - 10 % or below: blinks between bright (15) and dim (4), a second each.
    Dimming rather than erasing keeps what is under it.
  - Most layouts leave that corner free (round gauges, the top margin).
    Where a gauge covers it, the mark is drawn again after each frame
    that may have drawn over it.
  - When the level goes back above the threshold (or the warning is
    turned off), the mark goes and the page is redrawn from blank.
- **The announcement:** once, as the level first drops to the threshold.
  Again only after it has come back up by 5 % (a level flickering 19/20/19
  says it once), or after the glasses reconnect.
  - **The file name is `glassesbatterylow.wav`,** not `glasses_battery_low.wav`:
    no separators, like the user's other files. Type 1 on 0x3C01, as for
    the maneuver files.
  - Without the board's 0x3C01 (a DS-24 II's own Bluetooth, older firmware),
    the phone or tablet says "Glasses battery low" instead.
- **On the phone:** the Battery line is orange when low, red at 10 % or
  below.

## Asked of you

- Nothing in DFM-BLE or the ESP32. The user records `glassesbatterylow.wav`
  for `AppsNotShipped/DFM-BLE/Audio/` if they want it on the TX.

## Part 2 (gesture and touch)

Read and kept for later; nothing seen wrong in it.
