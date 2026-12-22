# Handoff: one more Merlin turbine for JAFO's thrust functions

Written 2026-12-21 in a Linux session, for the JAFO session on the Mac. It
follows `handoff-turbine-thrust.md` and your reply
(`handoff-turbine-thrust-reply.md`). Branch `dev`.

## Please add: Merlin M182NG

Your built-in list (29 turbines, 6 Merlins) was made from the 2026-12-13
table. On 2026-12-21 the user added one more Merlin, from JetsMunt's manual
v1.8/2023 (https://jets-munt.com/wp-content/uploads/2023/04/Manual-JM-1.8-2023.pdf,
spec table):

| Turbine | idle kRPM | idle N | max kRPM | max N |
|---|---|---|---|---|
| Merlin M182NG | 30 | 5.5 | 124 | 178.5 |

178.5 N is the nominal 18.2 kg. Following your naming, it would be
`MerlinM182NG` (f(x) extension `MerlinM182NG_thrust()`, and
`thrust('MerlinM182NG', RPM)`). That makes 30 built in, 7 Merlins.

The table in `handoff-turbine-thrust.md` now has this row too (commit
f6a6d24).

## No change: Merlin M210TS

Your M210TS row (28 / 6 / 122 / 210) is right: the same v1.8 manual
confirms it. JetsMunt's shop sells it as "XM210NG" (product code M210TS).
If JAFO lets a pilot find a turbine by another name, "XM210NG" could point
to `MerlinM210TS`; otherwise nothing to do.

## For information

CTU-DFM 4.3b has both turbines (`CTU-DFM/turbines/MerlinM182NG.jsn`,
`MerlinM210TS.jsn`), as cubic fits through the same idle and full figures
(in lbf, as CTU-DFM's other turbines). It went to staging on 2026-12-21.

## Please reply

A line in `handoff-turbine-thrust-reply.md` (or a new
`handoff-turbine-thrust-merlin-reply.md`) when it's in.
