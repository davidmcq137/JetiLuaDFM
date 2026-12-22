# Handoff: turbine thrust from RPM, a generic curve from four numbers

Written 2026-12-13 in the Linux session (the Lua apps), for the Mac session
(JAFO). Please reply in `handoff-turbine-thrust-reply.md`.

Coded by Claude Code with guidance from D. McQueeney

We understand you are building turbine thrust computations in JAFO. We have
not seen that code; if something here doesn't suit it, say so.

## The proposal

One small file per turbine, with the maker's published idle and full
throttle figures. One generic curve for all turbines goes through those two
points, and is then corrected for air pressure and temperature. Adding a
turbine is typing in four numbers from its data sheet.

```json
{
    "turbineName": "Jetcat P100",
    "idleKRPM": 44,
    "idleThrustN": 2,
    "maxKRPM": 154,
    "maxThrustN": 100
}
```

Thrust is in newtons, as the makers publish it. For display,
1 lbf = 4.44822 N.

`idleThrustN` is optional: KingTech mostly doesn't publish it. When it is
missing, use 4% of `maxThrustN`. (13 Merlin, Xicoy and KingTech engines with
both numbers are between 2.7% and 5.5%.) A guess of 2% or 6% instead moves a
200 N engine by about 2 N at idle and 1 N at 100 kRPM.

## The formulas

```
delta = p / 1013.25                    p: pressure at the model, hPa
theta = (t + 273.15) / 288.15          t: outside air temperature, deg C
kc    = kRPM / sqrt(theta)
T     = delta * (Tidle + (Tmax - Tidle) * (kc^3 - kidle^3) / (kmax^3 - kidle^3))
```

