--[[

   SensorE.lua

   See SensorE.txt for a full description.

   Usage: 

   This is a stand-alone lua app intended to be run on the Jeti
   DC/DS-24 emulator. It creates a set of software "virtual sensors"
   that are specified in a json file sensorEmulator.jsn. It is
   expected that individual copies of this jsn file will exist in
   various app directories. Thus an indirection convention is employed
   with a file Apps/SensorE.jsn.  This file contains the directory in
   which to find sensorEmulator.jsn. You are of course free to specify
   configDir to be Apps which puts the config file in the directory
   with all the lua apps.

   If Apps/SensorE.jsn does not exist, or has no configDir, SensorE uses
   its own sample config in Apps/SensorE/SensorE/ (configDir "SensorE")

   Start this app first, and then when subsequent apps are started they
   will have their system telemetry routines redirected to the
   emulator.

   The config is loaded, and the simulation started, by the first
   system.getSensors() call. Later calls only return the list, as on a TX,
   unless the folder or the files have changed. To start the simulation
   again, restart SensorE.

   System routines replaced are:

      system.getSensors() 
      system.getSensorByID()
      system.getSensorValueByID() 
      system.playFile()
      system.playNumber() 
      system.vibration()
      system.getDateTime()
      system.getTime()

   The emulator's own getDateTime() always gives 2012-03-01 12:22 and its
   clock can't be set, so SensorE supplies the TX time (see "Clock" below;
   by default the PC's). Time and date sensors (type 5) get UTC, or the
   time of "gpsZone".

   The capability to use lua code in the virtual sensors is inspired
   by Jeti's V-sensor.lua app

   Test driver API (system.SensorE, used by UIDriver.lua). Nothing
   changes unless these are called; holding switch SI still freezes
   time as before.

      getState()        {t, paused, stepsPending, x, y, lat, lon, held,
                         xp, yp, heading, zp, pitch, course, configDir,
                         field, gps}; course is the true course over
                         ground of the last step (undelayed, see latencyMs
                         in the GPS config)
                         x, y: the last position before trueDir rotation
      pause(on)         freeze (true) or resume time AND the GPS
                         simulator (xString etc. stop stepping)
      step(n)           while paused: run the GPS simulator n more steps,
                         each one GPSMINMS (200 ms) of simulated time
      setTime(sec)      set t; the GPS path is re-evaluated once
      setPosition(x, y) hold the GPS output at x, y (same units and frame
                         as xString/yString); setPosition(nil) releases
      setPosition({lat=, lon=[, north=, east=]})  hold it at a lat/lon,
                         optionally offset north/east in metres. Pass
                         lat/lon as strings ("41.340050") for full
                         precision; getState() then reports the matching
                         x, y. getState also has latStr/lonStr
      setVars(tbl)      set any of xp, yp, heading, zp, pitch, or a
                         variable of the GPS config's "vars" (the
                         persistent simulator state); the position is
                         re-encoded without stepping
      setField(f)       choose the GPS origin field by name or index, as
                         on SensorE's form
   The functions return true, or false and a message.
   sensorEmulatorGPS.jsn can declare extra state variables for the
   simulator, each with a start value and a formula evaluated once per
   GPS step, like hString:
      "vars": {"r1": {"init": 0, "step": "r1 + (O1(-25,25) - r1) * 0.15"},
               "r2": {"init": 0, "step": "r2 + (r1 - r2) * 0.15"}}
   All formulas of a step see the values of the previous step. The
   variables are visible to every formula and sensor (luaExp) by name and
   in getState().vars. (Coded by Claude Code with guidance from
   D. McQueeney, 2026-12-05, for DFM-Rscu's turn-lag model.)
   sensorEmulatorGPS.jsn can give the origin as strings too:
      "lat0s": "41.340050", "lon0s": "-74.430933"
   These are used instead of lat0/lon0 when both are present: json.decode
   makes numbers float32 on JETI (0.2-0.3 m off), and gps.newPoint takes
   strings at full precision. lat0/lon0 can then be left out.
   gps.getPosition returns what a TX gets from a real EX GPS sensor: the
   position on the 0.001-minute grid of the sensor value (about 1.9 m
   N-S, 1.4 m E-W at 41 N), so flight paths drawn from it are as jagged
   as on a TX. "exPrecision": false in sensorEmulatorGPS.jsn gives the
   simulator's exact point instead. getState's lat/lon and latStr/lonStr
   are always the exact (simulated) position.
   If system.UIDriver.sensorConfig is set, it is used as the configDir
   instead of SensorE.jsn's. UIDriver sets it to the target app's
   config.jsn "sensorConfig", else to Apps/<App>/SensorE when that has a
   config, else to SensorE's own Apps/SensorE/SensorE. Only SensorE run
   without UIDriver (an app opened by hand) uses SensorE.jsn's configDir.

   Where the config lives: each app keeps its own in Apps/<App>/SensorE/
   (sensorEmulator.jsn, sensorEmulatorGPS.jsn), next to its UIDriver/
   folder. A variant is a subfolder holding only the files that differ,
   e.g. Apps/DFM-Rscu/SensorE/maps/sensorEmulatorGPS.jsn: a file missing
   from a subfolder of a SensorE folder is read from that SensorE folder.
   A configDir (SensorE.jsn's or UIDriver's) is either a path from the
   emulator root ("Apps/DFM-Rscu/SensorE/maps", "Apps", any folder) or
   short: "DFM-Rscu" means Apps/DFM-Rscu/SensorE and "DFM-Rscu/maps"
   Apps/DFM-Rscu/SensorE/maps. So DFM-Maps can fly with Rscu's flight
   simulation: "sensorConfig": "DFM-Rscu" in DFM-Maps/UIDriver/config.jsn.

   Bug fixes:

   01/14/2023 added check for valGPS to getPosition - Frank Scnreiber reported

----------------------------------------------------------------------------

   Released under MIT-license

   Copyright (c) 2019 DFM

   Permission is hereby granted, free of charge, to any person
   obtaining a copy of this software and associated documentation
   files (the "Software"), to deal in the Software without
   restriction, including without limitation the rights to use, copy,
   modify, merge, publish, distribute, sublicense, and/or sell copies
   of the Software, and to permit persons to whom the Software is
   furnished to do so, subject to the following conditions:
   
   The above copyright notice and this permission notice shall be
   included in all copies or substantial portions of the Software.
   
   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
   EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
   MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
   NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS
   BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
   ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
   CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
   SOFTWARE.

----------------------------------------------------------------------------

--]]

-- detect read or write to global .. will have to handle intentional globals at some point...

---[[


local sensorE_Global = {emulator_init=true, emulator_vibration=true, emulator_playFile=true,
		  emulator_playNumber=true, emulator_getSensors=true,
		  emulator_getSensorValueByID=true,emulator_getSensorByID=true,
		  emulator_init=true, emulator_getPosition=true, emulator_playBeep=true}


--setmetatable(_G, {
--		__newindex = function (t, n, v)
--		   if not sensorE_Global[n] then
--		      print("SensorE: Write to undeclared variable ".."<"..n..">")
--		      rawset(t, n, v)
--		   else
--		      rawset(t, n, v)
--		   end
--		   
--		end,
--		__index = function (_, n)
--		   if not sensorE_Global[n] then
--		      print("SensorE: Read from undeclared variable ".."<"..n..">")
--		   end
--		end,
--})
--]]
local appName="Sensor Emulator"
--local appShort="SensorE"
--local appDir=appShort.."/"
local appVersion="1.00"
local appAuthor="DFM"

