--[[
   swt-checks.lua: checks of DFM-SWT 0.8's logic, on stubs of system/form/io.

   Each case loads DFM-SWT.lua fresh with its own pSave values, sensors,
   model file text and TX telemetry, runs init and loop with a simulated
   switch and clock, and checks what DFM-SWT announced (playFile,
   playNumber) and which controls it pulsed. Cases that need two runs with
   different sensors use saved values as an earlier run would have left
   them: TestMitter can't change a model's sensors between runs yet (see
   the to-do in TestMX/README.md).

   Run from the emulator folder (the one holding Apps/), as run-tests.sh
   does, so the de/ and en/ voice folders are found:
      Apps/TestMX/testmx Apps/TestMX/test/swt-checks.lua [-v]
   Exit code: the number of failed checks. -v prints DFM-SWT's own output.

   Coded by Claude Code with guidance from D. McQueeney
--]]

local APP = "Apps/DFM-SWT/DFM-SWT.lua"
local verbose = (arg[1] == "-v")
local realio, realprint = io, print
local results, fails = {}, 0

local function check(name, cond, detail)
   if not cond then fails = fails + 1 end
   results[#results + 1] = (cond and "PASS " or "FAIL ") .. name ..
      ((not cond and detail) and ("  [" .. detail .. "]") or "")
end

-- One run of DFM-SWT. cfg: sensors, modelText, txtele, saved (pSave
-- values), locale, busy (control numbers taken by other apps), t0 (start
-- clock), pick (menu item for press 1), presses, hi/lo (switch values)
local function run(cfg)
   local log, regs = {}, {}
   local now = cfg.t0 or 1000
   local inputVal = -1
   local saved = cfg.saved or {}
   local initForm
   local boxes = {}
   _G.FONT_MINI, _G.FONT_BOLD, _G.MENU_APPS, _G.AUDIO_QUEUE = 1, 2, 3, 4
   _G.DFM_GRat, _G.DFM_Watt = nil, nil
   _G.system = {
      pLoad = function(k, d) if saved[k] ~= nil then return saved[k] end return d end,
      pSave = function(k, v) saved[k] = v end,
      getDeviceType = function() return "DS-24", 1 end, -- 1: emulator paths
      getTimeCounter = function() return now end,
      getInputsVal = function() return inputVal end,
      registerControl = function(k)
	 if cfg.busy and cfg.busy[k] then return nil end
	 regs[#regs + 1] = k
	 return k
      end,
      unregisterControl = function() end,
      setControl = function(k, v) log[#log + 1] = "ctl " .. k .. " " .. v end,
      registerForm = function(_, _, _, f) initForm = f end,
      getLocale = function() return cfg.locale or "en" end,
      getProperty = function() return "x.jsn" end,
      getSensors = function() return cfg.sensors end,
      getSensorByID = function(id, pa)
	 for _, s in ipairs(cfg.sensors) do
	    if s.id == id and s.param == pa then return s end
	 end
      end,
      getTxTelemetry = function() return cfg.txtele end,
      getDateTime = function() return {hour = 14, min = 5, sec = 7} end,
      playFile = function(f) log[#log + 1] = "file " .. f end,
      playNumber = function(v, dp, u)
	 log[#log + 1] = string.format("num %s %s %s", tostring(v), tostring(dp), tostring(u))
      end,
      messageBox = function(s) log[#log + 1] = "msg " .. s end,
   }
   _G.form = setmetatable({addSelectbox = function(_, _, _, cb) boxes[#boxes + 1] = cb end},
      {__index = function() return function() end end})
   _G.io = {readall = function() return cfg.modelText end, open = realio.open, close = realio.close}
   _G.json = {decode = function() error("DFM-SWT 0.8 should not decode the model file") end}
   if not verbose then _G.print = function() end end
   local app = dofile(APP)
   local ok, err = pcall(app.init)
   local function step(ms) for _ = 1, ms / 20 do now = now + 20; app.loop() end end
   if ok then
      step(200)
      if cfg.pick then initForm(1); boxes[1](cfg.pick) end -- press 1's selectbox
      for _ = 1, (cfg.presses or 1) do
	 inputVal = cfg.hi or 1; step(100); inputVal = cfg.lo or -1; step(100)
      end
      step(1000)
   end
   _G.print = realprint
   return {initError = (not ok) and err or nil, log = log, regs = regs, saved = saved}
end

local function sensors(n, unit, value, valid)
   local s = {{label = "Dev", param = 0, id = 77}}
   for i = 1, n do
      s[#s + 1] = {label = "S" .. i, param = i, id = 77, unit = unit or "V",
		   value = value or i, valid = valid ~= false, decimals = 1}
   end
   return s
end

local tx = {txVoltage = 8.1, RSSI = {11, 12, 21, 22, 31, 32}}

-- saved values as DFM-SWT keeps them, press 1 from kind (and the others empty)
local function savedFor(kind)
   local t = {switch = "SA", teleSe = {0,0,0,0}, teleSeId = {0,0,0,0}, teleSePa = {0,0,0,0},
      teleSeUn = {"","","",""}, teleSeUd = {1,1,1,1}, teleSeLs = {"","","",""},
      teleSeLa = {"","","",""}, teleSeDp = {0,0,0,0}, vCtrl = {0,0,0,0}}
   for k, v in pairs(kind) do t[k][1] = v end
   return t
end
local txVoltage = {teleSe = 5, teleSeLa = "SYS.txVoltage", teleSeLs = "txVoltage", teleSeUn = "V", teleSeDp = 2}
local sensorS1 = {teleSe = 3, teleSeId = 77, teleSePa = 1, teleSeLa = "Dev.S1", teleSeLs = "S1", teleSeUn = "m", teleSeUd = 3, teleSeDp = 0}

local function has(log, s) for _, l in ipairs(log) do if l == s then return true end end return false end
local function count(log, prefix)
   local n = 0
   for _, l in ipairs(log) do if l:sub(1, #prefix) == prefix then n = n + 1 end end
   return n
end
local function dump(log) return table.concat(log, " | ") end

-- SYS.txVoltage saved when the model had 2 sensors (list item 5); now it has 3
local r = run{sensors = sensors(3), modelText = "{}", txtele = tx, saved = savedFor(txVoltage)}
check("SYS choice survives an added sensor", has(r.log, "num 8.1 2 V"), dump(r.log))

-- RSSI.rxBA1 with no second receiver (left out of the menu): RSSI[5] = 31.
-- Receiver IDs can be negative in a model file
r = run{sensors = sensors(1), txtele = tx,
   modelText = '{"Global":{"Receiver-ID1":-5,"Receiver-ID2":0,"Rx-ID900":-1728014000}}',
   saved = savedFor{teleSe = 20, teleSeLa = "RSSI.rxBA1", teleSeLs = "rxBA1"}}
check("RSSI read by name with RX2 missing", has(r.log, "num 31 0 "), dump(r.log))

-- a model file that is missing, not JSON, or without Telem-Detect
for _, c in ipairs{{"no model file", nil}, {"a model file that isn't JSON", "BAD"}, {"no Telem-Detect", "{}"}} do
   r = run{sensors = sensors(1), modelText = c[2], txtele = tx}
   check("init with " .. c[1], not r.initError, tostring(r.initError))
end

-- a sensor chosen when it reported m (ft. selected) now reports ft itself
r = run{sensors = sensors(1, "ft", 100), modelText = "{}", txtele = tx, saved = savedFor(sensorS1)}
check("sensor already in ft is not converted again", has(r.log, "num 100 0 ft"), dump(r.log))
r = run{sensors = sensors(1, "m", 100), modelText = "{}", txtele = tx, saved = savedFor(sensorS1)}
check("sensor in m is converted to ft.", has(r.log, "num 328.08 0 ft."), dump(r.log))

-- a lost sensor: the name only, no "zero"
r = run{sensors = sensors(1, "m", 5, false), modelText = "{}", txtele = tx, saved = savedFor(sensorS1)}
check("lost sensor: name, no number", count(r.log, "num ") == 0 and has(r.log, "file /Apps/DFM-SWT/en/S1.wav"), dump(r.log))

-- press 2 had control 2 and press 1 nothing: press 2 keeps control 2
local s = savedFor{}
s.teleSe[2] = 2; s.vCtrl[2] = 2
r = run{sensors = sensors(1), modelText = "{}", txtele = tx, saved = s, presses = 2}
check("function keeps its control number", r.regs[1] == 2 and has(r.log, "ctl 2 1"), dump(r.log))

-- a function press with every control taken: silent, saved as 0 (no hole)
r = run{sensors = sensors(1), modelText = "{}", txtele = tx, saved = savedFor{teleSe = 2},
   busy = {true, true, true, true, true, true, true, true, true, true}}
check("no free control: silent, vCtrl saved as 0",
   count(r.log, "num ") + count(r.log, "file ") == 0 and r.saved.vCtrl[1] == 0, dump(r.log))

-- the clock with seconds (14:05:07)
r = run{sensors = sensors(1), modelText = "{}", txtele = tx,
   saved = savedFor{teleSe = 15, teleSeLa = "SYS.txClock", teleSeLs = "txClock", teleSeDp = 1}}
check("clock with seconds", has(r.log, "num 14 0 nil") and has(r.log, "file /Apps/DFM-SWT/en/txClock05.wav")
   and has(r.log, "file /Apps/DFM-SWT/en/txClock07.wav"), dump(r.log))

-- a switch with reduced travel, and a 3-position switch (middle = released)
for _, c in ipairs{{0.8, -0.8}, {1, 0}} do
   r = run{sensors = sensors(1), modelText = "{}", txtele = tx, hi = c[1], lo = c[2], saved = savedFor(txVoltage)}
   check("press with switch values " .. c[1] .. "/" .. c[2], has(r.log, "num 8.1 2 V"), dump(r.log))
end

-- a clock that starts negative: the function pulse still ends
s = savedFor{teleSe = 2}; s.vCtrl[1] = 1
r = run{sensors = sensors(1), modelText = "{}", txtele = tx, saved = s, t0 = -1100}
check("pulse on and off with a negative clock", has(r.log, "ctl 1 1") and r.log[#r.log] == "ctl 1 -1", dump(r.log))

-- German: txVoltage.wav only in en/; the clock files are in de/; old -1 = no seconds
r = run{locale = "de", sensors = sensors(1), modelText = "{}", txtele = tx, saved = savedFor(txVoltage)}
check("de falls back to en/txVoltage.wav", has(r.log, "file /Apps/DFM-SWT/en/txVoltage.wav"), dump(r.log))
r = run{locale = "de", sensors = sensors(1), modelText = "{}", txtele = tx,
   saved = savedFor{teleSe = 15, teleSeLa = "SYS.txClock", teleSeLs = "txClock", teleSeDp = -1}}
check("de clock uses de/ files, -1 = no seconds", has(r.log, "file /Apps/DFM-SWT/de/txClock05.wav")
   and not has(r.log, "file /Apps/DFM-SWT/de/txClock07.wav"), dump(r.log))

-- picking a sensor in the menu takes its unit (UnitIDX 2 = ft.) from the
-- model file, found by sensor ID and param in the scanned text
local txt = '{"Telem-Detect":{"Data":[{"Type":"Telem-Dx","ID":77,"Param":0,"Label":"Dev","UnitIDX":0},' ..
   '{"Type":"Telem-Dx","ID":77,"Param":1,"Label":"S1","UnitIDX":2}]}}'
r = run{sensors = sensors(1, "m", 100), modelText = txt, txtele = tx, pick = 3, saved = savedFor{}}
check("menu pick takes the model's unit", has(r.log, "num 328.08 1 ft."), dump(r.log))

for _, l in ipairs(results) do print(l) end
print(string.format("DFM-SWT checks: %d run, %d failed", #results, fails))
os.exit(fails)
