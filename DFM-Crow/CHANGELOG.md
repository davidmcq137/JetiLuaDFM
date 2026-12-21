# Release Notes for Version 1.9 of DFM-Crow

DFM-Crow builds a pitch trim curve over the range of crow (or air brake)
travel. With AutoCrow on, the pilot holds the glider level with the
elevator stick while moving the crow control. The app learns the trim
needed at each point of the curve, so one or two passes down the runway
replace dozens of test flights.

Version 1.9 follows 1.8. It fixes bugs found in a full code review. Several
of them could make the curve wrong, so please read "What you need to do".

Many thanks to Harry Curzon, who suggested the app, for testing it and for
his reports.

## What you need to do

1. **Update the app.** Your settings and your learned curve are kept.

2. **Check whether your crow control was read correctly before.** When
   the transmitter assigns a stick or slider with its two-way property off
   (0 to 100% instead of -100 to 100%), versions up to 1.8 read it wrong.
   You can tell from the "Crow Mix Curve" telemetry window: with crow fully
   retracted, the small box sat in the **middle** of the curve, not at the
   left end. If that was so, the curve was learned at the wrong crow
   positions. Reset it ("Reset mix curve" in Crow Settings, or the reset
   switch) and fly the learning passes again. The same applies if your
   **elevator** control was assigned that way: then AutoCrow trimmed even
   with the stick centred.

3. **If the app says "Crow: ACV now Lua N"**, another app has taken
   the Lua control DFM-Crow used before. Change your elevator mixer to Lua
   control N. (See item 5.)

4. **Check the direction of your mixer on the ground** (recommended, not
   new). With AutoCrow on and some crow out, hold a little up elevator: the
   elevator should move further up over a few seconds. If it moves down,
   the mixer is reversed and AutoCrow would fight you in the air.

## Bug fixes

5. **Controls with two-way off.** The crow control and the elevator
   control are now read correctly whether two-way is on or off (see
   item 2).

6. **The Lua control keeps its number.** The mixer that adds the crow
   trim to the elevator uses the app's Lua control (ACV) by its number. If
   another app took that number first, DFM-Crow silently moved to another
   one, and the mixer then used the other app's output. Now DFM-Crow takes
   the same number as last time when it is free, and warns you when it
   cannot (item 3).

7. **"Announce unset trim points" was unreliable.** Passing through a
   point with AutoCrow on was enough to count it as set, even with the
   stick centred. Such a point then kept a trim of 0 instead of following
   the trim you set at a lower point, and was no longer announced. Now a
   point counts as set only once you have actually corrected there.

8. **Other languages.** On a transmitter set to a language other than
   English or German, the "Auto crow" reminder and the point numbers were
   silent. They now play in English, and the "Missing file" message at
   every start is gone.

9. **A damaged curve file stopped the app.** If the curve file was left
   empty or cut short (for example by a power-off while it was being
   written), the app stopped with a Lua error at every start. Now it
   starts with a new curve and tells you "Crow: Starting a new curve".

10. **Changing "Crow curve point spacing"** (linear/log) now resets the
    curve. Before, the learned trims stayed but moved to different crow
    positions.

11. **Clearing a control in the menu** no longer stops the app with a Lua
    error. With no crow control assigned, the app's output goes to 0.

12. **A logical switch as crow control** is now kept after a restart (it
    was used, but not saved).

13. **Old manual trim removed.** The manual crow trim of versions before
    1.0 had no menu entry any more, but a control set back then still
    worked and could not be cleared. That code is gone.

14. **The reset switch with AutoCrow on.** The reset only works with
    AutoCrow off (so you can't wipe the curve by accident while learning).
    It used to do nothing without a word; now you see "Crow: Auto on: no
    reset".

15. **Messages fit the screen.** Messages were often too long for the
    transmitter's one-line message box and lost their start and end. They
    are now short and start with "Crow:", so you can tell which app is
    talking. The full text also goes to the Lua console.

16. **German texts.** The menu label and the message for the curve reset
    were swapped, and "AutoCrow Elevator Control" wasn't translated.

17. Smaller fixes: a missing elevator control can no longer cause a Lua
    error with AutoCrow on, and two internal variables no longer leak into
    other apps.

18. **Smaller download.** Five old development versions of the app and a
    test curve were part of the app package. They are gone. The app's
    description on the website is up to date again, with the setup steps,
    the mixer direction check and how to fly the learning passes.

## New features/changes

19. **AutoCrow learns at the same speed on every transmitter.** Until now
    the trim moved a fixed step each time the transmitter ran the app, so
    it learned faster on a transmitter that runs apps more often, and
    slower when other apps keep the transmitter busy. Now the step is
    scaled by the time that has passed. The default rate of 300 is meant
    to feel the same as before: the DS-24 and the DS-24 II both run the
    app about every 20 ms, so it is set for 20 ms. If it feels
    slower or faster than you are used to, adjust "AutoCrow Rate".

20. **Loop period on the Crow Settings page.** "Loop period avg/max" shows
    how often the transmitter runs the app, in milliseconds (average, and
    the longest since you last opened the app's menu). It helps us check the
    setting above on different transmitters.