local sensorTbl={}
local sensorCache={}
local activeSensors={}
local GPSparms
local coslat0
local lastGPScalc=0
local GPSMINMS = 200
local latVal
local lonVal
local latDecimals
local lonDecimals
local time0, timeW
local saveSwitch={}
local switchSeq
local geo = {}
local fieldnames = {}
local fieldIdx
local persistXP, persistYP, persistHH
local persistCRS            -- course over ground of the last GPS step
-- "latencyMs" in the GPS config: the sensor reports the position and
-- course of that long ago (in GPS steps of GPSMINMS), like a real GPS
-- and its telemetry. Harry's logs (2026-11-26) put his GPS-Log course
-- about 0.5 s behind his receiver's roll angle
local gpsQueue = {}
local pubCRS                -- the course the sensor reports (delayed)
local persistZP, persistPP
local persistVars = {}      -- the GPS config's "vars": name -> value

-- test driver control (system.SensorE)
local paused = false       -- time and the GPS simulator are frozen
local stepsPending = 0     -- simulator steps asked for while paused
local forceGPS = false     -- re-encode the GPS position without stepping
local evalGPS = false      -- re-evaluate the GPS strings once (after setTime)
local holdXY               -- {x, y} from setPosition
local lastX, lastY         -- last position before trueDir rotation
local configDirUsed

local function rotateXY(x, y, rotation)
   local sinShape, cosShape
   sinShape = math.sin(rotation)
   cosShape = math.cos(rotation)
   return (x * cosShape - y * sinShape), (x * sinShape + y * cosShape)
end

local function triangleWave(T)
   local t
   t = T % 1
   if t <= 0.25 then
      return 4*t
   elseif t > 0.25 and t < 0.75 then
      return 1-4*(t-0.25)
   else
      return -1+4*(t-.75)
   end
end

local function squareWave(T)
   local t
   t = T % 1
   if t <= 0.5 then return 1 else return -1 end
end

local function timeSequencer(T, seq)
   local t, tn, ti
   t = T % 1
   if seq and #seq ~= 0 then
      tn = 1 / #seq
      ti = math.floor(t / tn)
   else
      return 0
   end
   return(seq[ti+1])
end

local function switchSequencer(sw, seq)
   local s
   if #seq < 1 then return 0 end
   s = system.getInputs(sw)
   if not s then return 0 end
   if s ~= saveSwitch[sw] then
      saveSwitch[sw] = s
      switchSeq = switchSeq + 1
      if switchSeq > #seq then switchSeq = 1 end
   end
   return seq[switchSeq]
end

local function sinPerOne(T) -- sin with period 1
   local t
   t = T * math.pi * 2
   return math.sin(t)
end

local function cosPerOne(T) -- cos with period 1
   local t
   t = T * math.pi * 2
   return math.cos(t)
end

local function tanPerOne(T) -- tan with period 1
   local t
   t = T * math.pi * 2
   return math.tan(t)
end

local function switch(sw)
   return system.getInputs("S"..sw)
end

local function propCtlP(t, min, max)
   -- if min and max defined, then range is min to max
   -- if min only defined, then range is 0 to min
   
   -- if no min and no max then -1 to 1
   -- print("propCtlP", t, min, max)
   if min and max then
      return min + (max - min) * (1 + system.getInputs("P"..t)) / 2
   elseif min then
      return min*(system.getInputs("P"..t) + 1)/2
   else
      return system.getInputs("P"..t)
   end
end

local function propCtlO(t, min, max)
   -- if min and max defined, then range is min to max
   -- if min only defined, then range is 0 to min
   -- if no min and no max then -1 to 1
   --print(t,min,max)
   if min and max then
      --print(min + (max - min) * (1 + system.getInputs("O"..t)) / 2)
      return min + (max - min) * (1 + system.getInputs("O"..t)) / 2
   elseif min then
      return min*(system.getInputs("O"..t) + 1)/2
   else
      return system.getInputs("O"..t)
   end
end

