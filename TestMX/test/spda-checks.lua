--[[
   spda-checks.lua: checks of DFM-SpdA 2.4's logic, on stubs of
   system/form/lcd/io.

   Each case loads DFM-SpdA.lua fresh with its own pSave values, sensor,
   and switch values, runs init and then loop at 20 ms
   steps through a speed profile, and checks what DFM-SpdA announced
   (playFile, playNumber), whether it read a file, when it vibrated, and what its telemetry
   window drew.

   Run from the emulator folder (the one holding Apps/), as run-tests.sh
   does:
      Apps/TestMX/testmx Apps/TestMX/test/spda-checks.lua [-v]
   Exit code: the number of failed checks. -v prints DFM-SpdA's own output.

   Coded by Claude Code with guidance from D. McQueeney
--]]

local APP = "Apps/DFM-SpdA/DFM-SpdA.lua"
local verbose = (arg[1] == "-v")
local realprint, realio = print, io
local results, fails = {}, 0

local function check(name, cond, detail)
   if not cond then fails = fails + 1 end
   results[#results + 1] = (cond and "PASS " or "FAIL ") .. name ..
      ((not cond and detail) and ("  [" .. detail .. "]") or "")
end

local SENSOR_ID = 4242

-- One run. cfg: saved (pSave values), unit (sensor unit), valid,
-- sw/cont (switch values), profile = {{ms, speed}, ...}
-- (speed in the sensor's unit), sensors (list for getSensors), modelText
-- (what io.readall would return, to show the file isn't read)
local function run(cfg)
   local log, draws = {}, {}
   local now = cfg.t0 or -5000 -- the clock can start negative
   local saved = {spdSwitch = "SW", contSwitch = "SC", spdSeId = SENSOR_ID, spdSePa = 3}
   for k, v in pairs(cfg.saved or {}) do saved[k] = v end
   local sensor = {id = SENSOR_ID, param = 3, label = "Speed", unit = cfg.unit or "m/s",
		   value = 0, valid = cfg.valid ~= false}
   local playing = false
   local initForm, window
   local boxes = {}
   _G.FONT_MINI, _G.FONT_BOLD, _G.FONT_BIG, _G.MENU_APPS = 1, 2, 3, 4
   _G.AUDIO_QUEUE, _G.AUDIO_IMMEDIATE = 1, 2
   _G.system = {
      pLoad = function(k, d) if saved[k] ~= nil then return saved[k] end return d end,
      pSave = function(k, v) saved[k] = v end,
      getDeviceType = function() return "DS-24", 0 end,
      getTimeCounter = function() return now end,
      getInputsVal = function(sw)
	 if sw == "SW" then return cfg.sw or 1 end
	 if sw == "SC" then return cfg.cont or -1 end
	 return nil
      end,
      getProperty = function() return "My Model" end,
      getSensors = function()
	 return cfg.sensors or {{label = "Dev", id = SENSOR_ID, param = 0},
				{label = "Other", id = 99, param = 1}, sensor}
      end,
      getSensorByID = function(id, pa)
	 if id == sensor.id and pa == sensor.param then return sensor end
      end,
      isPlayback = function() return playing end,
      playFile = function(f) log[#log + 1] = "file " .. f:match("[^/]+$") end,
      playNumber = function(v, dp, u)
	 log[#log + 1] = string.format("num %s %s", tostring(v), tostring(u))
      end,
      vibration = function(_, p) log[#log + 1] = "vib " .. p end,
      messageBox = function(s) log[#log + 1] = "msg " .. s end,
      registerForm = function(_, _, _, f) initForm = f end,
      registerTelemetry = function(_, _, _, f) window = f end,
   }
   _G.form = setmetatable({
      addSelectbox = function(list, idx) boxes[#boxes + 1] = {list = list, idx = idx} end,
   }, {__index = function() return function() end end})
   _G.lcd = {drawText = function(x, y, s, f) draws[#draws + 1] = {x = x, y = y, s = s, f = f} end}
   _G.io = {readall = function(fn)
      log[#log + 1] = "read " .. fn
      return cfg.modelText
   end}
   _G.json = {decode = function(s)
      if s == "BAD" then error("bad json") end
      return load("return " .. s)()
   end}
   if not verbose then _G.print = function() end end
   local app = dofile(APP)
   local ok, err = pcall(app.init)
   local loopErr
   if ok then
      for _, seg in ipairs(cfg.profile or {}) do
	 for _ = 1, seg[1] / 20 do
	    now = now + 20
	    sensor.value = seg[2]
	    local lok, lerr = pcall(app.loop)
	    if not lok then loopErr = lerr; break end
	 end
	 if loopErr then break end
      end
   end
   draws = {}
   if window then window(150, 68) end
   if initForm then initForm() end
   _G.print = realprint
   return {initError = (not ok) and err or nil, loopError = loopErr, log = log,
	   draws = draws, boxes = boxes, saved = saved}
end

local function dump(log) return table.concat(log, " | ") end
local function has(log, s) for _, l in ipairs(log) do if l == s then return true end end return false end
local function count(log, s)
   local n = 0
   for _, l in ipairs(log) do if l == s then n = n + 1 end end
   return n
end
local function first(log, prefix)
   for _, l in ipairs(log) do if l:sub(1, #prefix) == prefix then return l end end
end

-- 1 the model file DFM-<model>.jsn is no longer read (2.3): the menu's
-- calibration is the only one, whatever the file says
local r = run{modelText = "{pitotCal = 50}", profile = {{2000, 30}}}
check("init and loop with a model file present", not r.initError and not r.loopError,
      tostring(r.initError or r.loopError))
check("model file not read", not first(r.log, "read "), dump(r.log))
check("no calibration announced from the file", not first(r.log, "file airspeed_cal"), dump(r.log))
r = run{saved = {airspeedCal = 90}}
check("menu calibration announced at start", has(r.log, "num 90 %"), dump(r.log))

-- 2 units: by the sensor's own unit, into mph (unitsIdx 1)
r = run{unit = "m/s", profile = {{3000, 44.704}}} -- 100 mph
check("m/s sensor to mph", has(r.log, "num 100 mph"), dump(r.log))
r = run{unit = "km/h", profile = {{3000, 160.934}}} -- 100 mph
check("km/h sensor to mph", has(r.log, "num 100 mph"), dump(r.log))
r = run{unit = "km/h", saved = {unitsIdx = 2}, profile = {{3000, 123}}}
check("km/h sensor in km/h", has(r.log, "num 123 km/h"), dump(r.log))
r = run{unit = "kt.", saved = {unitsIdx = 3}, profile = {{3000, 80}}}
check("kt. sensor in kt.", has(r.log, "num 80 kt."), dump(r.log))
r = run{unit = "xyz", profile = {{3000, 77}}}
check("unknown unit passed through", has(r.log, "num 77 mph"), dump(r.log))
r = run{saved = {unitsIdx = 5}, profile = {{3000, 30}}}
check("ft/s spoken as the JETI unit ft/s", has(r.log, "num 98 ft/s"), dump(r.log))
r = run{saved = {airspeedCal = 90}, unit = "mph", profile = {{3000, 100}}}
check("calibration applied", has(r.log, "num 90 mph"), dump(r.log))

-- 3 telemetry window
r = run{valid = false, profile = {{1000, 40}}}
check("window shows --- with the sensor lost", r.draws[1] and r.draws[1].s == "--- mph",
      r.draws[1] and r.draws[1].s)
r = run{sw = -1, cont = -1, unit = "mph", profile = {{1000, 70}}}
check("window live with both switches off", r.draws[1] and r.draws[1].s == "70 mph",
      r.draws[1] and r.draws[1].s)
check("switches off: no announcement", not first(r.log, "num 70"), dump(r.log))
do
   local rr = run{unit = "mph", profile = {{1000, 70}}}
   check("window shows the speed", rr.draws[1] and rr.draws[1].s == "70 mph", rr.draws[1] and rr.draws[1].s)
   check("window second line Vs0", rr.draws[2] and rr.draws[2].s == "Vs0 45 mph", rr.draws[2] and rr.draws[2].s)
end

-- 4 overspeed hysteresis (max 200 mph: band 10)
r = run{unit = "mph", profile = {{500, 199}, {200, 201}, {200, 199}, {200, 201}, {200, 196},
				   {200, 201}, {200, 189}, {200, 201}}}
check("overspeed once while hovering at max, again after dropping below max - 5%",
      count(r.log, "file overspeed.wav") == 2, dump(r.log))
check("overspeed vibration with each warning", count(r.log, "vib 3") == 2, dump(r.log))

-- 5 stall hysteresis (Vs0 45: band 2.25)
r = run{unit = "mph", profile = {{3000, 80}, {200, 44}, {200, 46}, {200, 44}, {200, 46},
				   {200, 44}, {200, 48}, {200, 44}}}
check("stall once while hovering at Vs0, again after Vs0 + band",
      count(r.log, "file stall_warning.wav") == 2, dump(r.log))
r = run{unit = "mph", profile = {{3000, 40}}}
check("no stall warning before ever above Vref", count(r.log, "file stall_warning.wav") == 0, dump(r.log))

-- 6 switches
r = run{sw = 0.7, unit = "mph", profile = {{3000, 80}}}
check("proportional enable at 0.7 counts as on", has(r.log, "num 80 mph"), dump(r.log))
r = run{sw = 0.3, unit = "mph", profile = {{3000, 80}}}
check("proportional enable at 0.3 counts as off", not first(r.log, "num 80"), dump(r.log))
r = run{sw = -1, cont = 1, unit = "mph", profile = {{5000, 20}}}
check("continuous: calls below Vref/2 every 2 s without unit",
      count(r.log, "num 20 nil") == 3, dump(r.log))

-- 7 sensor menu entry found by ID
r = run{}
check("sensor box shows the saved sensor as Device-> Label",
      r.boxes[1] and r.boxes[1].list[r.boxes[1].idx] == "Dev-> Speed",
      r.boxes[1] and tostring(r.boxes[1].idx))
do
   local devLine = false
   for _, l in ipairs(r.boxes[1] and r.boxes[1].list or {}) do
      if l == "Dev" or l == "Dev-> Dev" then devLine = true end
   end
   check("device's own entry (param 0) not offered", not devLine and #r.boxes[1].list == 3,
	 r.boxes[1] and table.concat(r.boxes[1].list, ", "))
end
-- a device entry chosen before 2.4: no sensor, "..." and "---"
r = run{saved = {spdSePa = 0}, profile = {{3000, 30}}}
check("saved device entry: menu shows ...", r.boxes[1] and r.boxes[1].idx == 1,
      r.boxes[1] and tostring(r.boxes[1].idx))
check("saved device entry: window shows ---", r.draws[1] and r.draws[1].s == "--- mph",
      r.draws[1] and r.draws[1].s)
r = run{saved = {spdSeId = 0, spdSePa = 0}}
check("no sensor chosen: ...", r.boxes[1] and r.boxes[1].idx == 1, r.boxes[1] and tostring(r.boxes[1].idx))

-- 8 Vref 0 from an old setting is raised to 1
r = run{saved = {VrefSpd = 0}, unit = "mph", profile = {{3000, 0.2}}}
check("Vref 0 raised to 1: no alive call at speed 0.2", not first(r.log, "file airspeed_alive"), dump(r.log))

-- 9 automatic mode: long interval at steady speed, first call at once
r = run{unit = "mph", profile = {{30000, 80}}}
check("steady 80 mph: called once in 30 s (40 s max interval)", count(r.log, "num 80 mph") == 1, dump(r.log))
check("airspeed alive once", count(r.log, "file airspeed_alive.wav") == 1, dump(r.log))
r = run{unit = "mph", profile = {{41000, 80}}}
check("steady 80 mph: called again after 40 s", count(r.log, "num 80 mph") == 2, dump(r.log))

-- 10 label and window widths on the DS-24 (fonts measured by FontDump)
local fonts = dofile("Apps/TestMX/fonts.lua")["ds24-508"]
local function width(s, font)
   local w = 0
   for i = 1, #s do w = w + (fonts.w[font][s:byte(i) - 31] or 0) end
   return w
end
_G.io = realio
local src = io.open(APP):read("a")
for label, wid in src:gmatch('addLabel%({label="([^"]+)", width=(%d+)}') do
   check("label fits: " .. label, width(label, "FONT_NORMAL") <= tonumber(wid),
	 width(label, "FONT_NORMAL") .. " > " .. wid)
end
check("window line 1 fits 150 px", width("888 km/h", "FONT_BIG") + 5 <= 150, tostring(width("888 km/h", "FONT_BIG")))
check("window line 2 fits 150 px", width("Vs0 888 km/h", "FONT_MINI") + 5 <= 150)

for _, l in ipairs(results) do print(l) end
print(string.format("%d checks, %d failed", #results, fails))
os.exit(fails)
