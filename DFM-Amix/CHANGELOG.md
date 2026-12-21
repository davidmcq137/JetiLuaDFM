# Release Notes for Version 1.6 of DFM-Amix

DFM-Amix builds two trim curves, for elevator and aileron, over the range
of a main control. Its main use is knife-edge flight: with the rudder as
the main control, the pilot holds the model on line with elevator and
aileron while the app learns the correction needed at each rudder
position. The curves then feed the elevator and aileron through mixers.
With the "Main control 0-100% mode" box ticked it works like DFM-Crow.

Version 1.6 follows 1.5. It fixes bugs found in a full code review. Several
of them could make the curves wrong, so please read "What you need to do".

Many thanks to Harry Curzon for the idea, for testing and for his reports
and video.

## What you need to do

1. **Update the app.** Your settings and your learned curves are kept.

2. **Check whether your main control was read correctly before.** When
   the transmitter assigns a stick with its two-way property off (0 to
   100% instead of -100 to 100%), versions up to 1.5 read it wrong. You
   can tell from the "Elevator Mix Curve" telemetry window: with the rudder
   centred, the small box sat **halfway to the right** instead of on the
   centre line. If that was so, the curves were learned at the wrong
   rudder positions. Reset them ("Reset mix curve" in App settings) and fly
   the learning passes again. The same applies if your elevator or aileron
   control was assigned that way: then the app trimmed even with the stick
   centred.

3. **If the app says "Amix: AME now Lua N"** (or AMA), another app has
   taken the Lua control DFM-Amix used before. Change your elevator (or
   aileron) mixer to Lua control N. (See item 5.)

4. **Check the direction of your mixers on the ground** (recommended, not
   new). With the Automix switch on and some rudder in, hold a little up
   elevator: the elevator should move further up over a few seconds. Do
   the same with aileron. If a surface moves the other way, that mixer is
   reversed and the app would fight you in the air.

## Bug fixes

5. **Controls with two-way off.** The main control and the elevator and
   aileron controls are now read correctly whether two-way is on or off
   (see item 2).

6. **The Lua controls keep their numbers.** The mixers use the app's Lua
   controls (AME for elevator, AMA for aileron) by number. If another app
   took a number first, DFM-Amix silently moved to another one, and the
   mixer then used the other app's output. Now DFM-Amix takes the same
   numbers as last time when they are free, and warns you when it cannot
   (item 3).

7. **Clearing an Automix on/off switch didn't stop learning.** If you
   cleared the switch in the menu while it was on, the app kept learning
   on that axis with no way to stop it. Now clearing the switch turns that
   axis off.

8. **"Announce unset trim points" was unreliable.** Passing through a
   point with Automix on could be enough to count it as set, even with the
   stick centred. Now a point counts as set only once you have actually
   corrected there.

9. **Other languages.** On a transmitter set to a language other than
   English or German, the "Auto mix" reminder was silent. It now plays in
   English, and the "Missing file" message at every start (which also
   carried the wrong app name) is gone.

10. **A damaged curve file stopped the app.** If the curve file was left
    empty or cut short (for example by a power-off while it was being
    written), the app stopped with a Lua error at every start. Now it
    starts with new curves and tells you "Amix: Starting a new curve".

11. **Clearing a control in the menu** no longer stops the app with a Lua
    error. With no main control assigned, the app's outputs go to 0.

12. **Menu in German.** The menu and the telemetry window names were
    English only; they now follow the transmitter's language (English or
    German). The German title was "Adaptiver Krähenmischer", taken from
    DFM-Crow; it is now "Adaptiver Mischer".

13. **Messages fit the screen.** Messages were often too long for the
    transmitter's one-line message box and lost their start and end. They
    are now short and start with "Amix:", so you can tell which app is
    talking. The full text also goes to the Lua console.

14. A test curve file that was part of the app package is gone, and the
    app's description on the website is up to date again, with the setup
    steps, the mixer direction check and how to fly the learning passes.

## New features/changes

15. **DFM-Amix learns at the same speed on every transmitter.** Until now
    the trim moved a fixed step each time the transmitter ran the app, so
    it learned faster on a transmitter that runs apps more often, and
    slower when other apps keep the transmitter busy. Now the step is
    scaled by the time that has passed. The default rate of 300 is meant
    to feel the same as before: the DS-24 and the DS-24 II both run the
    app about every 20 ms, so it is set for 20 ms. If it feels
    slower or faster than you are used to, adjust "AutoMix Rate".

16. **Loop period on the App settings page.** "Loop period avg/max" shows
    how often the transmitter runs the app, in milliseconds (average, and
    the longest since you last opened the app's menu). It helps us check the
    setting above on different transmitters.
