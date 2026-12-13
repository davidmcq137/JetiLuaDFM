# Steering laws: DFM-Rscu compared with ArduPlane, INAV and PX4

Written 2026-12-05 by Claude Code (session "flight controller research") at
the user's request. It is background for the DFM-Rscu session and for
anyone tuning Rscu's steering. It is not a change log, and nothing here has
been built or flown.

Sources: the GitHub master source of ArduPilot (ArduPlane), INAV and PX4,
read 2026-12-05 (file list at the end). Values marked *(unverified)* came
from a summary of a settings file, not from the code itself.

## 1. The problem

Rescue steering is the simplest navigation case: turn the aircraft until
its course over the ground points home, then hold it. The JETI Assist
receiver holds a bank angle proportional to the aileron (about 25 deg at
full aileron on Harry's Cularis), so Rscu chooses a **bank angle** and the
Assist flies it. The open-source packages work in the same layers:

1. **Guidance:** course error -> desired bank (or lateral acceleration).
2. **Attitude loop:** desired bank -> aileron. The Assist does this for Rscu.
3. **Rate loops and coordination:** rudder and extra elevator in the turn.
   The Assist does none of this for Rscu.

## 1a. History

- **Frank Seliger, "Return to Home"** (jetiforum.de, 2023-09-01;
  https://www.jetiforum.de/media/kunena/attachments/7239/R2H.pdf). A NAN
  Orion glider with a REX10A Assist and an SM GPS Logger 3, transmitter
  programming only. A push button selects an Assist Horizon Hold mode and
  adds free mixes into the aileron **and** rudder. The mix comes from a curve
  on the logger's direction relative to home. He found rudder alone made
  the model skid, because the Assist resists banking. Sharp turns lost
  height until he retuned the gains. The approach weaved left and right,
  and the model went upwind slowly in oscillations.
- **Harry Curzon** made a video acknowledging Seliger's work and improved
  on it with transmitter programming plus V-SensXF. In V-SensXF he entered
  a Lua expression for the steering feedback; the user and Claude worked
  out the math for that expression. Harry also made the "Jeti - Assist"
  video series. Like Seliger, he used an SM Modellbau GPS-Logger. It is the
  only GPS sensor we know of that sends the bearing to home in its
  telemetry.
- **DFM-Rscu** develops that proof of concept, jointly with Harry. It
  computes the bearing to home from the GPS position, so any GPS sensor
  can be used. The bank law (0.6.1126a) replaced the curves, the linear
  elevator came in 1204a, and yaw damping in 1205a (gentler and limited
  from 1213a).

**The original curves.** The user extracted Harry's transmitter mixing
curves from the JETI model file (JSON) he sent. They became Rscu's Amix and
Emix in `DFM-Rscu/Json/Config.jsn`. The user's only change was a small
slope in Amix's middle segment (±10% of ns = ±18 deg), where Harry's curve
was flat. The table assumes the rest of Harry's points were kept: same
breakpoints, with 0 at ±10%. The curves apply to ns = e / 180 deg; aileron
and elevator are in %.

| e (deg) | 0 | 9 | 18 | 27 | 36 | beyond |
|---|---|---|---|---|---|---|
| Amix, Harry's original (aileron) | 0 | 0 | 0 | 50 | 100 | 100 |
| Amix, Rscu (aileron) | 0 | 5 | 10 | 55 | 100 | 100 |
| Emix (elevator, × Elevator mix %) | 0 | 0 | −50 | −100 | −100 | −100 |

In the Assist's 2D mode, aileron sets the bank: φ = φ_full · Amix(e), with
φ_full = 25 deg on Harry's Cularis.

- **Harry's original** has a dead band: no steering at all within ±18 deg,
  then about 1.4 deg of bank per deg of error up to full bank at 36 deg.
  Inside the dead band nothing corrects drift. For scale: in Harry's 1125b
  logs, straight flight with zero aileron drifted about 2 deg/s from a
  +3-4 deg roll bias.
- **Rscu's version** gives about 0.14 deg/deg up to 18 deg. That is gentler
  than the bank law (about 0.2 deg/deg at V_g = 8 m/s and 0.5 at 20 m/s).
  From 18 to 36 deg it is about 1.25 deg/deg, then full bank.

Either way, for large errors the curve works almost as a relay
(bang-bang); Harry's original is a relay with a dead zone.

**The zig-zag was intended.** Harry's goal was only to bring the glider
back towards the pilot until it was visible again. A glider coming
straight at you is hard to see, and a zig-zag shows its sides. So the
oscillation from the dead zone and relay was a feature of his design.
Rscu's rescue is now a more complex course (a circling band and aim
points), and with the bank law the zig-zag no longer helps. If a visible
zig-zag were ever wanted again, it would be better commanded deliberately
(a course setpoint swinging ± a set angle with a set period) than left to
a limit cycle, whose size depends on the wind and the lag. A relay around a loop with a 1-2 s lag
oscillates at the frequency where the lag reaches 180 deg of phase. That is
standard describing-function analysis. Into the wind the same bank turns
the course faster (rate g tan φ / V_g), so the swings get larger. This
matches the ±70 deg, roughly 15 s weave of the 1125b flights.

## 2. The four guidance laws

Rscu (0.6.1213a, `DFM-Rscu/DFM-Rscu.lua`, `bankAileron`):

    tan(φ) = max(V_g, 3) · e / (τ g),   τ = 4 s
    φ     -= k_yaw · ψ̇                 (yaw damping, k_yaw = 0.5 s, at most 1.0;
                                         the term is limited to ±10 deg)

**ArduPlane L1** (`AP_L1_Control`). Lateral acceleration a, then
φ = atan(a / (g cos θ)), clipped to the roll limit:

- Heading hold: a = 2 ω V_g sin(e), with ω = 4.4428 / NAVL1_PERIOD
  (period default 17 s, so 2ω = 0.52 /s).
- Steer to a point: a = K_L1 V_g² / L1 · sin(e), with L1 = ζ P V_g / π and
  K_L1 = 4ζ². That gives (4πζ / P) V_g sin(e) = 0.55 V_g sin(e) at the
  defaults (ζ = 0.75, P = 17 s): nearly the same as heading hold.
- e is clamped to ±90 deg. If |e| > 0.9π and its sign flips, the previous
  turn direction is kept ("prevent indecision").
- V_g is the GPS ground speed, floored at 0.1 m/s.

Rscu's 1/τ = 0.25 /s matches NAVL1_PERIOD of about 35 s. So **Rscu is about
half as aggressive as ArduPlane's default**. That suits an aircraft with no
rudder loop and a 2 s nose lag into the wind.

**INAV** (`navigation_fixedwing.c`): a PID on the error between the target
bearing and the GPS course over ground (COG), output directly in bank
degrees, clipped to nav_fw_bank_angle (35 deg *(unverified)*):

    φ = PT1( k_p e + k_i ∫e + k_d ė )      gains 75/5/8 ×0.01 *(unverified)*

- The integrator may only shrink while the error is falling.
- PT1 is a first-order low-pass on the output ("control smoothness", cutoff
  0.1-10 Hz).
- It aims at a point a short distance ahead on the line to the target, not
  straight at home.
- Once |e| > 170 deg the turn direction is locked until |e| < 90 deg.

**PX4 NPFG** (`src/lib/npfg`): the path-following part chooses a bearing
setpoint (from track error, a look-ahead and wind feasibility), then:

    a = p · V_a · s(e)     with s(e) = sin(e) for |e| <= 90 deg, ±1 beyond

Here e is the error of the air-relative heading. With no wind estimate it is
the course error. A design rule ties the guidance period to the inner loop:
period >= π · τ_roll / ζ. A slow roll or yaw response forces slower guidance.

All of them except PX4 steer on the GPS course, as Rscu does with the GPS-Log
"Heading". Rscu and ArduPlane scale by V_g. Into the wind the course turns
faster for a given bank (rate = g tan φ / V_g), and the V_g factor cancels
that.

## 3. Turn coordination: the main difference

None of the three turns on aileron alone. All aim for the coordinated yaw
rate:

    ψ̇_target = g · tan(φ) / V_a

- **INAV** "turn assist": adds ψ̇_target to the yaw-rate loop (gain 1). It
  adds a matching pitch rate too.
- **PX4:** always adds it in banked turns, plus a pitch-rate feedforward.
- **ArduPlane:** the yaw controller damps (measured yaw rate − g sin φ / V),
  high-passed. It also has an aileron-to-rudder mix (KFF_RDDRMIX).

With no airspeed sensor they use a fixed speed: INAV fw_reference_airspeed
(15 m/s *(unverified)*), PX4 FW_AIRSPD_TRIM, ArduPlane the midpoint of the
min and max airspeed settings.

Harry's 2026-12-05 logs show the nose following the bank 2-2.5 s late into
the wind (adverse yaw at low airspeed). The 1205a yaw damping deals with
that by reducing the bank. Its loop gain is about k_yaw · g / V_a, so it
rises as the airspeed falls: in Harry's 2026-12-13 logs k_yaw = 1.0 rolled
the model ±40 deg at 7-8 m/s but not at 12-13 m/s, and 0.5 did not roll
it. 1213a therefore uses 0.5. A rudder coordinator would deal with the cause.
The elevator calibration turn could supply the reference speed, because it
records a steady nose rate at a known bank.

**Elevator in turns.** ArduPlane (PTCH2SRV_RLL, default 1) adds pitch rate
|g tan φ cos θ / V · sin φ| from the **measured** roll, into a pitch loop
with an integrator. Rscu's elevator is open loop on the commanded aileron
(linear since 1204a). Rscu has REX Roll telemetry, so a measured-roll
elevator is possible.

## 4. One formalism for all four

### Notation

Symbols are tagged by role. Capital Roman letters are constants of the law
and Greek ξ is the controller's memory. Standard names are kept where they
exist, so some Greek letters are signals (aircraft angles) and some are
constants (τ, ω).

| Role | Convention | Symbols |
|---|---|---|
| Law matrices (fixed for a law) | capital Roman | A, B, C, D |
| Scalar design constants | standard names, otherwise lowercase Roman | τ, ω, k_yaw, φ_max, φ_full, V_min, g |
| Controller memory (updated by the law) | Greek, not used for angles | ξ (θ if gains ever adapt) |
| Signals (measured or recomputed each step) | aerospace-standard names | φ bank, ψ heading (nose), ψ̇ nose rate, χ course over ground, χ_d desired course, V_g ground speed, V_a airspeed |
| Derived per-step quantities | lowercase Roman | e, z, v |
| Time step | subscript k | ξ_k, z_k |

χ (course over ground) and ψ (nose heading) differ in wind. The
difference is the root of the into-wind weave.

### The law

The structure is a fixed nonlinear input map, then a linear filter, then a
fixed nonlinear output map. Control texts call this a Hammerstein–Wiener
structure. Only A, B, C and D change from law to law:

    e_k     = wrap(χ_d − χ_k)
    z_k     = [ e_k,  s(e_k),  V̄·e_k,  V̄·s(e_k),  ψ̇_k ]ᵀ     V̄ = max(V_g, V_min)
    ξ_{k+1} = A ξ_k + B z_k
    v_k     = C ξ_k + D z_k                              v = (v₁, v₂)
    φ_cmd   = sat_{φ_max}( atan(v₁ / g) + v₂ )
    aileron = φ_cmd / φ_full

- s(e) = sin(e) for |e| <= 90 deg and ±1 beyond.
- v₁ is a lateral-acceleration channel that goes through atan. v₂ adds
  directly to the bank. Angles are in radians, so k_yaw is in seconds.
- A and B update the memory from the inputs. C reads the memory into the
  output. D passes the inputs straight to the output (direct feedthrough).
  B and D multiply inputs; they are not constant offsets.

### The four laws as coefficients

| Law | Memory ξ (A, B, C) | D, rows v₁ and v₂ over z = (e, s, V̄e, V̄s, ψ̇) |
|---|---|---|
| Rscu 1213a, without the ±10 deg limit | none | v₁: (0, 0, 1/τ, 0, 0); v₂: (0, 0, 0, 0, −k_yaw); V_min = 3 m/s |
| ArduPlane L1 | none | v₁: (0, 0, 0, 2ω, 0), or 4πζ/P for steer-to-point; V_min = 0.1 m/s |
| PX4 NPFG (heading part) | none | v₁: (0, p·V_a, 0, 0, 0), V_a fixed when there is no pitot |
| INAV | three states (below) | v₂ from C ξ (the filtered PID) |
| Original curves (Harry's TX mixes, Rscu before 1126a) | none, apart from the TX smoothing delay | v₂: φ_full on an extra input r(e) = Amix(e) |

The original curves need one more fixed input, r(e) = Amix(e). That is
allowed: the inputs can be any fixed functions of e, and the coefficients
pick among them. 1125b's "Cruise speed" option scaled ns by V_g *before*
the curve, so V_g sits inside the curve. It cannot be written with these
inputs and constant coefficients.

INAV's memory, with step Δt and smoothing factor α:

    ξ₁ (integral):      ξ₁_{k+1} = ξ₁_k + k_i Δt e_k
    ξ₂ (previous e):    ξ₂_{k+1} = e_k
    u_k = k_p e_k + ξ₁_k + k_d (e_k − ξ₂_k) / Δt
    ξ₃ (smoothed bank): ξ₃_{k+1} = ξ₃_k + α (u_k − ξ₃_k),   v₂ = ξ₃

All of that is linear in ξ and e, so it fits A, B and C exactly. Rscu, L1
and NPFG have no memory: they react only to the current error, so D does all
the work.

The laws differ in four ways:
- **Ground-speed scaling:** Rscu and L1 scale by V_g, NPFG uses a fixed
  airspeed, and INAV does not scale.
- **Error shape:** L1 and NPFG use sin(e). Rscu uses e itself.
- **Memory:** only INAV has integral, derivative and filter states.
- **Rate damping:** only Rscu has it in the guidance. The others get it from
  their inner rate loops.

### What changes in flight

A, B, C and D are fixed for a law. Only ξ (memory), z (inputs) and v
(outputs) change each step. The two standard variants with moving matrices
are not used here:

- **Gain scheduling** (linear parameter-varying): matrices looked up from a
  measured quantity, e.g. D(V_g). Here V_g goes into z instead, so the
  matrices stay constant.
- **Adaptive control:** gains θ with their own update law, e.g.
  θ_{k+1} = θ_k − Γ·(error)·(signal). The gains then become state. This is
  the route if Rscu ever learns k_yaw in flight.

### What it leaves out

- **Turn-direction lock** (INAV 170/90 deg, ArduPlane 0.9π). It needs a
  remembered direction with hysteresis, so it is logic, not a coefficient.
- **Integrator anti-windup**, such as INAV's integrator that may only shrink
  while the error falls.
- **Path geometry:** L1 track following, NPFG look-ahead and wind triangle.
  These change how e is defined. Steering straight home reduces them to the
  bearing error.

**Small-angle shortcut.** With atan(u/g) ≈ u/g and sin e ≈ e, the two output
channels merge, and every law becomes one PID with gains scheduled on V_g:

    φ = (a + b·V_g) · (k_p e + k_i ∫e + k_d ė) − k_yaw ψ̇

It is within about 10% up to about 30 deg bank and 45 deg error: most of a
rescue leg, but not the turn back.

## 5. Possible next steps for Rscu

In priority order. None is built.

1. Harry's next logs: yaw damping 0.5 vs 0 with his linked rudder mix, and
   0.5 in slow flight.
2. **Turn-direction lock** as INAV does it: a few lines, low risk. Today
   Rscu holds the turn only at the start of a rescue, and not at all when
   the turn direction is random.
3. **Rudder coordinator** if damping is not enough: rudder from
   g tan φ / V_ref minus the measured ψ̇, with V_ref from the calibration turn.
4. Minor: sin(e) in place of e with saturation beyond 90 deg; elevator from
   the measured roll.
5. A coefficient-table steering function in Lua (section 4), so the offline
   model or TestMitter can compare the four laws on the fitted yaw-lag model
   by swapping coefficients.

Don't shorten τ (make it more aggressive). NPFG's period rule argues against
it without a rudder loop, and the Rscu session's offline model found a
longer τ (gentler) worked worse too.

## 6. Reading list (free online)

| Title | Why | Where |
|---|---|---|
| Beard & McLain, *Small Unmanned Aircraft: Theory and Practice* | Closest match: course loop around a roll loop (successive loop closure), coordinated turns, wind, path following | Authors' draft `uavbook.pdf`, https://github.com/randybeard/uavbook (not proofread, not the published text) |
| Åström & Murray, *Feedback Systems* | PID, windup, frequency response, delay and stability margins | https://www.cds.caltech.edu/~murray/amwiki/ (1st ed.); 2nd ed. at fbsbook.org |
| Caughey, *Introduction to Aircraft Stability and Control* | Lateral-directional dynamics: adverse yaw, Dutch roll, spiral mode | https://courses.cit.cornell.edu/mae5070/mae5070books.html |
| MIT OCW 16.333, *Aircraft Stability and Control* (J. How) | Aircraft dynamics and autopilot design | https://ocw.mit.edu/courses/16-333-aircraft-stability-and-control-fall-2004/ |
| Brunton & Kutz, *Data-Driven Science and Engineering* | Fitting models to flight logs (system identification) | https://faculty.washington.edu/sbrunton/DataBookV2.pdf |
| Sontag, *Mathematical Control Theory* | Rigorous theory; optional | https://stuff.mit.edu/afs/athena.mit.edu/user/e/s/esontag/www/mct.html |

Original papers:
- Park, Deyst & How (2004), "A New Nonlinear Guidance Logic for Trajectory
  Tracking" (ArduPlane's L1), AIAA 2004-4900.
- Stastny & Siegwart (2019), "On Flying Backwards" (basis of PX4's NPFG,
  low ground speed in strong wind), https://arxiv.org/abs/1908.01381

## Source files read

- ArduPilot: `libraries/AP_L1_Control/AP_L1_Control.cpp/.h`,
  `libraries/APM_Control/AP_RollController.cpp`, `AP_YawController.cpp/.h`,
  `AP_PitchController.cpp`, `ArduPlane/Attitude.cpp`,
  `ArduPlane/navigation.cpp`.
- INAV: `src/main/navigation/navigation_fixedwing.c`,
  `src/main/flight/pid.c`, part of `src/main/fc/settings.yaml`.
- PX4: `src/lib/npfg/DirectionalGuidance.cpp`,
  `AirspeedDirectionController.cpp`,
  `src/modules/fw_att_control/FixedwingAttitudeControl.cpp`.

Not checked: ArduPlane's default KFF_RDDRMIX and roll limit, PX4's NPFG
default period and damping, and INAV's defaults from the parts of
settings.yaml not read.
