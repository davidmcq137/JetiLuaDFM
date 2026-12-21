--[[
   crow-amix-checks.lua: checks of DFM-Crow 1.9 and DFM-Amix 1.6 on stubs
   of system/form/io/lcd.

   Each case loads the app fresh with its own pSave values, saved curve
   file and controls, runs init and loop with scripted stick and switch
   positions, then calls destroy and reads back the curve file the app
   wrote. Controls are evaluated as the emulator does (measured 2026-11-19,
   see UIDriver's evalSwitch): a proportional control in mode "C" reads
   (position + 1) / 2, a switch-evaluated one reads 1 or -1.

   Run from the emulator folder (the one holding Apps/), as run-tests.sh
   does, so the language files are found:
      Apps/TestMX/testmx Apps/TestMX/test/crow-amix-checks.lua [crow.lua amix.lua] [-v]
   The optional paths run the same checks on other copies (e.g. the old
   versions from git). Exit code: the number of failed checks. -v prints
   the apps' own output.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- Lua CJSON: built into the testmx program, or in testmx_c.so (TestMX/build.sh)
-- for a desktop Lua such as CI's, as testmx.lua's cmodule loads it
local cj
do
   -- never a system cjson from package.cpath: it may be built for another Lua
   if package.preload.cjson then cj = package.preload.cjson("cjson") else
      local lib = "Apps/TestMX/" .. (package.config:sub(1, 1) == "\\" and "testmx_c.dll" or "testmx_c.so")
      local open, err = package.loadlib(lib, "luaopen_cjson")
      if not open then error("crow-amix-checks: no cjson (" .. tostring(err) .. ")") end
      cj = open()
   end
end
local CROW, AMIX = "Apps/DFM-Crow/DFM-Crow.lua", "Apps/DFM-Amix/DFM-Amix.lua"
local verbose = false
do
   local paths = {}
   for _, a in ipairs(arg) do
      if a == "-v" then verbose = true else paths[#paths + 1] = a end
   end
   CROW, AMIX = paths[1] or CROW, paths[2] or AMIX
end
local realio, realprint = io, print
local results, fails = {}, 0
local longMsgs = {} -- message boxes over 26 characters

local function check(name, cond, detail)
   if not cond then fails = fails + 1 end
   results[#results + 1] = (cond and "PASS " or "FAIL ") .. name ..
      ((not cond and detail) and ("  [" .. tostring(detail) .. "]") or "")
end

-- a switch item: name, mode ("P", "PC", "S", "SE" ...), position -1..1
local function sw(name, mode, pos)
   return {name = name, mode = mode, pos = pos or -1, activeOn = 1}
end

local function eval(s)
   if s.val then return s.val end -- a raw value the firmware would not give
   local m = s.mode
   if m:find("P") and not m:find("S") and not m:find("E") then
      local v = m:find("I") and -s.pos or s.pos
      if m:find("C") then v = (v + 1) / 2 end
      return v
   end
   local active = s.pos >= s.activeOn - 0.01
   if m:find("I") then active = not active end
   return active and 1 or -1
end

-- one session of an app. cfg: app path, saved (pSave), modelText (curve
-- file or nil), locale, busy (taken control numbers), dev, ctl (named
-- switch items for the pLoad keys)
local function session(cfg)
   local S = {log = {}, ctl = {}, regs = {}, files = {}, errors = {}}
   local now = cfg.t0 or 1000
   local saved = cfg.saved or {}
   S.saved = saved
   local forms, tele = {}, {}
   local function L(s) S.log[#S.log + 1] = s end
   _G.FONT_MINI, _G.FONT_BOLD, _G.MENU_APPS, _G.AUDIO_QUEUE, _G.AUDIO_IMMEDIATE = 1, 2, 3, 4, 5
   _G.system = {
      pLoad = function(k, d) if saved[k] ~= nil then return saved[k] end return d end,
      pSave = function(k, v) saved[k] = v end,
      getDeviceType = function() return cfg.dev or "JETI DS-24", 1 end,
      getTimeCounter = function() return now end,
      getLocale = function() return cfg.locale or "en" end,
      getProperty = function() return "Test Model" end,
      getSwitchInfo = function(s)
	 if not s or s.missing then return nil end
	 local m = s.mode
	 return {label = s.name, mode = m, value = eval(s), assigned = true,
		 proportional = (m:find("P") ~= nil and not m:find("S"))}
      end,
      registerControl = function(k)
	 if (cfg.busy and cfg.busy[k]) or S.regs[k] then return nil end
	 S.regs[k] = true
	 S.regs[#S.regs + 1] = k
	 return k
      end,
      unregisterControl = function() end,
      setControl = function(k, v) S.ctl[k] = v end,
      registerForm = function(_, _, _, f) forms.init = f end,
      registerTelemetry = function(n, _, _, f) tele[n] = f end,
      playFile = function(f) L("file " .. f) end,
      playNumber = function(v) L("num " .. tostring(v)) end,
      playBeep = function() L("beep") end,
      messageBox = function(s)
	 L("msg " .. s)
	 if utf8.len(s) > 26 then longMsgs[#longMsgs + 1] = s end
      end,
   }
   -- the form: remember the callbacks by kind, in order
   local cbs
   _G.form = setmetatable({
      addInputbox = function(_, _, cb) cbs.input[#cbs.input + 1] = cb end,
      addCheckbox = function(_, cb) cbs.check[#cbs.check + 1] = cb end,
      addIntbox = function(_, _, _, _, _, _, cb) cbs.int[#cbs.int + 1] = cb end,
      addSelectbox = function(_, _, _, cb) cbs.select[#cbs.select + 1] = cb end,
      addLink = function(cb) cbs.link[#cbs.link + 1] = cb end,
      addLabel = function(t) cbs.label[#cbs.label + 1] = t.label end,
      reinit = function(sub) if forms.init then S.form(sub) end end,
   }, {__index = function() return function() end end})
   local ren = setmetatable({}, {__index = function() return function() end end})
   _G.lcd = setmetatable({renderer = function() return ren end},
      {__index = function() return function() end end})
   _G.json = {encode = cj.encode, decode = cj.decode}
   _G.io = {
      readall = function(p)
	 if p:find("/C%-") then return cfg.modelText end
	 local f = realio.open(p, "rb")
	 if not f then return nil end
	 local t = f:read("a"); f:close(); return t
      end,
      open = function(p) return {path = p} end,
      write = function(h, s) S.files[h.path] = s; return true end,
      close = function() end,
   }
   if not verbose then _G.print = function() end end
   local app = dofile(cfg.app)
   local ok, err = pcall(app.init)
   S.initError = (not ok) and err or nil
   -- the controls the app read in init are the saved items; tests move
   -- them through S.sw
   function S.loops(n, period)
      for i = 1, n do
	 now = now + (period or 20)
	 local okl, e = pcall(app.loop)
	 if not okl then S.errors[#S.errors + 1] = e; return end
	 if i % 5 == 0 then
	    for _, f in pairs(tele) do
	       local okt, et = pcall(f, 320, 160)
	       if not okt then S.errors[#S.errors + 1] = et; return end
	    end
	 end
      end
   end
   function S.form(sub)
      cbs = {input = {}, check = {}, int = {}, select = {}, link = {}, label = {}}
      S.quiet(); local okf, e = pcall(forms.init, sub); S.loud()
      if not okf then S.errors[#S.errors + 1] = e end
      return cbs
   end
   function S.call(f, ...)
      S.quiet(); local okc, e = pcall(f, ...); S.loud()
      if not okc then S.errors[#S.errors + 1] = e end
   end
   function S.curve()
      S.quiet(); local okd, e = pcall(app.destroy); S.loud()
      if not okd then S.errors[#S.errors + 1] = e end
      for _, t in pairs(S.files) do return cj.decode(t) end
   end
   _G.print = realprint
   S.quiet = function() if not verbose then _G.print = function() end end end
   S.loud = function() _G.print = realprint end
   return S
end

local function has(log, s) for _, l in ipairs(log) do if l == s then return true end end return false end
local function dump(t) return table.concat(t, " | ") end
local function errs(S) return (S.initError and ("init: " .. S.initError) or "") .. dump(S.errors) end
local function clean(S) return not S.initError and #S.errors == 0.0 end
local function run(S, n, period) S.quiet(); S.loops(n, period); S.loud() end
local function fmt(t) local o = {} for i, v in ipairs(t or {}) do o[i] = string.format("%.3g", v) end return "{" .. table.concat(o, ",") .. "}" end

---------------------------------------------------------------------------
-- DFM-Crow (7 points, linear: 0, 16.7, 33.3, 50, 66.7, 83.3, 100)
---------------------------------------------------------------------------

-- controls: crow P4, auto switch SA, elevator P2, reset switch SB
local function crowSession(o)
   o = o or {}
   local c = {crow = sw("P4", o.crowMode or "P", -1), auto = sw("SA", "S", -1),
	      elev = sw("P2", o.elevMode or "P", 0), reset = sw("SB", "S", -1)}
   local saved = o.saved or {}
   saved.crowCtrl = saved.crowCtrl or c.crow
   saved.autoCtrl = saved.autoCtrl or c.auto
   saved.elevCtrl = saved.elevCtrl or c.elev
   saved.resetCtrl = saved.resetCtrl or c.reset
   local S = session{app = CROW, saved = saved, modelText = o.modelText, locale = o.locale,
		     busy = o.busy}
   S.c = c
   return S
end
-- crow position for a curve point x (0..100)
local function crowAt(x) return x / 50 - 1 end

-- 1. crow slider in "C" mode, retracted: point 1, no learning, no offset
local S = crowSession{crowMode = "PC"}
S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 50)
local cv = S.curve()
check("Crow: C-mode crow retracted = point 1, no offset",
   clean(S) and (S.ctl[5] or 0) == 0.0 and cv.trimCurveY[4] == 0.0, errs(S) .. " ctl " .. tostring(S.ctl[5]) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 2. crow slider in "C" mode at full: learns at the top point
S = crowSession{crowMode = "PC"}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
cv = S.curve()
check("Crow: C-mode crow full = top point learns",
   clean(S) and cv.trimCurveY[7] > 0 and cv.trimCurveY[4] == 0.0, errs(S) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 3. elevator stick in "C" mode, centred: no learning
S = crowSession{elevMode = "PC"}
S.c.crow.pos = crowAt(50); S.c.auto.pos = 1; S.c.elev.pos = 0
run(S, 50)
cv = S.curve()
check("Crow: C-mode elevator centred learns nothing",
   clean(S) and cv.trimCurveY[4] == 0.0 and (S.ctl[5] or 0) == 0.0, errs(S) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 4. passing through points with auto on and the stick centred sets nothing;
-- a correction at point 3 sets point 3 only, and the points above follow it
S = crowSession{saved = {announcePoints = "true"}}
S.c.auto.pos = 1
for i = 0, 30 do S.c.crow.pos = -1 + i / 15; run(S, 1) end -- sweep up, stick centred
S.c.crow.pos = crowAt(33.3); S.c.elev.pos = 0.4; run(S, 10)
S.c.elev.pos = 0
S.log = {}
for i = 0, 30 do S.c.crow.pos = -1 + i / 15; run(S, 1) end -- sweep again
cv = S.curve()
check("Crow: passing through does not set points",
   clean(S) and fmt(cv.trimCurveU) == "{1,0,1,0,0,0,0}", errs(S) .. " U " .. fmt(cv and cv.trimCurveU))
check("Crow: unset points above follow the set one",
   cv and cv.trimCurveY[3] > 0 and cv.trimCurveY[7] == cv.trimCurveY[3] and cv.trimCurveY[2] == 0.0,
   " Y " .. fmt(cv and cv.trimCurveY))
check("Crow: unset points still announced on the second pass",
   has(S.log, "file /Apps/DFM-Crow/en-4.wav") and has(S.log, "file /Apps/DFM-Crow/en-6.wav")
      and not has(S.log, "file /Apps/DFM-Crow/en-2.wav"), dump(S.log))

-- 5. Lua control number: kept when free, moved with a warning when taken
S = crowSession{saved = {acvCtrl = 7}}
check("Crow: ACV keeps last session's number", S.regs[1] == 7 and S.saved.acvCtrl == 7, dump(S.regs))
S = crowSession{saved = {acvCtrl = 5}, busy = {[5] = true}}
check("Crow: ACV moved -> warning and saved", S.regs[1] == 6 and S.saved.acvCtrl == 6 and
   has(S.log, "msg Crow: ACV now Lua 6"), dump(S.regs) .. " / " .. dump(S.log))
S = crowSession{}
check("Crow: first start takes 5, no warning", S.regs[1] == 5 and S.saved.acvCtrl == 5 and
   not has(S.log, "msg Crow: ACV now Lua 5"), dump(S.regs))

-- 6. a damaged curve file: a new curve, no Lua error
for _, t in ipairs{{"empty", ""}, {"cut short", '{"tPoints":7,"trimCurveX":[0,16'},
		   {"wrong length", '{"tPoints":7,"trimCurveX":[0,50,100],"trimCurveY":[0,5,9],"trimCurveU":[1,1,1]}'}} do
   S = crowSession{modelText = t[2]}
   S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
   run(S, 20)
   cv = S.curve()
   check("Crow: " .. t[1] .. " curve file -> new curve", clean(S) and cv and #cv.trimCurveY == 7, errs(S))
end

-- 7. a TX language with no language file: English voice files
S = crowSession{locale = "fr"}
S.c.crow.pos = 0; S.c.auto.pos = 1
run(S, 5)
check("Crow: fr falls back to en-auto_crow.wav", clean(S) and has(S.log, "file /Apps/DFM-Crow/en-auto_crow.wav"),
   errs(S) .. dump(S.log))

-- 8. clearing every control in the menu: no Lua error, offset back to 0
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
local before = S.ctl[5]
local f = S.form(1)
for _, cb in ipairs(f.input) do S.call(cb, nil) end
run(S, 5)
check("Crow: controls cleared in menu, no error", clean(S) and #f.input == 4, errs(S))
check("Crow: crow cleared -> offset 0", before and before > 0 and S.ctl[5] == 0.0, tostring(before) .. " -> " .. tostring(S.ctl[5]))

-- 9. changing point spacing resets the curve
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
f = S.form(2)
S.call(f.select[1], 2) -- point spacing: Log
cv = S.curve()
check("Crow: spacing change resets the curve", clean(S) and cv.trimCurveY[7] == 0.0 and cv.trimCurveX[2] < 16,
   errs(S) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 10. the reset switch still resets (auto off)
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
S.c.auto.pos = -1; S.c.reset.pos = 1
run(S, 5)
cv = S.curve()
check("Crow: reset switch zeroes the curve", clean(S) and cv.trimCurveY[7] == 0.0 and has(S.log, "msg Crow: Curve reset"),
   errs(S) .. dump(S.log))

-- 11. an elevator control the TX can't report: no Lua error
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.missing = true
run(S, 20)
check("Crow: elevator info missing, no error", clean(S), errs(S))

-- 12. a logical switch as crow control is kept (saved) after the warning
S = crowSession{}
f = S.form(1)
local lsw = sw("L2", "SE", 1)
S.call(f.input[1], lsw)
check("Crow: logical switch crow is saved", clean(S) and S.saved.crowCtrl == lsw and
   has(S.log, "msg Crow: Needs proportional"), errs(S))

-- 13. a manual trim control saved by a pre-1.0 version does nothing
S = crowSession{saved = {trimCtrl = sw("P5", "P", 1)}}
S.c.crow.pos = 0
run(S, 30)
cv = S.curve()
check("Crow: old saved trim control ignored", clean(S) and cv.trimCurveY[4] == 0.0, errs(S) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 14. normal learning: output follows the curve (Y 100 -> +0.5)
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 1
run(S, 100)
check("Crow: learning limits at +100 -> control +0.5", clean(S) and math.abs(S.ctl[5] - 0.5) < 1e-6, tostring(S.ctl[5]))

-- 15. a small correction (under 1 per loop) sets the point too
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.05
run(S, 5)
cv = S.curve()
check("Crow: small correction sets the point", clean(S) and cv.trimCurveU[7] == 1 and cv.trimCurveY[7] > 0,
   errs(S) .. " U " .. fmt(cv and cv.trimCurveU) .. " Y " .. fmt(cv and cv.trimCurveY))

-- 16. the reset switch with auto on: curve kept, one message
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
S.c.elev.pos = 0; S.c.reset.pos = 1
run(S, 10)
local nmsg = 0
for _, l in ipairs(S.log) do if l == "msg Crow: Auto on: no reset" then nmsg = nmsg + 1 end end
cv = S.curve()
check("Crow: reset with auto on -> kept, one message", clean(S) and cv.trimCurveY[7] > 0 and nmsg == 1, errs(S) .. dump(S.log))

-- 17. German: the reset texts the right way round, messages fit
S = crowSession{locale = "de", busy = {[5] = true}, saved = {acvCtrl = 5}}
S.c.crow.pos = 1; S.c.auto.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
S.c.auto.pos = -1; S.c.reset.pos = 1
run(S, 3)
check("Crow de: reset message", has(S.log, "msg Crow: Kurve zurückgesetzt") and has(S.log, "msg Crow: ACV jetzt Lua 6"), dump(S.log))

-- 18. learning follows time, not loop() calls: 1 s of up elevator at
-- 20 ms and at 50 ms loops learns the same (rate 300, stick 0.2: 0.6 per
-- 20 ms (loopRef), so 30 per second)
local learned = {}
for _, per in ipairs{20, 50} do
   S = crowSession{}
   S.c.crow.pos = 1; S.c.auto.pos = 1
   run(S, 5, per)                           -- settle at the top point
   S.c.elev.pos = 0.2; run(S, 1000 / per, per); S.c.elev.pos = 0
   cv = S.curve()
   learned[per] = cv and cv.trimCurveY[7] or -1
end
check("Crow: same learning at 20 and 50 ms loops", math.abs(learned[20] - 30) < 0.01 and
   math.abs(learned[50] - 30) < 0.01, learned[20] .. " / " .. learned[50])

-- 19. a 1 s stall (another app's long call) adds no more than 100 ms
S = crowSession{}
S.c.crow.pos = 1; S.c.auto.pos = 1
run(S, 5)
S.c.elev.pos = 0.2; run(S, 1, 1000)
cv = S.curve()
check("Crow: a 1 s gap learns only 100 ms worth", clean(S) and math.abs(cv.trimCurveY[7] - 3.0) < 0.01,
   errs(S) .. " Y7 " .. tostring(cv and cv.trimCurveY[7]))

-- 20. the settings page shows the loop period, average/max, as it was
-- when the app menu opened; going back to the main page and in again
-- (slow menu loops meanwhile) doesn't change it
S = crowSession{}
run(S, 50, 30)
S.form(1)
run(S, 10, 90)
f = S.form(2)
local function shownIn(fm) for _, l in ipairs(fm.label) do if l:find("ms$") then return l end end end
local shown = shownIn(f)
S.call(f.link[1]) -- back to main menu
run(S, 10, 90)
local shown2 = shownIn(S.form(2))
check("Crow: settings page shows loop period at menu open", shown == "30/30 ms" and shown2 == "30/30 ms",
   tostring(shown) .. " / " .. tostring(shown2))

---------------------------------------------------------------------------
-- DFM-Amix (9 points, two-sided: -100, -75 ... 100, centre point 5)
---------------------------------------------------------------------------

-- controls: rudder P1 (main), ele on/off SA, elevator P2, ail on/off SB, aileron P3
local function amixSession(o)
   o = o or {}
   local c = {main = sw("P1", o.mainMode or "P", 0), autoE = sw("SA", "S", -1),
	      elev = sw("P2", o.elevMode or "P", 0), autoA = sw("SB", "S", -1),
	      ail = sw("P3", "P", 0)}
   local saved = o.saved or {}
   saved.crowCtrl = c.main; saved.autoEleCtrl = c.autoE; saved.elevCtrl = c.elev
   saved.autoAilCtrl = c.autoA; saved.ailCtrl = c.ail
   local S = session{app = AMIX, saved = saved, modelText = o.modelText, locale = o.locale,
		     busy = o.busy}
   S.c = c
   return S
end
local function sumAbs(t) local s = 0 for _, v in ipairs(t or {}) do s = s + math.abs(v) end return s end

-- 1. rudder in "C" mode, centred: centre point, no learning
S = amixSession{mainMode = "PC"}
S.c.autoE.pos = 1; S.c.elev.pos = 0.5
run(S, 50)
cv = S.curve()
check("Amix: C-mode rudder centred learns nothing", clean(S) and sumAbs(cv.trimCurveE) == 0.0,
   errs(S) .. " E " .. fmt(cv and cv.trimCurveE))

-- 2. rudder in "C" mode, full left: learns at point 1
S = amixSession{mainMode = "PC"}
S.c.main.pos = -1; S.c.autoE.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
cv = S.curve()
check("Amix: C-mode rudder full left = point 1 learns", clean(S) and cv.trimCurveE[1] > 0 and cv.trimCurveE[9] == 0.0,
   errs(S) .. " E " .. fmt(cv and cv.trimCurveE))

-- 3. clearing the elevator on/off switch stops elevator learning
S = amixSession{}
S.c.main.pos = 1; S.c.autoE.pos = 1; S.c.autoA.pos = 1; S.c.elev.pos = 0.5
run(S, 10)
f = S.form(1)
S.call(f.input[2], nil) -- Automix Ele on/off control cleared
local cvA = S.curve()
run(S, 30)
cv = S.curve()
check("Amix: cleared ele on/off switch stops learning", clean(S) and cv.trimCurveE[9] == cvA.trimCurveE[9]
   and cv.trimCurveE[9] > 0, errs(S) .. " " .. fmt(cvA and cvA.trimCurveE) .. " -> " .. fmt(cv and cv.trimCurveE))

-- 4. passing through points does not set them
S = amixSession{}
S.c.autoE.pos = 1
S.c.main.pos = 0.5; S.c.elev.pos = 0.4; run(S, 10) -- correct at point 7
S.c.elev.pos = 0
for i = 0, 20 do S.c.main.pos = i / 20; run(S, 1) end
cv = S.curve()
check("Amix: passing through does not set points", clean(S) and fmt(cv.trimCurveUE) == "{0,0,0,0,1,0,1,0,0}",
   errs(S) .. " UE " .. fmt(cv and cv.trimCurveUE))
check("Amix: unset points beyond follow the set one", cv and cv.trimCurveE[9] == cv.trimCurveE[7] and cv.trimCurveE[7] > 0,
   " E " .. fmt(cv and cv.trimCurveE))

-- 5. Lua control numbers kept / moved
S = amixSession{saved = {acvEleCtrl = 7, acvAilCtrl = 8}}
check("Amix: AME/AMA keep last session's numbers", S.regs[1] == 7 and S.regs[2] == 8, dump(S.regs))
S = amixSession{saved = {acvEleCtrl = 7, acvAilCtrl = 8}, busy = {[7] = true}}
check("Amix: AME moved -> warning, AMA kept", S.saved.acvEleCtrl ~= 7 and S.saved.acvAilCtrl == 8 and
   has(S.log, "msg Amix: AME now Lua " .. tostring(S.saved.acvEleCtrl)), dump(S.regs) .. " / " .. dump(S.log))
S = amixSession{}
check("Amix: first start takes 5 and 6", S.regs[1] == 5 and S.regs[2] == 6, dump(S.regs))

-- 6. damaged curve file
for _, t in ipairs{{"empty", ""}, {"cut short", '{"jsnVersion":1.2,"tPoints":9,"trimCurveX":[0,1'}} do
   S = amixSession{modelText = t[2]}
   S.c.main.pos = 1; S.c.autoE.pos = 1; S.c.elev.pos = 0.5
   run(S, 20)
   cv = S.curve()
   check("Amix: " .. t[1] .. " curve file -> new curve", clean(S) and cv and #cv.trimCurveE == 9, errs(S))
end

-- 7. language fallback
S = amixSession{locale = "fr"}
S.c.main.pos = 0.5; S.c.autoE.pos = 1
run(S, 5)
check("Amix: fr falls back to en-auto_mix.wav", clean(S) and has(S.log, "file /Apps/DFM-Amix/en-auto_mix.wav"),
   errs(S) .. dump(S.log))

-- 8. clearing every control in the menu
S = amixSession{}
S.c.main.pos = 1; S.c.autoE.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
f = S.form(1)
for _, cb in ipairs(f.input) do S.call(cb, nil) end
run(S, 5)
check("Amix: controls cleared in menu, no error, offsets 0", clean(S) and #f.input == 5 and S.ctl[5] == 0.0 and S.ctl[6] == 0.0,
   errs(S) .. " " .. tostring(S.ctl[5]))

-- 9. a main control value past -1 (not from the firmware, but cheap to survive)
S = amixSession{}
S.c.main.val = -1.2; S.c.autoE.pos = 1; S.c.elev.pos = 0.5
run(S, 20)
check("Amix: main control past -100% no error", clean(S), errs(S))

-- 10. aileron learning only, elevator unassigned (Harry's 1.3 crash)
S = amixSession{}
S.saved.elevCtrl = nil
S = session{app = AMIX, saved = {crowCtrl = sw("P1", "P", 1), autoAilCtrl = sw("SB", "S", 1), ailCtrl = sw("P3", "P", 0.5)}}
run(S, 20)
cv = S.curve()
check("Amix: aileron only, no elevator control", clean(S) and cv.trimCurveA[9] > 0, errs(S))

-- 11. a small correction (under 1 per loop) sets the point too
S = amixSession{}
S.c.main.pos = 1; S.c.autoE.pos = 1; S.c.elev.pos = 0.05
run(S, 5)
cv = S.curve()
check("Amix: small correction sets the point", clean(S) and cv.trimCurveUE[9] == 1 and cv.trimCurveE[9] > 0,
   errs(S) .. " UE " .. fmt(cv and cv.trimCurveUE))

-- 12. German labels and window titles from de.jsn
S = amixSession{locale = "de"}
f = S.form(1)
check("Amix de: init and form", clean(S) and #f.input == 5, errs(S))

-- 13. Amix learning follows time too, elevator and aileron
learned = {}
for _, per in ipairs{20, 50} do
   S = amixSession{}
   S.c.main.pos = 1; S.c.autoE.pos = 1; S.c.autoA.pos = 1
   run(S, 5, per)
   S.c.elev.pos = 0.2; S.c.ail.pos = -0.2; run(S, 1000 / per, per)
   cv = S.curve()
   learned[per] = cv and math.abs(cv.trimCurveE[9] - 30) < 0.01 and math.abs(cv.trimCurveA[9] + 30) < 0.01
   learned[per .. "v"] = cv and (cv.trimCurveE[9] .. "," .. cv.trimCurveA[9]) or "-"
end
check("Amix: same learning at 20 and 50 ms loops", learned[20] and learned[50],
   learned["20v"] .. " / " .. learned["50v"])

check("all message boxes fit 26 characters", #longMsgs == 0, table.concat(longMsgs, " | "))
for _, l in ipairs(results) do print(l) end
print(string.format("DFM-Crow/DFM-Amix checks: %d run, %d failed", #results, fails))
os.exit(fails)
