# Release Notes for Version 0.8 of DFM-SWT

Version 0.8 follows 0.3, the last version on the website. It adds the
transmitter's clock as an announcement, makes the app safer when the model
changes, and fixes several bugs found in a code review.

DFM-SWT counts presses on a momentary switch. One, two or three short
presses, or one long press, each announce a telemetry value or pulse a
function (SL1, SL2, SL3, SLL) that you can use anywhere in the transmitter.

Many thanks to Harry Curzon, who asked for this app, for testing it and
for his reports.

## What you need to do

1. **Reinstall the app.** Use Jeti Studio's Lua App Manager to uninstall
   and re-install DFM-SWT. Your settings on the transmitter are kept: the
   switch, what each press does, units and decimals.

2. **Open the DFM-SWT menu once and check each press.** A choice that
   isn't available on this model now (for example a sensor you removed, or
   DFM-GRat when it isn't running) shows as "...". The setting is kept,
   and it works again when the sensor or app is back.

## New features/changes

3. **The transmitter's clock.** Choose SYS.txClock for a press to hear the
   time of day: "fourteen oh five", or "fourteen hundred" on the hour. To
   hear the seconds too, set "txClock: say seconds" to Yes on the Decimals
   page.

4. **Values from DFM-GRat and DFM-Watt.** The glide ratio and the battery
   power from these apps can be announced, on all firmware versions
   (including 6.05 and later, where apps share values differently). They
   are listed as App.DFM-GRat... and App.DFM-Watt... once those apps are
   running. Install the current DFM-GRat and DFM-Watt from the website as
   well: older versions don't share their values this way.

5. **Functions get along with other apps.** A press set to <Function>
   takes the first free Lua control, so it works alongside other apps that
   also register controls. Each function now keeps its control number when
   the transmitter restarts, so the switch and voice assignments you made
   with SL1, SL2, SL3 and SLL stay correct, even after you change another
   press.

6. **Any switch works.** A press counts when the switch is past its
   middle position, not only at its full end. Switches with reduced
   travel, proportional controls and 3-position switches (the middle
   counts as released) now work.

7. **Announcements in other languages.** When a name has no German voice
   file (for example txVoltage or the RSSI values), the English one plays
   and the number follows in German. Languages with no DFM-SWT voice files
   at all also get the English names now, not just the number.

## Bug fixes

8. **Wrong or "zero" announcements after a model change.** Adding or
   removing a sensor or a receiver could move a press's choice to a
   different entry, so it announced "zero" or the wrong value. Choices are
   now found by the sensor itself or by name.

9. **RSSI values with a missing receiver.** On a model with, for example,
   a main receiver and a 900 MHz backup but no second 2.4 GHz receiver,
   the 900 MHz RSSI values were read from the wrong antenna.

10. **No "zero" for a lost value.** When a sensor has no valid value, or
    DFM-GRat or DFM-Watt isn't running, you hear the name only, not the
    name and "zero".

11. **Sensors set to their own units.** JETI sensors report in metres and
    metres per second, and DFM-SWT converts to the units you chose. Some
    third-party sensors can be set to report feet, km/h etc. themselves;
    their values were converted a second time. They are now announced as
    the sensor reports them.

12. **A function with no free control.** If all Lua controls were taken,
    the press announced "zero". It now does nothing, and the transmitter
    shows "SWT: no free control" when you set it up.

13. **Long press after start-up.** A long press could be counted as a
    short press when the transmitter's timer started below zero (seen in
    the emulator).

14. **Model file problems.** A model file that couldn't be read stopped
    the app. DFM-SWT now starts anyway, with native units and all receivers
    offered in the menu. Reading the model file also uses much less memory
    at start-up, which matters on older transmitters.

15. **Menu labels.** The Units and Decimals pages called the long press
    "Function SL4"; they now say SLL, as the function is named.
