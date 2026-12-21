# Handoff: renaming and deleting DFM-InsP pilot variables

Written 2026-12-20 in the Linux session on DFM-InsP, for the JAFO session on
the Mac (dfmBleApp), which ports pilot variables to Swift. Branch `dev`,
commit 51d8e52, DFM-InsP 0.95.1221b. Please make JAFO behave the same way.

## The bug (found by you while porting, 2026-11-26)

Renaming a pilot variable changed only its name. Expressions that used the
old name then referred to nothing. Deleting a variable that others used was
allowed, with the same result: a Lua variable using it failed and then
read **0** (it looked like a real value), and a gauge using it showed no
value.

## What InsP does now

Code: `DFM-InsP/DFM-InsP.lua`, the helpers after `lua.env` (`namePattern`,
`nameUsers`, `badVariableName`, `renameVariable`), `changedVariableName`,
and the delete key (KEY_2) on the Lua variables form.

**Where a name is used:** the expression (`luastring[1]`) of every other
variable whose source is Lua, and of every gauge on every panel whose
`dataSrc` is "Lua". A use is the name as a whole word: Lua's frontier
pattern `%f[%w_]name%f[^%w_]`, so `S1` is not part of `S10`, and
`minV('S1')` counts (the quotes are word boundaries). A variable's own
expression isn't counted.

**Rename:**
1. If the new name equals the old one: nothing.
2. Refused, name unchanged, message "InsP: not a valid name": not
   `^[A-Za-z_][A-Za-z0-9_]*$` (e.g. `my v`, `1x`).
3. Refused, message "InsP: name in use": another variable's name; any name
   in the expression environment (`string math table print tonumber tostring
   pairs require ipairs type abs sqrt getSensorByID minV maxV avgV`), `val`,
   `_ptr`, a Lua keyword, or a function module's name (with or without its
   trailing "(").
4. Otherwise every use is replaced with the new name (whole words), one
   console line per change, then the name is set.

Not changed by a rename, only reported on the console: panel text that
shows a variable (`'name'`, `'name.1'`, `luaE:`/`luaS:` text) comes from
the website's panel file, and reloading the panel would undo an edit.
Extensions that look a variable up by name (GlideRatio needs "vario") are
not changed either. Log entries are registered by name when the app starts,
so a renamed variable appears in logs under the new name only after a
restart.

**Delete:** refused while anything uses the variable. The message names the
first user, "InsP: vario used by ratio" or "InsP: T1 used by a gauge", and
every user is printed to the console. An unused variable is deleted as
before.

**Expression editor:** a variable is no longer offered its own name.

## Also in 1221b (in case JAFO draws gauges the same way)

A gauge given a value without going through InsP's gauge edit form had no
`minWarn`/`maxWarn`, and InsP stopped ("attempt to compare nil with
number"). They now default to the gauge's `min` and `max`, as the edit
form sets them.

## Test

`DFM-InsP/UIDriver/var-refs.jsn`, fixture `TestMX/fixtures/insp-vars`:
spd and vario (sensors), ratio = spd / vario, S1 = spd * 2, S10 = S1 + 1,
S2 = S10 - S1, and a gauge with input S1 / 2. It renames S1 to T1 (S10 and
S2 become "T1 + 1" and "S10 - T1", the gauge "T1 / 2", values unchanged),
tries spd, abs, "my v" and 1x for vario (all refused), deletes vario and T1
(refused), then S2 and S10 (deleted), then T1 again (refused: the gauge).
Those cases could serve as JAFO's own tests.

## Please reply

In `Docs/handoff-insp-var-refs-reply.md`, if JAFO can't or shouldn't
match any of this (for example the reserved names, if JAFO's expression
environment differs).