- `p` is the actual pressure (what the phone's barometer reads), not the
  sea level (QNH) value of a weather report. In flight, lower it for the
  height above the field: about 0.12 hPa per metre near sea level.
- Without a barometer, `p` can come from the altitude above sea level.
- `t` can be typed in or come from a sensor; 15 as the default.
- With `p` = 1013.25 and `t` = 15 it is the plain curve.
- Show thrust only from 90% of `idleKRPM` up, and "---" below. RPM wanders
  a few hundred around idle, so a cut at idle itself would flicker.
- Don't clamp at `Tmax`: on a cold day it rightly comes out above it.

## Test values

P100 (44, 2, 154, 100), thrust in N:

| kRPM | 1013.25 hPa, 15 C | 1013.25, 35 C | 830, 15 C | 830, 35 C | 1013.25, -5 C |
|---|---|---|---|---|---|
| 44  | 2.00   | 1.78  | 1.64  | 1.45  | 2.27   |
| 81  | 14.26  | 12.86 | 11.68 | 10.54 | 15.92  |
| 100 | 27.13  | 24.50 | 22.23 | 20.07 | 30.26  |
| 154 | 100.00 | 90.39 | 81.91 | 74.04 | 111.43 |

P300 (35, 14, 106, 300), thrust in N:

| kRPM | 1013.25 hPa, 15 C | 1013.25, 35 C | 830, 15 C | 830, 35 C | 1013.25, -5 C |
|---|---|---|---|---|---|
| 35  | 14.00  | 12.98  | 11.47  | 10.63  | 15.22  |
| 81  | 135.70 | 123.02 | 111.16 | 100.78 | 150.78 |
| 100 | 252.42 | 228.57 | 206.77 | 187.23 | 280.80 |
| 106 | 300.00 | 271.59 | 245.74 | 222.47 | 333.80 |

## Why a cube

Many sources use a quadratic. Given only the endpoints of each curve we
have, this is the worst error in between, in % of full thrust:

| Curve | square | cube | best exponent |
|---|---|---|---|
| JetCat P160, published fit to measurements | 12.9 | 1.4 | 3.14 |
| JetCat P220, same paper | 13.0 | 2.0 | 3.21 |
| Merlin 200XBL, our cubic in CTU-DFM | 14.7 | 3.5 | 3.15 |
| Xicoy X45, same | 12.5 | 1.4 | 3.01 |
| JetCat P300, same | 11.5 | 0.1 | 3.00 |
| JetCat P100, measured, corrected for altitude | 8.2 | 3.3 | 2.72 |

These use each curve's own endpoints. A maker's idle thrust can be further
off: the P100 measured more at idle than the published 2 N, and with the
published figure the generic curve is up to 5 N below the corrected
measurements.

Two checks on engines that had no part in choosing the cube (added
2026-12-13, second version of this note). Magazine tests of two KingTechs
have a thrust graph; the generic curve got only the endpoints:

| Engine | Worst error, % of full thrust |
|---|---|
| K-45G  | 2.2 |
| K-180G | 1.3 |

Points were read off the graphs. The K-180G one is marked as corrected to
standard conditions.

The P100 measurements were read off a plot, and the altitude correction
(pressure ratio 0.82, for Boulder) is our assumption; the report doesn't
mention one.

Ignoring pressure and temperature costs 10 to 25% on a hot day or at a high
field, so that correction matters more than a better curve. The user and I
therefore left out a per-turbine table of exact values. If one is ever
wanted, it can be an optional extra entry.

## Data to start with

### JetCat

JetCat data sheet dated 2015-07-14, except the P100 idle RPM, which is from
JetCat's web page (sheets say 40, 42 or 44; the measurements had idle at 44).

| Turbine | idleKRPM | idleThrustN | maxKRPM | maxThrustN |
|---|---|---|---|---|
| P20-SX   | 85 | 0.3 | 245 | 24  |
| P60-SE   | 50 | 1   | 165 | 63  |
| P90-RXi  | 35 | 3   | 130 | 105 |
| P100-RX  | 44 | 2   | 154 | 100 |
| P140-RXi | 32 | 6   | 125 | 142 |
| P180-RXi | 32 | 6   | 126 | 175 |
| P200-RX  | 33 | 9   | 112 | 230 |
| P300-RX  | 35 | 14  | 106 | 300 |
| P400-RX  | 30 | 13  | 98  | 395 |

### Merlin (JetsMunt) and Xicoy, makers' figures

| Turbine | idleKRPM | idleThrustN | maxKRPM | maxThrustN |
|---|---|---|---|---|
| Merlin M70XBL  | 50 | 2.8 | 172 | 70  |
| Merlin M100XBL | 42 | 4   | 152 | 100 |
| Merlin M166TS  | 32 | 5.5 | 125 | 166 |
| Merlin M182NG  | 30 | 5.5 | 124 | 178.5 |
| Merlin M200XBL | 30 | 7   | 115 | 200 |
| Merlin M210TS  | 28 | 6   | 122 | 210 |
| Merlin M250XBL | 28 | 7   | 110 | 250 |
| Xicoy X45      | 60 | 1.8 | 225 | 45  |
| Xicoy X95      | 48 | 3.8 | 175 | 95  |
| Xicoy X120     | 40 | 4.3 | 150 | 120 |
| Xicoy X180     | 28 | 4.8 | 122 | 180 |

### KingTech, idle thrust known

| Turbine | idleKRPM | idleThrustN | maxKRPM | maxThrustN | Source |
|---|---|---|---|---|---|
| K-45G  | 55 | 2.5 | 170 | 45.4  | measured, magazine test |
| K-100G | 43 | 3.8 | 142 | 98    | maker's manual |
| K-180G | 35 | 7.6 | 123 | 181.7 | measured, RCJI Aug/Sep 2013 |

### KingTech, no idle thrust published (leave `idleThrustN` out)

From a dealer's list; KingTech's own site could not be read from here.

| Turbine | idleKRPM | maxKRPM | maxThrustN |
|---|---|---|---|
| K-70G4  | 55 | 180 | 69  |
| K-85G4  | 50 | 170 | 84  |
| K-210G4 | 33 | 120 | 206 |
| K-235G4 | 33 | 109 | 230 |
| K-260G4 | 33 | 112 | 255 |
| K-320G4 | 30 | 100 | 314 |
| K-450G4 | 25 | 90  | 441 |

No idle RPM found, so not usable yet (max kRPM, max N): K-45G4 (232, 44),
K-102G4 (160, 98), K-142G4 (130, 140 or 142 depending on the source, 137),
K-160G4 (130, 157), K-180G4 (130, 177). An owner can read the idle RPM off
the telemetry.

## What it is not

It is static thrust. In flight the engine also has to speed up the incoming
air: for a P100 at 50 m/s about 0.23 kg/s * 50 = 11 N at full power, partly
made up by ram pressure. Please label it "static thrust". Airspeed can come
later.

## The files in CTU-DFM/turbines/

Don't read those in JAFO. They are for the Lua app, which wants a cubic in
lbf (`turbineThrustTable`, constant term first) and has no air correction.
Also:

- `XicoyX95.jsn` is a placeholder, all zeros.
- `JetcatP300.jsn` gives 58 lbf at full RPM; rated is 67.
- `Merlin200XBL.jsn` has `7.E-05`, which strict JSON parsers refuse.

CTU-DFM gets bug fixes only now, so it won't take up this format or the
generic curve. The new files are JAFO's own.

## Questions

1. What do you have already, and does this fit it?
2. Where will JAFO get pressure and temperature?

## Sources

- P160 and P220: https://arxiv.org/pdf/2205.08330 (Table V)
- P100 measurements: https://www.colorado.edu/aerospace/sites/default/files/attached-files/ospri_pfr.pdf (Figure 38)
- JetCat data sheet: https://chiefaircraft.com/pub/media/descriptions/pdf/jetcat-data.pdf
- Merlin: https://jets-munt.com/wp-content/uploads/2020/06/User-Manual-M-XBL.pdf and https://jets-munt.com/wp-content/uploads/2022/08/Manual-JM-1.pdf
- Merlin M182NG (added 2026-12-21): https://jets-munt.com/wp-content/uploads/2023/04/Manual-JM-1.8-2023.pdf (v1.8/2023 spec table: 124,000 max, 30,000 idle, 5.5 N idle, nominal 18.2 kg = 178.5 N). The same manual confirms the M210TS row; JetsMunt's shop sells the M210TS as "XM210NG".
- Xicoy: https://www.xicoyturbines.com/X45.html, https://www.xicoyturbines.com/X95.html, https://www.xicoyturbines.com/assets/files/XicoyTurbojetManual.pdf
- KingTech manual: https://kingtechturbine.lu/media/manual/Manual_KingTech20161111.pdf
- K-45G test: http://www.bvmjets.com/images/KingTech/K-45G_Review.pdf
- K-180G test: https://www.rcuniverse.com/forum/attachment.php?attachmentid=1941988&d=1385367620
- KingTech G4 dealer list: http://www.tzimport.com/kingtech-turbine.html