--------------------------------------------------------------------------------
-- Clock. The GPS time (type 5 sensors) is UTC + gpsZone; the TX time (getDateTime,
-- getTime) is UTC + time zone + a deliberate error. "clock" in the first
-- entry of sensorEmulator.jsn (all optional):
--   "utc": "2026-12-31 23:50:00"  UTC when the config is read, then it runs on
--                                 (default: the PC's clock)
--   "gpsZone": 2                  hours from UTC the GPS is set to (default 0;
--                                 many real ones are not on UTC)
--   "txZone": -5                  hours from UTC (default: the PC's zone)
--   "txError": -35                minutes the TX is wrong (default 0)
--   "tx": "2000-01-01 00:05:00"   the TX time outright, then it runs on;
--                                 txZone and txError are then not used
-- It runs in real time, whatever t does (SI, pause, setTime).
-- All in integer seconds since 2000: they don't fit a float32
--------------------------------------------------------------------------------

local clk = {EPOCH = 946684800}    -- 2000-01-01 in os.time() seconds

-- days from 2000-01-01, and back
function clk.days(y, m, d)
   if m <= 2 then y = y - 1; m = m + 12 end
   return 365 * y + y // 4 - y // 100 + y // 400 + (153 * (m - 3) + 2) // 5 + d - 730426
end

function clk.date(n)
   n = n + 730425
   local era = n // 146097
   local doe = n - era * 146097
   local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
   local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
   local mp = (5 * doy + 2) // 153
   local m = mp < 10 and mp + 3 or mp - 9
   local y = yoe + era * 400
   return m <= 2 and y + 1 or y, m, doy - (153 * mp + 2) // 5 + 1
end

function clk.secs(y, mo, d, h, mi, s)
   return clk.days(y, mo, d) * 86400 + h * 3600 + mi * 60 + s
end

-- "2026-12-31 23:50:00" (seconds optional) to seconds since 2000
function clk.parse(str)
   local y, mo, d, h, mi, s =
      str:match("^(%d%d%d%d)-(%d%d?)-(%d%d?)[ T](%d%d?):(%d%d):?(%d*)$")
   if not y then return nil end
   y, mo, d, h, mi = tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi)
   s = tonumber(s) or 0
   -- int32 seconds and os.date both run out in 2038
   if y < 2000 or y > 2037 or mo < 1 or mo > 12 or d < 1 or h > 23 or mi > 59 or s > 59 then
      return nil
   end
   local dd = clk.days(y, mo, d)
   local y2, mo2, d2 = clk.date(dd)
   if y2 ~= y or mo2 ~= mo or d2 ~= d then return nil end   -- no such day
   return dd * 86400 + h * 3600 + mi * 60 + s
end

-- read the config's "clock"; a fixed time carries on over a reload of the
-- config if it hasn't changed
function clk.config(c)
   if type(c) ~= "table" then c = {} end
   for _, k in ipairs({"utc", "tx"}) do
      local str = type(c[k]) == "string" and c[k] or nil
      if str ~= clk[k .. "Str"] then
	 clk[k .. "Str"] = str
	 clk[k .. "0"] = str and clk.parse(str)
	 clk[k .. "Tick"] = system.getTimeCounter()
	 if str and not clk[k .. "0"] then
	    print("SensorE: bad clock " .. k .. " \"" .. str ..
		  "\" (use \"YYYY-MM-DD hh:mm:ss\", 2000-2037) - not used")
	 end
      end
   end
   clk.zone = type(c.txZone) == "number" and math.floor(c.txZone * 3600 + 0.5) or nil
   clk.gpsZone = type(c.gpsZone) == "number" and math.floor(c.gpsZone * 3600 + 0.5) or 0
   clk.err = type(c.txError) == "number" and math.floor(c.txError * 60 + 0.5) or 0
end

-- a fixed time plus the time since it was set
local function clkRun(k)
   return clk[k .. "0"] + (system.getTimeCounter() - clk[k .. "Tick"]) // 1000
end

-- UTC, in seconds since 2000
function clk.utc()
   if clk.utc0 then return clkRun("utc") end
   if clk.emu then return os.time() - clk.EPOCH end
   -- TestMitter: its own clock is the TX's
   return system.getTime() - (clk.zone or 0)
end

-- the TX's time, in seconds since 2000, and its dst flag
function clk.tx()
   if clk.tx0 then return clkRun("tx"), false end
   local u = clk.utc()
   if clk.zone then return u + clk.zone + (clk.err or 0), false end
   local l = os.date("*t", u + clk.EPOCH)   -- the PC's zone, with its DST
   return clk.secs(l.year, l.month, l.day, l.hour, l.min, l.sec) + (clk.err or 0),
      l.isdst or false
end

function clk.getTime()
   return (clk.tx())
end

function clk.getDateTime()
   local s, dst = clk.tx()
   local y, m, d = clk.date(s // 86400)
   local r = s % 86400
   return {year = y, mon = m, day = d, hour = r // 3600, min = r // 60 % 60,
	   sec = r % 60, dst = dst}
end

local function fieldIdxChanged(value)
   fieldIdx = value
   if GPSparms and geo then
      GPSparms.lat0 = geo.fields[fieldIdx].lat
      GPSparms.lon0 = geo.fields[fieldIdx].long
      GPSparms.lat0s, GPSparms.lon0s = nil, nil   -- the field's numbers now
      GPSparms.trueDir = geo.fields[fieldIdx].runway.trueDir
      coslat0 = math.cos(math.rad(GPSparms.lat0))
   end
end


local function initForm()
   form.addRow(2)
   form.addLabel({label="Select Field for GPS Origin", width=220})
   form.addSelectbox(fieldnames, fieldIdx, true, fieldIdxChanged)
end


--[[

date and time values (type 5) come from the clock above

--]]

local env = {
   t  = 0,
   dt = 0,
   P1  = (function(a1,a2) return propCtlP(1,a1,a2)  end),
   P2  = (function(a1,a2) return propCtlP(2,a1,a2)  end),
   P3  = (function(a1,a2) return propCtlP(3,a1,a2)  end),
   P4  = (function(a1,a2) return propCtlP(4,a1,a2)  end),
   P5  = (function(a1,a2) return propCtlP(5,a1,a2)  end),
   P6  = (function(a1,a2) return propCtlP(6,a1,a2)  end),
   P7  = (function(a1,a2) return propCtlP(7,a1,a2)  end),
   P8  = (function(a1,a2) return propCtlP(8,a1,a2)  end),
   O1  = (function(a1,a2) return propCtlO(1,a1,a2)  end),
   O2  = (function(a1,a2) return propCtlO(2,a1,a2)  end),
   O3  = (function(a1,a2) return propCtlO(3,a1,a2)  end),
   O4  = (function(a1,a2) return propCtlO(4,a1,a2)  end),
   O5  = (function(a1,a2) return propCtlO(5,a1,a2)  end),
   O6  = (function(a1,a2) return propCtlO(6,a1,a2)  end),
   O7  = (function(a1,a2) return propCtlO(7,a1,a2)  end),
   O8  = (function(a1,a2) return propCtlO(8,a1,a2)  end),
   O9  = (function(a1,a2) return propCtlO(9,a1,a2)  end),
   O10 = (function(a1,a2) return propCtlO(10,a1,a2)  end),
   O11 = (function(a1,a2) return propCtlO(11,a1,a2)  end),
   O12 = (function(a1,a2) return propCtlO(12,a1,a2)  end),
   O13 = (function(a1,a2) return propCtlO(13,a1,a2)  end),
   O14 = (function(a1,a2) return propCtlO(14,a1,a2)  end),
   O15 = (function(a1,a2) return propCtlO(15,a1,a2)  end),
   O16 = (function(a1,a2) return propCtlO(16,a1,a2)  end),
   O17 = (function(a1,a2) return propCtlO(17,a1,a2)  end),
   O18 = (function(a1,a2) return propCtlO(18,a1,a2)  end),
   O19 = (function(a1,a2) return propCtlO(19,a1,a2)  end),
   O20 = (function(a1,a2) return propCtlO(20,a1,a2)  end),
   O21 = (function(a1,a2) return propCtlO(21,a1,a2)  end),
   O22 = (function(a1,a2) return propCtlO(22,a1,a2)  end),
   O23 = (function(a1,a2) return propCtlO(23,a1,a2)  end),
   O24 = (function(a1,a2) return propCtlO(24,a1,a2)  end),
   SA  = (function() return switch("A") end),
   SB  = (function() return switch("B") end),
   SC  = (function() return switch("C") end),
   SD  = (function() return switch("D") end),
   SE  = (function() return switch("E") end),
   SF  = (function() return switch("F") end),
   SG  = (function() return switch("G") end),
   SH  = (function() return switch("H") end),
   SI  = (function() return switch("I") end),
   SJ  = (function() return switch("J") end),  
   print    = print,
   tonumber = tonumber,
   tostring = tostring,
   require  = require,
   pairs    = pairs,
   ipairs   = ipairs,
   math     = math,
   table    = table,
   string   = string,
   sin      = sinPerOne,
   cos      = cosPerOne,
   tan      = tanPerOne,
   tri      = triangleWave,
   sq       = squareWave,
   tseq     = timeSequencer,
   swseq    = switchSequencer,
}

-- cache of compiled lua chunks, keyed by source text. All chunks share env{} so
-- the compiled code depends only on the text. false marks a compile failure so
-- we don't retry (and re-print the error) on every call

local chunkCache = {}

local function evalSrc(src, name)
   local chunk = chunkCache[src]
   if chunk == nil then
      local err
      chunk, err = load(src, name, "t", env)
      if not chunk then
	 print("SensorE: load error in " .. name .. " - " .. tostring(err))
	 chunk = false
      end
      chunkCache[src] = chunk
   end
   if not chunk then return nil end
   local status, result = pcall(chunk)
   if not status then
      print("SensorE: runtime error in " .. name .. " - " .. tostring(result))
      return nil
   end
   return result
end

local function gpsEval(field, default)
   local s = GPSparms[field]
   if s and s ~= "" then
      return evalSrc("return " .. s, field) or 0
   end
   return default
end

function emulator_init()

   local dev, emflag

   lastGPScalc = system.getTimeCounter()
   dev, emflag = system.getDeviceType()
   
   -- emulator only; TestMitter (system.TestMX) plays a TX with no real sensors
   if emflag == 1 or system.TestMX then      
      --print("Before -- Emulator_init: system.getSensorByID", system.getSensorByID)
      --print("Before -- Emulator_init: emulator_getSensorByID", emulator_getSensorByID)      
      system.getSensors = emulator_getSensors
      system.getSensorByID = emulator_getSensorByID
      system.getSensorValueByID = emulator_getSensorValueByID
      system.playFile = emulator_playFile
      system.playNumber = emulator_playNumber
      system.vibration = emulator_vibration
      gps.getPosition = emulator_getPosition
      system.playBeep = emulator_playBeep
      -- TestMitter's clock is right already, and its tests set it
      if not system.TestMX and os and os.time and os.date then
	 clk.emu = true
	 system.getTime = clk.getTime
	 system.getDateTime = clk.getDateTime
      end

      --print("Emulator_init: emulator_getSensorByID", emulator_getSensorByID)
      --print("Emulator_init: system.getSensorByID", system.getSensorByID)      
      --system.messageBox("SensorE: Using emulated sensors", 3)
   else
      --system.messageBox("SensorE: Using native sensors", 3)
   end
   --print("system.getSensors", system.getSensors)

end
-- "quiet": true on the first entry of sensorEmulator.jsn (where
-- initString goes) turns off SensorE's per-call console lines: the
-- playFile / playNumber / playBeep / vibration log. The start-up lines
-- (which config dir and files it read, SensorFields notes), errors and
-- warnings always print. Off by default.
local quiet = false

local function info(...)
   if not quiet then print(...) end
end

function emulator_playBeep(rep, hz, len)
   info(string.format("SensorE - playBeep: Repeat %s, Freq %s, Duration %s",
		       tostring(rep), tostring(hz), tostring(len)))
end

function emulator_vibration(lr, prof)
   local lrText, i
   local profText = {"Long Pulse", "Short Pulse", "2x Short Pulse", "3x Short Pulse", "Other"}
   if lr == nil then
      print("SensorE - l/r nil")
   end
   if lr then lrText = "Right" else lrText = "Left" end
   if not prof then
      print("SensorE - vib profile nil")
      return
   end
   
   if prof < 1 or prof > 5 then
      i = 5
   else
      i = prof
   end
   info(string.format("SensorE - vibration: %s" .. " stick - Profile: %s", lrText, profText[i]))
end

function emulator_playFile(fn, typ)
   local ss
   if typ == AUDIO_BACKGROUND then
      ss = "AUDIO_BACKGROUND"
   elseif typ == AUDIO_IMMEDIATE then
      ss = "AUDIO_IMMEDIATE"
   elseif typ == AUDIO_QUEUE then
      ss = "AUDIO_QUEUE"
   else
      ss = "Type Unknown: " .. (typ or "-nil-")
   end
   info(string.format("SensorE - playFile: <%s> type: %s", fn, ss))
end

function emulator_playNumber(val, dec, unit, lab)
   local fs, rr, vf

   
   if dec == 0 then
      fs = "%d"
   elseif dec == 1 then
      fs = "%.1f"
   elseif dec == 2 then
      fs = "%.2f"
   else -- not valid
      fs = "%f"
      rr = false
   end
   if type(val) ~= "number" then print("SensorE - not a number: " .. tostring(val)) end
   if val and type(val) == "number" then
      vf = string.format(fs, val)
   else
      vf = "(nil)"
   end
   info(string.format
	 ("SensorE - playNumber: %s unit: %s label: %s", vf, unit, lab))
   return rr
end

-- "DFM-Rscu" -> Apps/DFM-Rscu/SensorE, "DFM-Rscu/maps" -> .../SensorE/maps;
-- a path from the emulator root ("Apps/...") is used as it is
local function configPath(d)
   if d == "Apps" or d:find("^Apps/") or d:find("^/") then return d end
   local app, sub = d:match("^([^/]+)/?(.*)$")
   if not app then return d end
   return "Apps/" .. app .. "/SensorE" .. (sub ~= "" and ("/" .. sub) or "")
end

-- read dir/name; a variant folder (.../SensorE/<variant>) without the file
-- uses its SensorE folder's
local function readConfig(dir, name)
   local path = dir .. "/" .. name
   local fg = io.readall(path)
   if fg then return fg, path end
   local base = dir:match("^(.*/SensorE)/[^/]+$")
   if base then
      local p2 = base .. "/" .. name
      fg = io.readall(p2)
      if fg then return fg, p2 end
   end
   return nil, path
end

-- when each sensor was last read (its dt)
local lastT = {}
local deltaT = {}

-- what the loaded config came from: its folder and the text of its files
local loaded

-- as on a TX, reading the sensor list changes nothing, and each call returns
-- new tables
local function sensorList()
   local list = {}
   for i, v in ipairs(sensorTbl) do
      local e = v
      if type(v) == "table" then
	 e = {}
	 for k, val in pairs(v) do e[k] = val end
      end
      list[i] = e
   end
   return list
end

-- the sensor list. The first call loads the config and starts the simulation;
-- later ones reload it only if the folder or a file in it has changed
function emulator_getSensors()

   local fg, text
   local SEjsn={}
   local initStr
   local chunk, err, result, status

   text = "Apps/SensorE.jsn"
   fg = io.readall(text)

   if not fg then
      print("SensorE: Cannot read " .. text .. " - using SensorE's own config")
      SEjsn.configDir = "SensorE"
   else
      SEjsn=json.decode(fg) or {}
   end
   if not SEjsn.configDir then
      print("SensorE: No configDir in Apps/SensorE.jsn - using SensorE's own config")
      SEjsn.configDir = "SensorE"
   end

   -- a test driver (UIDriver) can choose the config dir
   local drv = system.UIDriver
   if type(drv) == "table" and type(drv.sensorConfig) == "string"
   and drv.sensorConfig ~= "" then
      print("SensorE: configDir from UIDriver: " .. drv.sensorConfig)
      SEjsn.configDir = drv.sensorConfig
   end
   SEjsn.configDir = configPath(SEjsn.configDir)

   local now = {SEjsn.configDir, (readConfig(SEjsn.configDir, "sensorEmulator.jsn")) or "",
		(readConfig(SEjsn.configDir, "sensorEmulatorGPS.jsn")) or ""}
   if loaded and loaded[1] == now[1] and loaded[2] == now[2] and loaded[3] == now[3] then
      return sensorList()
   end
   loaded = now
   configDirUsed = SEjsn.configDir

   -- the simulation starts again: no history
   chunkCache = {}
   lastT, deltaT = {}, {}
   gpsQueue = {}
   pubCRS, persistCRS = nil, nil

   switchSeq = 1
   for c in string.gmatch("ABCDEFGHIJ",".") do
      saveSwitch["S"..c] = system.getInputs("S"..c)
   end
   
   fg, text = readConfig(SEjsn.configDir, "sensorEmulator.jsn")
   if not fg then print("SensorE: Cannot read " .. text) else
      --print("JSON text[1-80]: ", string.sub(fg, 1, 80))
      sensorTbl=json.decode(fg) or {}
      quiet = type(sensorTbl[1]) == "table" and sensorTbl[1].quiet == true
      clk.config(type(sensorTbl[1]) == "table" and sensorTbl[1].clock)
      print("SensorE: Sensor config: "..text)
      initStr = sensorTbl[1] and sensorTbl[1].initString
      if initStr and initStr ~= "" then
	 --print("initStr", initStr)
	 chunk, err = load(initStr,"initString","t",env)
	 if err then
	    print("SensorE: lua functionString load error, returning 0 - "..err)
	    result = 0
	 else
	    if chunk then
	       status, result = pcall(chunk)
	       result = result or 0
	       if not status then
		  print("SensorE: Bad status - result:", result)
	       end
	    else
	       result = 0 
	    end
	 end
	 -- print("result from initString:", result)
	 -- result contains return from initString here .. no need for it?
      end
   end
   
   fg, text = readConfig(SEjsn.configDir, "sensorEmulatorGPS.jsn")
   GPSparms = nil
   if fg then
      GPSparms = json.decode(fg)
      -- "lat0s"/"lon0s": the origin as strings. json.decode gives float32
      -- numbers on JETI, about 0.2-0.3 m off; gps.newPoint takes strings
      -- at full precision. If both forms are given, the strings win
      if GPSparms then
	 if type(GPSparms.lat0s) ~= "string" or type(GPSparms.lon0s) ~= "string" then
	    GPSparms.lat0s, GPSparms.lon0s = nil, nil
	 else
	    GPSparms.lat0 = GPSparms.lat0 or tonumber(GPSparms.lat0s)
	    GPSparms.lon0 = GPSparms.lon0 or tonumber(GPSparms.lon0s)
	 end
      end
      if not GPSparms or not GPSparms.lat0 or not GPSparms.lon0 or not GPSparms.rE then
	 print("SensorE: " .. text .. " not decoded or missing lat0/lon0/rE - GPS disabled")
	 GPSparms = nil
      end
   end
   if not GPSparms then print("SensorE: Info - No GPS file " .. text) else
      print("SensorE: GPS config: " .. text)
      coslat0 = math.cos(math.rad(GPSparms.lat0))
      --print("GPS Config: "..text)
      --print("xp, yp, heading", GPSparms.xp, GPSparms.yp, GPSparms.heading)
      persistXP = GPSparms.xp or 0
      persistYP = GPSparms.yp or 0
      persistHH = GPSparms.heading or 0
      persistZP = GPSparms.zp or 0
      persistPP = GPSparms.pitch or 0
      persistVars = {}
      if type(GPSparms.vars) == "table" then
	 for k, v in pairs(GPSparms.vars) do
	    persistVars[k] = type(v) == "table" and tonumber(v.init) or 0
	 end
      end
      --print("persistXP", persistXP)
      --print("persistYP", persistYP)      
      --print("fg:", fg)
      --print("lat0:", GPSparms.lat0)
      --print("lon0:", GPSparms.lon0)
   end

   if GPSparms then
      for i=1, #geo.fields do
	 if  math.abs(geo.fields[i].lat  - GPSparms.lat0) < 1/60
	 and math.abs(geo.fields[i].long - GPSparms.lon0) < 1/60 then
	    fieldIdx = i
	 end
      end
   end
   
   time0 = system.getTimeCounter()
   timeW = 0

   if GPSparms and GPSparms.startTime then
      time0 = time0 - GPSparms.startTime * 1000
   end

   return sensorList()
end


function emulator_getSensorValueByID(ID, Param)
   -- fake it .. return the extra info anyway
   --return emulator_getSensorByID(ID, Param)
   return system.getSensorByID(ID, Param)
end

local savePoint

-- an EX GPS value (degrees << 16 | minutes * 1000) as a decimal-degree
-- string, for gps.newPoint: 0.001 minute = 1/60000 degree = n * 5000 // 3
-- in units of 1e-8 degree (under 2^31 for n <= 59999, so it is fine with
-- 32-bit integers), exact to about 1 mm. Doing degs + minutes/60 in Lua
-- would go through float32 instead: about 0.4 m off
local function exDegrees(valGPS, negative)
   local n = valGPS & 0xFFFF
   return string.format("%s%d.%08d", negative and "-" or "", (valGPS >> 16) & 0xFF,
			n * 5000 // 3)
end

function emulator_getPosition(sensID, parmLat, parmLng)

   local sensor
   local minutes, degs, latitude, longitude
   local lonStr, latStr

   --print("****SensorE getPosition", emulator_getSensorByID, system.getSensorByID)
   
   --sensor = emulator_getSensorByID(sensID, parmLng)
   sensor = system.getSensorByID(sensID, parmLng) -- this is now pointing to emulator_getSensorByID
   if sensor and sensor.valid and sensor.valGPS then
      minutes = (sensor.valGPS & 0xFFFF) * 0.001
      degs = (sensor.valGPS >> 16) & 0xFF
            longitude = degs + minutes/60
      if sensor.decimals == 3 then -- "West" .. make it negative (NESW coded in decimal places as 0,1,2,3)
	 longitude = longitude * -1
      end      
      lonStr = exDegrees(sensor.valGPS, sensor.decimals == 3)
   else
      return nil
   end
   
   --sensor = emulator_getSensorByID(sensID, parmLat)
   sensor = system.getSensorByID(sensID, parmLat) -- this is now pointing to emulator_getSensorByID
   if sensor and sensor.valid and sensor.valGPS then
      minutes = (sensor.valGPS & 0xFFFF) * 0.001
      degs = (sensor.valGPS >> 16) & 0xFF
      latitude = degs + minutes/60
      if sensor.decimals == 2 then -- "South" .. make it negative (NESW coded in decimal places as 0,1,2,3)
	 latitude = latitude * -1
      end      
      latStr = exDegrees(sensor.valGPS, sensor.decimals == 2)
   else
      return nil
   end

   -- the position a TX gets from a real EX GPS sensor: on the 0.001-minute
   -- grid of its value (about 1.9 m N-S, 1.4 m E-W at 41 N), warts and
   -- all. "exPrecision": false in the GPS config gives the simulator's
   -- exact point instead
   if not (GPSparms and GPSparms.exPrecision == false) then
      return gps.newPoint(latStr, lonStr)
   elseif savePoint then
      return savePoint
   else
      return gps.newPoint(latitude, longitude)
   end
end

-- the GPS origin: from the "lat0s"/"lon0s" strings if the config has them
local function originPoint()
   if GPSparms.lat0s and GPSparms.lon0s then
      return gps.newPoint(GPSparms.lat0s, GPSparms.lon0s)
   end
   return gps.newPoint(GPSparms.lat0, GPSparms.lon0)
end

-- x, y from the origin (in the xString/yString frame, before the trueDir
-- rotation; metres when rE is) to a GPS point
local function pointFromXY(xCart, yCart)
   -- if true direction of runway is supplied, rotate x,y coords to be parallel
   -- to the runway .. else leave as-is
   if GPSparms.trueDir then
      xCart, yCart = rotateXY(xCart, yCart, math.rad(360-GPSparms.trueDir))
   end
   -- use the gps functions (double precision) to avoid single precision issues
   local gp0 = originPoint()
   local dd0 = math.sqrt(xCart^2 + yCart^2)
   local aa0 = math.deg(math.atan(xCart, yCart))
   local bb0 = (aa0 + 360) % 360
   return gps.getDestination(gp0, dd0, bb0)
end

-- and back: a GPS point to x, y in that frame
local function xyFromPoint(gp)
   local gp0 = originPoint()
   local d = gps.getDistance(gp0, gp)
   local b = math.rad(gps.getBearing(gp0, gp))
   local x, y = d * math.sin(b), d * math.cos(b)
   if GPSparms.trueDir then x, y = rotateXY(x, y, math.rad(GPSparms.trueDir)) end
   return x, y
end

-- encode a GPS point into the latVal/lonVal sensor values and savePoint
local function encodePoint(gp1)
   local latDeg, latFrac, latMin
   local lonDeg, lonFrac, lonMin
   local nlat, nlon = gps.getValue(gp1)
   local slat, slon
   if gps.getString then
      slat, slon = gps.getString(gp1)
   elseif gps.getStrig then
      slat, slon = gps.getStrig(gp1)
   else
      slat, slon = "0.0", "0.0"
   end

   savePoint = gp1

   -- note sign, work with positive values (NESW coded in the decimals)
   if nlat > 0 then latDecimals = 0 else latDecimals = 2 end
   if nlon > 0 then lonDecimals = 1 else lonDecimals = 3 end

   latDeg = math.abs(tonumber(string.match(slat, "(.*)%.")))
   lonDeg = math.abs(tonumber(string.match(slon, "(.*)%.")))

   latFrac = tonumber("."..string.match(slat, "%.(.*)"))
   lonFrac = tonumber("."..string.match(slon, "%.(.*)"))

   latMin = latFrac * 60
   lonMin = lonFrac * 60

   lonVal = lonDeg << 16
   lonVal = lonVal + math.floor(1000 * lonMin + 0.5)

   latVal = latDeg << 16
   latVal = latVal + math.floor(1000 * latMin + 0.5)
end

-- encode a position given as x, y (see pointFromXY)
local function encodeXY(xCart, yCart)
   lastX, lastY = xCart, yCart
   encodePoint(pointFromXY(xCart, yCart))
end

function emulator_getSensorByID(ID, Param)
   local c
   local expResult, funcResult
   local returnTbl
   local xCart, yCart
   local lat, lon
   local latDeg, latFrac, latMin
   local lonDeg, lonFrac, lonMin
   local GPSdt
   local uid

   --print("getSensorByID") end
   -- for some reason json decode returns two chars for the degree symbol (code 176)
   -- detect that and correct it
   local degSym1 = string.char(176)   
   local degSym2 = string.char(194, 176)
   if not sensorTbl then return nil end
   if not ID or not Param then return nil end
   if ID == 0 or Param == 0 then return nil end
   --if system.getTimeCounter() < 0 then print("time negative") end
   --print(env.t, lastT, 1000*env.dt)
   for k,v in ipairs(sensorTbl) do
      if v.id == ID and v.param == Param then
	 returnTbl = {}
	 returnTbl.id = v.id
	 returnTbl.param = v.param
	 returnTbl.decimals = v.decimals -- might change later...
	 returnTbl.type = v.type
	 returnTbl.label = v.label
	 returnTbl.unit = string.gsub(v.unit, degSym2, degSym1)
	 returnTbl.valid = true
	 returnTbl.sensorName = v.sensorName
	 uid = tostring(math.floor(ID)).."-"..tostring(math.floor(Param))
	 if (paused or system.getInputs("SI") == 1) and env.t then -- set SI to 1 to hold time
	    timeW = system.getTimeCounter() - (env.t * 1000 + time0)
	 else
	    env.t = (system.getTimeCounter() - time0 - timeW)/1000
	 end

	 --print("env.t", env.t, GPSparms.startTime)
	 
	 if lastT[uid] then
	    deltaT[uid] = env.t - lastT[uid]
	 else
	    deltaT[uid] = 0
	 end
	 env.dt = deltaT[uid]
	 lastT[uid] = env.t

	 env.xp = persistXP or 0
	 env.yp = persistYP or 0
	 env.heading = persistHH or 0
	 -- the frame rotation, so a sensor can report the true course over
	 -- ground: (heading + trueDir) % 360 (pointFromXY rotates by it)
	 env.trueDir = GPSparms and GPSparms.trueDir or 0
	 -- the true course over ground of the last simulator step (see above)
	 env.course = pubCRS or persistCRS or env.trueDir
	 env.zp = persistZP or 0
	 env.pitch = persistPP or 0
	 for k, v in pairs(persistVars) do env[k] = v end
	 
	 --if GPSparms and GPSparms.startTime then
	    --env.t = env.t + GPSparms.startTime
	 --end

	 -- if we have GPS values spec'd, then load the GPS auxcontrols, env variables
	 -- and evaluate the lua strings
	 
	 GPSdt = system.getTimeCounter() - lastGPScalc
	 -- When to step the GPS strings (xString etc.) and recompute the
	 -- position: the first time, then every GPSMINMS ms; while paused
	 -- (system.SensorE) only for each step() asked for. setTime
	 -- re-evaluates once; setPosition/setVars/setField re-encode the
	 -- position without stepping
	 local gpsParam = GPSparms and v.type == 9 and (v.param == 2 or v.param == 3)
	 local integrate = gpsParam and (not latVal or evalGPS
					  or (paused and stepsPending > 0)
					  or (not paused and GPSdt > GPSMINMS))
	 if gpsParam and (integrate or forceGPS) then
	    forceGPS = false
	    if integrate then
	       if paused and latVal and not evalGPS then
		  -- one step is GPSMINMS of simulated time
		  stepsPending = stepsPending - 1
		  env.t = env.t + GPSMINMS / 1000
		  timeW = system.getTimeCounter() - (env.t * 1000 + time0)
	       end
	       evalGPS = false
	       if GPSparms.auxcontrol and #GPSparms.auxcontrol > 0 then
		  for i = 1,#GPSparms.auxcontrol,1 do
		     c = system.getInputs(GPSparms.auxcontrol[i]) -- e.g P6 = <-1..1>
		     env[GPSparms.auxcontrol[i]] = c
		     env[string.gsub(GPSparms.auxcontrol[i],"P","S")] = (1 + c) / 2
		  end
	       end

	       if GPSparms.lat0 then env.Lat0 = GPSparms.lat0 end
	       if GPSparms.lon0 then env.Lon0 = GPSparms.lon0 end
	       if GPSparms.rE   then env.rE   = GPSparms.rE   end

	       -------------------

	       local x0, y0 = persistXP or 0, persistYP or 0
	       xCart = gpsEval("xString", persistXP or 0); persistXP = xCart
	       yCart = gpsEval("yString", persistYP or 0); persistYP = yCart
	       -- course over ground of this step (true, i.e. + trueDir), what a
	       -- GPS receiver reports as its course; kept while not moving
	       if xCart ~= x0 or yCart ~= y0 then
		  persistCRS = (math.deg(math.atan(xCart - x0, yCart - y0)) +
				   (GPSparms.trueDir or 0)) % 360
	       end
	       persistHH = gpsEval("hString", persistHH)
	       persistPP = gpsEval("pString", persistPP)
	       persistZP = gpsEval("zString", persistZP)
	       if type(GPSparms.vars) == "table" then
		  local new = {}
		  for k, v in pairs(GPSparms.vars) do
		     if type(v) == "table" and type(v.step) == "string" and v.step ~= "" then
			new[k] = evalSrc("return " .. v.step, k) or 0
		     end
		  end
		  for k, v in pairs(new) do persistVars[k] = v end
	       end
	    else
	       xCart, yCart = persistXP or 0, persistYP or 0
	    end
	    if holdXY and holdXY.point then   -- held at a lat/lon
	       lastX, lastY = holdXY.x, holdXY.y
	       encodePoint(holdXY.point)
	    else
	       if holdXY then
		  xCart, yCart = holdXY.x, holdXY.y
		  gpsQueue = {}
		  pubCRS = nil
	       else
		  local n = math.floor((GPSparms.latencyMs or 0) / GPSMINMS + 0.5)
		  if n > 0 then
		     if integrate then
			gpsQueue[#gpsQueue + 1] = {x = xCart, y = yCart, crs = persistCRS}
			while #gpsQueue > n + 1 do table.remove(gpsQueue, 1) end
		     end
		     local q = gpsQueue[1]
		     if q then xCart, yCart, pubCRS = q.x, q.y, q.crs end
		  end
	       end
	       encodeXY(xCart, yCart)
	    end
	    lastGPScalc = system.getTimeCounter()
	 end
	 --
	 if v.funcString then
	    v.luaExp = v.funcString
	    print("SensorE: funcString changed to luaExp - please update jsn file")
	 end

	 funcResult = nil
	 expResult  = nil
	 
	 if v.luaFunc and v.luaFunc ~= "" then
	    funcResult = evalSrc(v.luaFunc, "luaFunc: " .. uid)
	 end

	 if v.luaExp and v.luaExp ~= "" then
	    expResult = evalSrc("return " .. v.luaExp, "luaExp: " .. uid)
	 end

	 -- typically we will get a value from luaExp since we concatenate the luaExp string
	 -- with "return " .. e.g. "return S1(0,-4000)"
	 -- and will use luaFunc for generic lua code that when evaluated returns nil
	 -- e.g. "a=a+1". But can also specify a return value from luaFunc
	 -- e.g. "a=a+1; return S1(a,100)"
	 -- but warn user if they try to return values from both .. if they do that we take the
	 -- luaFunc return value as the result

	 if returnTbl.type == 5 then
	    -- UTC (+ gpsZone) from the clock: decimals 0 is the time, else the date (the
	    -- year is 2000+, as on a TX: DateTest 2026-11-30 gave 2000-0-0 for
	    -- a GPS that was off). luaExp can give {h, m, s} or {year, month,
	    -- day} instead, e.g. {2080,1,6} as an MGPS sends before it has a fix
	    local o = expResult or funcResult
	    if type(o) ~= "table" then
	       local s = clk.utc() + (clk.gpsZone or 0)
	       if v.decimals == 0 then
		  s = s % 86400
		  o = {s // 3600, s // 60 % 60, s % 60}
	       else
		  o = {clk.date(s // 86400)}
	       end
	    end
	    if v.decimals == 0 then
	       returnTbl.valHour, returnTbl.valMin, returnTbl.valSec = o[1], o[2], o[3]
	    else
	       returnTbl.valYear, returnTbl.valMonth, returnTbl.valDay = o[1], o[2], o[3]
	    end
	 elseif returnTbl.type ~= 9 then
	    if expResult then -- take luaExp result if exists
	       returnTbl.value = expResult
	    elseif funcResult then -- if not fall back on luaFunc result if it exists
	       returnTbl.value = funcResult
	    else
	       returnTbl.value = 0 -- if no result return 0
	    end
	    -- coerce non-numeric results (e.g. boolean from "SA() > 0") so min/max
	    -- comparisons below can't throw in the calling app
	    if type(returnTbl.value) == "boolean" then
	       returnTbl.value = returnTbl.value and 1 or 0
	    elseif type(returnTbl.value) ~= "number" then
	       returnTbl.value = tonumber(returnTbl.value) or 0
	    end
	 end

	 if expResult and funcResult then
	    print("SensorE: Warning -- Got return values from both luaFunc and luaExp")
	    print("SensorE: Using luaExp result from "..v.luaExp)
	 end
	 
	 -- now that luaExp/luaFunc is applied, we can compute new min and max
	 
	 if not v.max then
	    v.max = returnTbl.value
	    returnTbl.max = v.max
	 else
	    if returnTbl.value > v.max then v.max = returnTbl.value end
	 end
	 if not v.min then
	    v.min = returnTbl.value
	    returnTbl.min = v.min
	 else
	    if returnTbl.value < v.min then v.min = returnTbl.value end
	 end
	 returnTbl.max = v.max
	 returnTbl.min = v.min

	 if returnTbl.type == 9 then
	    if returnTbl.param == 2 then
	       returnTbl.valGPS = latVal
	       returnTbl.decimals = latDecimals
	    elseif returnTbl.param == 3 then
	       returnTbl.valGPS = lonVal
	       returnTbl.decimals = lonDecimals
	    else
	       print("SensorE: SHOULD NOT BE HERE!")
	    end

	 end

	 for kk,vv in pairs(returnTbl) do
	    if not sensorCache[k] then
	       table.insert(activeSensors, k)
	       sensorCache[k]={}
	    end
	    sensorCache[k][kk] = vv
	 end
	 --print("returnTbl.value", returnTbl.id, returnTbl.param, returnTbl.type, returnTbl.value)
	 return returnTbl
      end
   end
   return nil
end

local function varPrint()

   -- this is a very basic tele window to show the lua variables active in env{}
   -- just shows them in a 2x9 line matrix, only shows the first 18
   -- needs some further work to more intelligently handle numbers and tables
   -- from a formatting/space point of view and possibly select subsets and sort order
   
   local col, line
   local ls = 15 -- line spacing
   local cs = 140 -- col spacing
   local font = FONT_MINI
   local full = false
   
   line=0
   col=0
   
   for k,v in pairs(env) do
      if type(v) == "number" and not full then
	    lcd.drawText(20+cs*col, 6+ls*line,
			 string.format("%s = %4.2f", k, v), font)
	    col = col + 1
	    if col > 1 then
	       col = 0
	       line = line + 1
	    end
	    if line > 9 then full = true end
	    
      elseif type(v) == "table" then
	 for i=1, #v do
	    if not full then
	       lcd.drawText(20+cs*col, 6+ls*line,
			    string.format("%s[%d] = %4.2f", k, i, v[i]), font)
	    col = col + 1
	    if col > 1 then
	       col = 0
	       line = line + 1
	    end
	    if line > 9 then full = true end
	    end
	 end
      end
   end
end

local function telePrint()

   -- shows the first (up to) 8 tele sensors with their associated data
   -- very basic, needs a way select from a longer list
   
   local text
   local ll
   local col, sec
   local k
   local font = FONT_MINI
   local ls = 15 -- line spacing
   local cs = 65 -- col spacing
   local ss = 80 -- section spacing
   local deg, min

   -- arrange into a 4 col 2 row (max) table
   
   for kk=0, math.min(math.floor(#activeSensors/5), 1) do
      lcd.drawText(5, ls+ss*kk,   "Unit", font)
      lcd.drawText(5, ls*2+ss*kk, "Val",  font)
      lcd.drawText(5, ls*3+ss*kk, "Max",  font)
      lcd.drawText(5, ls*4+ss*kk, "Min",  font)
   end

   col=0
   sec=0
   for j=1,math.min(#activeSensors, 8),1 do
      k = activeSensors[j]
      if sensorCache[k] then
	 text = string.format("%s", sensorCache[k].label)
	 ll = lcd.getTextWidth(font, text)
	 lcd.drawText(cs + 12 - ll/2 + cs*col,  0+ss*sec, text, font)
	 lcd.drawText(cs + cs*col, ls+ss*sec, "("..(sensorCache[k].unit or "")..")", font)
	 if sensorCache[k].type == 5 and not (sensorCache[k].valHour or sensorCache[k].valYear) then
	    lcd.drawText(cs+cs*col, ls*2+ss*sec, "--", font) -- no date/time
	 elseif sensorCache[k].type == 9 and not sensorCache[k].valGPS then
	    lcd.drawText(cs+cs*col, ls*2+ss*sec, "--", font) -- no GPS fix computed yet
	 elseif sensorCache[k].type == 5 then -- time or date
	    if sensorCache[k].decimals == 0 then -- time
	       text = string.format("%d:%02d:%02d", sensorCache[k].valHour,
				  sensorCache[k].valMin, sensorCache[k].valSec)
	    else -- date
	       text = string.format("%d-%02d-%02d", sensorCache[k].valYear,
				    sensorCache[k].valMonth, sensorCache[k].valDay)
	    end
	    lcd.drawText(cs+cs*col, ls*2+ss*sec, text, font)
	 elseif sensorCache[k].type == 9 then -- gps
	    min = (sensorCache[k].valGPS & 0xFFFF) * 0.001
	    deg = (sensorCache[k].valGPS >> 16) & 0xFF
	    if sensorCache[k].decimals == 3 or sensorCache[k].decimals == 2 then deg = -deg end
	    lcd.drawText(cs+cs*col, ls*2+ss*sec, string.format("%d° %f'", deg, min), font)	    
	 else -- other numeric
	    lcd.drawText(cs + cs*col, ls*2+ss*sec,
			 string.format("%3.1f", sensorCache[k].value or 0), font)
	    lcd.drawText(cs + cs*col, ls*3+ss*sec,
			 string.format("%3.1f", sensorCache[k].max or 0), font)
	    lcd.drawText(cs + cs*col, ls*4+ss*sec,
			 string.format("%3.1f", sensorCache[k].min or 0), font)
	 end
      end
      col=col+1
      if col > 3 then
	 col = 0
	 sec = sec + 1
      end
   end
end


local function init()

   local fg

   
--[[
   declareGlobal(emulator_init, emulator_init)
   declareGlobal(emulator_vibration, emulator_vibration)
   declareGlobal(emulator_playFile, emulator_playFile)
   declareGlobal(emulator_playNumber, emulator_playNumber)
   declareGlobal(emulator_getSensors, emulator_getSensors)
   declareGlobal(emulator_getSensorValueByID, emulator_getSensorValueByID)
   declareGlobal(emulator_getSensorByID, emulator_getSensorByID)
   declareGlobal(emulator_init, emulator_init)
   declareGlobal(emulator_getPosition, emulator_getPosition)
   declareGlobal(emulator_playBeep, emulator_playBeep)

   print("SensorE init: emulator_getSensors", emulator_getSensors)
   print("SensorE init: system.getSensors", system.getSensors)
   print("SensorE init: emulator_getSensorByID", emulator_getSensorByID)
   print("SensorE init: system.getSensorByID", system.getSensorByID)   

   --dumpGlobalVars()
   

   --]]
   
   -- required in Germany so commas don't get changed in json; a TX has no os
   if os and os.setlocale then os.setlocale("C") end
   fieldIdx = 0
   fg = io.readall("Apps/SensorFields.jsn")
   --print("SensorFields fg", fg)
   if fg then
      geo = json.decode(fg)
      if geo and geo.fields then
	 for i = 1, #geo.fields do
	    fieldnames[i] = geo.fields[i].name
	 end
      else
	 geo = {}
      end
   else
      print("SensorE: Info - Cannot open Apps/SensorFields.jsn")
   end

   if not geo.fields then
      print("SensorE: Info - SensorFields.jsn not decoded - creating default")
      geo.fields={}
      geo.fields[1] =  {lat=39.147398, long=-77.337639,runway={}}
      geo.fields[1].runway.trueDir=347.5
      fieldnames[1] = "DCRC Walt Good Field"
   else
      print("SensorE: SensorFields.jsn decoded")
   end

   system.registerTelemetry(1, appName.." Sensors", 4, telePrint)
   system.registerTelemetry(2, appName.." Variables", 4, varPrint)
   system.registerForm(1, MENU_APPS, "Sensor Emulator", initForm, nil, nil)
   
   --emulator_init()
   
end


local function loop()
   if appVersion ~= "1.00" then
      --print("ERROR!!!!!") -- WTF??
   end
end

--------------------------------------------------------------------------------
-- system.SensorE: lets a test driver (UIDriver) control the emulation.
-- See the header. Nothing changes unless it is called
--------------------------------------------------------------------------------

local SEapi = {version = 1}

function SEapi.getState()
   local lat, lon, latStr, lonStr
   if savePoint and gps and gps.getValue then lat, lon = gps.getValue(savePoint) end
   if savePoint and gps and gps.getString then latStr, lonStr = gps.getString(savePoint) end
   -- a held position is reported at once, before the next GPS read encodes it
   local x, y = lastX, lastY
   if holdXY then x, y = holdXY.x, holdXY.y end
   return {t = env.t, paused = paused, stepsPending = stepsPending,
	   x = x, y = y, lat = lat, lon = lon, latStr = latStr, lonStr = lonStr,
	   held = holdXY ~= nil,
	   xp = persistXP, yp = persistYP, heading = persistHH, zp = persistZP,
	   pitch = persistPP, course = persistCRS, configDir = configDirUsed,
	   vars = persistVars,
	   field = fieldIdx and fieldnames[fieldIdx], gps = GPSparms ~= nil}
end

function SEapi.pause(on)
   on = on and true or false
   if on == paused then return true end
   local now = system.getTimeCounter()
   if on then
      -- freeze t where it is now, not at the last sensor read
      if time0 and timeW and system.getInputs("SI") ~= 1 then
	 env.t = (now - time0 - timeW) / 1000
      end
   else
      stepsPending = 0
      -- carry on from the frozen t
      if time0 and env.t then timeW = now - (env.t * 1000 + time0) end
   end
   paused = on
   return true
end

function SEapi.step(n)
   if not paused then return false, "step only works while paused" end
   n = math.floor(tonumber(n) or 1)
   if n < 1 then return false, "step needs a count of 1 or more" end
   stepsPending = stepsPending + n
   return true
end

function SEapi.setTime(sec)
   sec = tonumber(sec)
   if not sec then return false, "setTime needs seconds" end
   if not time0 then
      return false, "no sensors read yet (the config loads on the first getSensors)"
   end
   env.t = sec
   timeW = system.getTimeCounter() - (sec * 1000 + time0)
   evalGPS = true
   return true
end

function SEapi.setPosition(x, y)
   if x == nil then
      holdXY = nil
   elseif type(x) == "table" then
      -- {lat =, lon = [, north =, east =]}: strings keep full precision
      -- (gps.newPoint takes them); numbers from json are float32
      local t = x
      if t.lat == nil or t.lon == nil then return false, "setPosition needs lat and lon" end
      if not GPSparms then
	 return false, "no GPS config loaded yet (it loads on the first getSensors)"
      end
      local ok, gp = pcall(gps.newPoint, t.lat, t.lon)
      if not ok or not gp then return false, "bad lat/lon: " .. tostring(t.lat) .. ", " .. tostring(t.lon) end
      local n, e = tonumber(t.north or 0), tonumber(t.east or 0)
      if not n or not e then return false, "north and east must be numbers (metres)" end
      -- 0.0, not 0: on JETI a float compared with an integer is floored
      if n ~= 0.0 or e ~= 0.0 then
	 gp = gps.getDestination(gp, math.sqrt(n * n + e * e),
				 (math.deg(math.atan(e, n)) + 360) % 360)
      end
      local hx, hy = xyFromPoint(gp)
      holdXY = {point = gp, x = hx, y = hy}
   else
      x, y = tonumber(x), tonumber(y)
      if not x or not y then return false, "setPosition needs x and y (or nil)" end
      holdXY = {x = x, y = y}
   end
   forceGPS = true
   return true
end

function SEapi.setVars(tbl)
   if type(tbl) ~= "table" then return false, "setVars needs a table" end
   local known = {xp = true, yp = true, heading = true, zp = true, pitch = true}
   for k, val in pairs(tbl) do
      if not known[k] and persistVars[k] == nil then
	 return false, "unknown variable " .. tostring(k) .. " (xp, yp, heading, zp, pitch or a GPS config var)"
      end
      if not tonumber(val) then return false, k .. " must be a number" end
   end
   for k, val in pairs(tbl) do
      val = tonumber(val)
      if k == "xp" then persistXP = val
      elseif k == "yp" then persistYP = val
      elseif k == "heading" then persistHH = val
      elseif k == "zp" then persistZP = val
      elseif k == "pitch" then persistPP = val
      else persistVars[k] = val end
   end
   -- a moved model has no GPS history (see latencyMs)
   if tbl.xp or tbl.yp then gpsQueue = {}; pubCRS = nil end
   forceGPS = true
   return true
end

function SEapi.setField(which)
   if not GPSparms then
      return false, "no GPS config loaded yet (it loads on the first getSensors)"
   end
   local idx = tonumber(which)
   if not idx then
      for i, name in ipairs(fieldnames) do
	 if name:lower() == tostring(which):lower() then idx = i end
      end
   end
   if not idx or not geo.fields or not geo.fields[idx] then
      return false, "no field " .. tostring(which) .. "; have " .. table.concat(fieldnames, ", ")
   end
   fieldIdxChanged(idx)
   forceGPS = true
   return true
end

system.SensorE = SEapi

emulator_init()

return {init=init, loop=loop, author=appAuthor, version=appVersion, name=appName}
