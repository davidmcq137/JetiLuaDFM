--[[
   --------------------------------------------------------------------------------

   DFM-InsP.lua released under MIT license by DFM 2022
   
   This app is intended to render instrument panels where a json and image file
   are produced on Russell's dynamic content app creation/distribution website

   Started Dec 2022

   Version 0.2  01/12/23 - synch with near-final json format from the website panel maker
   Version 0.3  01/23/23 - lua integrated in sensors and text strings
   Version 0.4  02/01/23 - integrated with uppdates to website for font size quantization
   Version 0.41 02/02/23 - fixed some bugs in horizBar and arcGauge
   Version 0.50 02/14/23 - added tapes and AH, expanded web editor functions and templates
   Version 0.51 02/16/23 - fixed bugs in seq text box
   Version 0.52 02/17/23 - more minor tweaks
   Version 0.53 02/17/23 - yet more tweaks
   Version 0.54 02/19/23 - ported new chartRecorder widget to TX, added logging of lua variables
   Version 0.55 02/20/23 - tweaking font size/spacing for stacked text boxes, reworked rawText
   Version 0.56 02/22/23 - more size/spacing tweaking, fixed chart recorder not recording 
                         - if not on screen
   Version 0.60 02/23/23 - per HC, tossed S, H, Alt in favor of new simpler two window scheme
   Version 0.61 02/24/23 - Fixed crash in sequencer on "*" ... added "+". changed window start defaults
   Version 0.62 02/24/23 - Added background color to settings
   Version 0.63 02/25/23 - Added widget color to settings
   Version 0.64 02/26/23 - Added sqrt to lua expr editor, added glideslope extension
   Version 0.65 02/27/23 - added gslope ext func, protected calls to dir() with bad paths
   Version 0.70 03/02/23 - added support for units: temperature, distance, speed, stick shake min/max
   Version 0.71 03/05/23 - bugfix if doPerLoop was 0
   Version 0.72 03/07/23 - bugfix on units causing crashes
   Version 0.73 03/07/23 - bugfix on showing arc labels on needle gauges
   Version 0.74 03/25/23 - performance opt of where serVariables() is called
   Version 0.75 03/28/23 - fix bug in input menu re: saving control info, added ext Switch2Seq
                         - fix crash in Lua variables if going direct to more>>      
   Version 0.76 03/29/23 - open limits on min warn, max warn
                         - add horizontal bar
   Version 0.77 03/30/23 - can now add and remove lines in rawtext
   Version 0.78 04/17/23 - fix bug with min/max flashing
   Version 0.79 04/17/23 - panel documentation enabled
   Version 0.80 04/18/23 - enable edit of dec pts on gauge value
   Version 0.81 04/27/23 - enable use of decimal places settings added to website
   Version 0.82 04/29/23 - add decimal places to horiz and vert bar, improve format on chart rec min/max
   Version 0.83 05/09/23 - add decimal place computation to min and max warn values
   Version 0.84 05/10/23 - only warn once for newer panel, better roundoff on min and max warn
   Version 0.85
   Version 0.86 07/27/23 - Add extension SwiwinTele.lua
   Version 0.87 08/02/23 - Fix possible null on sensorVal in seq textbox 
   Version 0.88 09/27/23 - Add lua f(x) ext for Kingtech, Projet
   Version 0.89 10/27/23 - more f(x) extensions
   Version 0.90 11/03/26 - support for larger screen on 24-II devices
   Version 0.90 11/17/26 - more changes for bugs and reliability from Claude code review
   Version 0.95 11/22/26 - sequencer follows panel deletes and image changes; a new
                           entry's To is "+"; a missing To panel no longer blanks window 1;
                           "+" and the rotate switch skip panels with no image (---)
   Version 0.95 11/26/26 - Lua variables from a sensor are in your default units, like
                           gauges (S1 / 3.6 style fixes must be removed); a sensor
                           variable follows its sensor if the sensor list changes;
                           mph conversion fixed (was 1.4% off); a variable that is
                           NaN/inf (x / 0) no longer stops the settings being saved

   *** Don't forget to go update DFM-InsP.html with the new version number ***

   --------------------------------------------------------------------------------
--]]

-- major.minor.MMDD plus a letter for each build that day, as DFM-Maps does.
-- The TX's app list shows only the first 7 characters ("0.95.11"), so the
-- Settings title shows all of it
local InsPVersion = "0.95.1223a"

local LE

local InsP = {}
InsP.panels = {}
InsP.panelImages = {}
InsP.sensorLalist = {"..."}
InsP.sensorLslist = {"..."}
InsP.sensorIdlist = {0}
InsP.sensorPalist = {0}
InsP.sensorUnlist = {"-"}
InsP.sensorDplist = {0}
InsP.sensorTable = {}
InsP.variables = {}

local jsnVersion = 2

local teleSensors, txTeleSensors
local txSensorNames = {"txVoltage", "txBattPercent", "txCurrent", "txCapacity",
		       "rx1Percent", "rx1Voltage", "rx2Percent", "rx2Voltage",
		       "rxBVoltage", "rxBPercent", "photoValue"}
local txSensorUnits = {"V", "%", "mA", "mAh", "%", "V", "%", "V", "V", "%", " "}
local txSensorDP    = { 1,   0,    0,     0,   0,   1,   0,   1,   1,   0,   0}
local txRSSINames = {"rx1Ant1", "rx1Ant2", "rx2Ant1", "rx2Ant2",
		     "rxBAnt1", "rxBAnt2"}

InsP.settings = {}
InsP.settings.switchInfo = {}

local dataSources = {"Sensor", "Control", "Lua"} --, "Extension"}
local switches = {}
local stateSw = {}

-- message boxes: the app's short name first, since several apps may be
-- running; one centred line, clipped at both ends when too long, so keep
-- the whole text to 26 characters (fits a DS-24), details to print()
local function appMsg(s, t) system.messageBox("InsP: " .. s, t) end

local units = {}
local Screen = {}

units.typeList =  {
   temp   = {"°C","°F"},
   dist={"m", "ft",    "km",  "mi.",    "yd."},
   speed  = {"m/s", "ft./s", "km/h", "kmh", "kt.", "mph"},
   volume = {"ml", "l", "hl", "floz", "gal"},
   flow   = {"ml/m", "l/m", "oz/m", "gpm"}
}

units.typeName = {
   {dist="Distance"},
   {flow="Flow Rate"},
   {speed="Speed"},
   {temp = "Temperature"},
   {volume="Volume"}
}

units.toNative = {
   temp = {["°C"]=0, ["°F"]=0}, -- these are special cased in the conversions
   dist = {m=1,   ft=0.3048,  km=1000,  ["mi."] = 1609.34 , ["yd."] = 0.9144},
   speed = {["m/s"]=1, ["ft./s"]=0.3048, ["km/h"] = 0.2778, kmh = 0.2778,
      ["kt."] = 0.51444, ["mph"] = 0.44704 }, -- mph was 0.4407 (1.4% off) before 0.95.1126a
   volume = {ml=1, l=1000, hl = 100000, floz=29.5735, gal=3785.41},
   flow = {["ml/m"] = 1, ["l/m"] = 1000, ["oz/m"] = 29.5735, gpm=3785.41}
}

units.type = {
   ["°C"]="temp", ["°F"]="temp",
   m="dist", ft="dist", km="dist", ["mi."]="dist", ["yd."]="dist",
   ["m/s"]="speed", ["ft./s"]="speed", ["km/h"]="speed", kmh = "speed", ["kt."]="speed", mph="speed",
   ml="volume", l = "volume", hl = "volume", floz="volume", gal="volume",
   ["ml/m"]="flow", ["l/m"]="flow", ["oz/m"]="flow", gpm="flow"
}


local edit = {}
edit.ops = {"Center", "Value", "Label", "Text", "MMLbl", "TicLbl", "TicSpc", "MinMx", "Tape", "Chart"}
edit.dir = {"X", "Y", "Font", "DecPt"}
edit.fonts = {"Mini", "Normal", "Bold", "Big", "Maxi", "None"}
edit.fcode = {Mini=FONT_MINI, Normal=FONT_NORMAL, Bold=FONT_BOLD, Big=FONT_BIG, Maxi=FONT_MAXI,
	      None=-1}
edit.icode = {Mini=1, Normal=2, Bold=3, Big=4, Maxi=5, None=6}

-- sn field is short name for edit window disp
-- en field is 1 (ENABLED) or 0 (DISABLED) appearance for edit button 2 depending on gauge type
-- en elements follow edit.ops

edit.gaugeName = {
   roundNeedleGauge={sn="NdlG", en={0,1,1,0,1,1,1,1,0,0}},
   roundArcGauge=   {sn="ArcG", en={0,1,1,0,1,0,0,1,0,0}},
   virtualGauge=    {sn="VirG", en={1,1,1,0,0,0,0,1,0,0}},
   horizontalBar=   {sn="HBar", en={0,0,1,0,0,1,1,1,0,0}},
   sequencedTextBox={sn="SeqT", en={0,0,1,1,0,0,0,0,0,0}},
   stackedTextBox=  {sn="StkT", en={0,0,1,1,0,0,0,0,0,0}},
   panelLight=      {sn="PnlL", en={1,0,1,0,0,0,0,0,0,0}},
   rawText=         {sn="RawT", en={1,0,0,1,0,0,0,0,0,0}},
   verticalTape=    {sn="VerT", en={0,1,1,0,0,0,0,0,1,0}},
   artHorizon=      {sn="ArtH", en={0,1,1,0,0,0,0,0,0,0}},
   chartRecorder=   {sn="ChtR", en={0,0,1,0,0,0,0,1,0,1}},   
   verticalBar=     {sn="Vbar", en={0,0,1,0,0,1,1,1,0,0}}
}

local stampIndex = {t30 = 1, t60 = 2, t120= 3, t240 = 4, t480 = 5}
local stampVals  = {"t30", "t60", "t120", "t240", "t480"}
local stampTimes = {"0:30", "1:00", "2:00", "4:00", "8:00"}

local lua = {}
--lua.chunk = {}
-- lua.env was here
lua.index = 0
lua.txTelLastUpdate = nil -- nil until the first one (the clock can start negative)
lua.txTel = {}
lua.completePass = false

local subForm = 0
local appName = "DFM-InsP"
--local aDir = "Apps/DFM-InsP/"
local pDir = "Apps/DFM-InsP/Panels"
local bDir = "Apps/DFM-InsP/Backgrounds"
local fDir = "Apps/DFM-InsP/Functions"
local fmDir = "DFM-InsP/Functions"
local xDir  = "Apps/DFM-InsP/Extensions"
local xmDir = "DFM-InsP/Extensions"

local instImg1, instImg2
local backImg1, backImg2
local lastPanel1, lastPanel2 = 0, 0
local dispWindow, dispWindowLast, dispSave = 0, 0, 0

local savedRow = 1
local savedRow2 = 1
local savedRow3 = 1
local mmCI
local swtCI ={}

--local auxWin = 1
--local auxWinLast = 0

local appStartTime
local loopCPU = 0

-- CPU profile, for finding what keeps InsP over the TX's 100% Lua budget
-- (10 ms per callback). Each registered callback is timed, and marks inside
-- printForm split the time by stage and widget type. Every 5 s it prints
-- per-callback ms/call, the slowest call, and the highest system.getCPU()
-- seen, then each stage's average ms/call and its slowest single call (an
-- image decode happens in one frame only, so its average hides it; the
-- slowest frame is what the TX kills). Set prof.on = false to turn it off.
-- Each report is also appended to prof.file, opened and closed every time so
-- a run the TX kills keeps every report written before the kill
local prof = {on = false, file = "Apps/DFM-InsP/prof.log", sum = {}, n = {}, max = {}, tot = {}, cnt = {}, cpu = {},
	      top = {}, order = {}}

function prof.start(cb)
   if not prof.on then return end
   prof.cb = cb
   prof.t0 = system.getTimeCounter()
   prof.last = prof.t0
end

function prof.mark(tag)
   local cb = prof.cb
   if not cb then return end
   local now = system.getTimeCounter()
   local k = cb .. " " .. tag
   if not prof.sum[k] then
      prof.sum[k], prof.n[k], prof.max[k] = 0, 0, 0
      prof.order[#prof.order + 1] = k
   end
   local dt = now - prof.last
   prof.sum[k] = prof.sum[k] + dt
   if dt > prof.max[k] then prof.max[k] = dt end
   prof.n[k] = prof.n[k] + 1
   prof.last = now
end

-- print a line and keep it for the file
function prof.out(lines, s)
   print(s)
   lines[#lines + 1] = s
end

function prof.save(lines)
   local fp = io.open(prof.file, "a")
   if not fp then return end
   io.write(fp, table.concat(lines, "\n"), "\n")
   io.close(fp)
end

-- once, from init: a line in the file to mark the start of each run
function prof.begin(version)
   if not prof.on then return end
   local tx = system.getDeviceType and system.getDeviceType() or "?"
   local d = system.getDateTime and system.getDateTime()
   local when = d and string.format("%04d-%02d-%02d %02d:%02d:%02d", d.year, d.mon, d.day,
				    d.hour, d.min, d.sec) or ""
   prof.save({"", string.format("==== DFM-InsP %s profile start on %s, %s",
				tostring(version), tostring(tx), when)})
end

function prof.report()
   local lines = {}
   local cbs = {}
   for cb in pairs(prof.cnt) do cbs[#cbs + 1] = cb end
   table.sort(cbs)
   for _, cb in ipairs(cbs) do
      local n = prof.cnt[cb]
      prof.out(lines, string.format("InsP prof %s: %d calls, %.1f ms avg, %d ms max, getCPU max %d",
			  cb, n, prof.tot[cb] / n, prof.top[cb], prof.cpu[cb] or -1))
      for _, k in ipairs(prof.order) do
	 if k:sub(1, #cb + 1) == cb .. " " and prof.sum[k] > 0 then
	    prof.out(lines, string.format("   %-20s %5.1f avg %4d max  x%.1f", k:sub(#cb + 2),
				prof.sum[k] / n, prof.max[k], prof.n[k] / n))
	 end
      end
   end
   prof.save(lines)
   prof.sum, prof.n, prof.max, prof.order = {}, {}, {}, {}
   prof.tot, prof.cnt, prof.cpu, prof.top = {}, {}, {}, {}
end

function prof.stop()
   local cb = prof.cb
   if not cb then return end
   prof.mark("other")
   local now = prof.last
   prof.cnt[cb] = (prof.cnt[cb] or 0) + 1
   prof.tot[cb] = (prof.tot[cb] or 0) + now - prof.t0
   if now - prof.t0 > (prof.top[cb] or -1) then prof.top[cb] = now - prof.t0 end
   local c = system.getCPU()
   if c > (prof.cpu[cb] or -1) then prof.cpu[cb] = c end
   prof.cb = nil
   prof.next = prof.next or now + 5000
   if now >= prof.next then
      prof.next = now + 5000
      prof.report()
   end
end

-- wrap a callback so its time is counted under the name cb
function prof.wrap(cb, f)
   return function(...)
      if not prof.on then return f(...) end
      prof.start(cb)
      f(...)
      prof.stop()
   end
end
--local editText
local editWidget
local editWidgetType

local formN = {main=1, settings=102, inputs=100, editpanel=103, editgauge=104,
	       editlinks = 105, luavariables=108, resetall=101,
	       editlua = 107, panels=106, editpanelsub=110, backcolors=111, widgetcolors=112,
	       units=113,colors=114,more=115}

local formS = {[1]="main", [102]="settings", [100]="inputs", [103]="editpanel", [104]="editgauge",
   [105] = "editlinks", [108] = "luavariables", [101] = "resetall",
   [107] = "editlua", [106] = "panels", [110] = "editpanelsub", [111] = "backcolors",
   [112] = "widgetcolors", [113] = "units", [114] = "colors", [115] = "more"}

local MAXSAMPLE = 160
--local modSample = 0
--[[
local needle = {
   {-1,0},
   {-2,1},
   {-4,4},
   {-1,58},
   {1,58},
   {4,4},
   {2,1},
   {1,0}
}
--]]
--[[
local hSlider = {
   {0,0},
   {6,6},
   {-6,6}
}
--]]
local rectangle = {
   {-2,  -4},
   { 2,  -4},
   { 2,  -10},
   {-2,  -10}
}
--[[
local triangle = {
   {-4,1},
   {0,-5},
   {4,1}
}
--]]

local function addret()
   return InsP
end

local function setColorRGB(rgb)
   lcd.setColor(rgb.r, rgb.g, rgb.b)
end

local function makeRGB(t)
   return string.format("%s - rgb(%d,%d,%d)", t.colorname, t.red, t.green, t.blue)
end

local function showExternalPanel(fn)

   local locale = "EN"

   if not fn then return end
   
   if tonumber(system.getVersion()) > 5.01 then
      if select(2, system.getDeviceType()) == 1 then
	 system.openExternal("DOCS/DFM-INSP/"..string.upper(locale).."-"..
				string.upper(fn) ..".HTML")
      else
	 system.openExternal("Apps/DFM-InsP/Panels/"..locale.."-"..fn..".html")
      end
      return
   end
end

local function showExternal(ff)

   local locale = "EN"
   local fn = formS[ff]

   if not fn then return end
   
   if tonumber(system.getVersion()) > 5.01 then
      if select(2, system.getDeviceType()) == 1 then
	 system.openExternal("DOCS/DFM-INSP/"..string.upper(locale).."-"..
				string.upper(fn) ..".HTML")
      else
	 system.openExternal("Apps/DFM-InsP/Docs/"..locale.."-"..fn..".html")
      end
      return
   end
end

local function convertDispUnits(widget, sensor)

   local typ
   local sensorVal
   
   if sensor and sensor.unit then typ = units.type[sensor.unit] end
   local SeUnDisp = widget.SeUnDisp
   if (not SeUnDisp) and typ then SeUnDisp = InsP.settings.units[typ] end
   
   if sensor and sensor.value and typ and SeUnDisp and sensor.unit ~= SeUnDisp then
      if typ == "temp" then
	 if sensor.unit == "°F" then -- convert to °C
	    sensor.value = 5/9 * (sensor.value - 32)
	    sensor.unit = "°C"
	 else  -- convert to °F
	    sensor.value = 9/5 * sensor.value + 32
	    sensor.unit = "°F"
	 end
      else
	 sensor.value = sensor.value * units.toNative[typ][sensor.unit]
	 sensor.value = sensor.value / units.toNative[typ][SeUnDisp]
	 sensor.unit = SeUnDisp
      end
   end
   if sensor and sensor.value then sensorVal = sensor.value end

   return sensorVal
end

-- a value in unit u converted to the pilot's default units
-- (InsP.settings.units) within its units group (units.type); °C/°F special
-- cased. Returns value, unit; values in other units come back unchanged
local function convertValue(value, u)
   local typ = units.type[u]
   if not typ or not InsP.settings.units then return value, u end
   local want = InsP.settings.units[typ]
   if not want or u == want then return value, u end
   if typ == "temp" then
      if u == "°F" then return 5/9 * (value - 32), "°C" end
      return 9/5 * value + 32, "°F"
   end
   return value * units.toNative[typ][u] / units.toNative[typ][want], want
end

local function getSensorValue(SeId, SePa)
   if not SeId or not SePa or SeId == 0 then return nil end
   local s
   if system.getSensorValueByID then
      s = system.getSensorValueByID(SeId, SePa)
   else
      s = system.getSensorByID(SeId, SePa)
   end
   if s and s.valid then return s.value end
   return nil
end

-- each sensor's unit, read once (getSensorValueByID has no unit), for
-- converting Lua variables; keyed "SeId:SePa"
local sensorUnit = {}

-- a sensor's value in the pilot's default units, as gauges show it, or
-- nil while invalid: the cheap getSensorValueByID read, plus the unit
-- looked up once
local function getSensorValueConv(SeId, SePa)
   local v = getSensorValue(SeId, SePa)
   if not v then return nil end
   local key = SeId .. ":" .. SePa
   local u = sensorUnit[key]
   if not u then
      local s = system.getSensorByID(SeId, SePa)
      u = s and s.unit or ""
      -- the TX may send ° as one byte (Latin-1): make it UTF-8 like units.type
      if string.byte(u, 1) == 176 then u = string.char(194) .. u end
      sensorUnit[key] = u
   end
   return (convertValue(v, u))
end

local function getSensorByID(SeId, SePa)
   if not SeId or not SePa then return nil end
   --print("SeId, SePa", SeId, SePa)
   if SeId ~= 0 then
      local sensor
      sensor = system.getSensorByID(SeId, SePa)
      --if not (sensor and sensor.value and sensor.unit) then return sensor end
      if not (sensor and sensor.valid) then return nil end
      
      if string.byte(string.sub(sensor.unit, 1, 1)) == 176 then
	 sensor.unit = string.char(194) .. sensor.unit
      end

      --print("sensor in",
      --sensor.label, sensor.value, sensor.unit, units.type[sensor.unit])

      if sensor and sensor.value and sensor.unit then 
	 sensor.value, sensor.unit = convertValue(sensor.value, sensor.unit)
      end
      --print("sensor out", sens.value, sens.unit)
      return sensor
   end
   if SePa > 0 then -- txTel named
      local sensor={}
      sensor.value = lua.txTel[txSensorNames[SePa]] 
      sensor.unit  = InsP.sensorUnlist[teleSensors + SePa]
      sensor.decimals = InsP.sensorDplist[teleSensors + SePa]
      -- TX reports 0 until it has good data for txTel .. ruins max/min
      if system.getTimeCounter() - appStartTime > 200 then
	 sensor.valid = true
      else
	 sensor.valid = false
      end
      return sensor
   elseif SePa < 0 then -- txTel RSSI
      local NePa = -SePa
      local sensor = {}
      if not lua.txTel or not lua.txTel.RSSI then
	 print("DFM-InsP: RSSI nil", lua.txTel, lua.txTel.RSSI, NePa)
	 sensor.value = 0
	 sensor.unit = ""
	 sensor.decimals = 0
      else
	 sensor.value = lua.txTel.RSSI[NePa]
	 sensor.unit  = InsP.sensorUnlist[txTeleSensors + NePa]
	 sensor.decimals = InsP.sensorDplist[txTeleSensors + NePa]
      end
      -- TX reports 0 until it has good data for txTel .. ruins max/min
      if system.getTimeCounter() - appStartTime > 200 then
	 sensor.valid = true
      else
	 sensor.valid = false
      end
      return sensor
   end
end

local function readSensors(tt)
   local sensorLbl = "***"
   local l1, l2
   local sensors = system.getSensors()
   for _, sensor in ipairs(sensors) do
      if (sensor.label ~= "") then
	 if sensor.param == 0 then sensorLbl = sensor.label else
	    l1 = string.gsub(sensorLbl, "%W", "")
	    l2 = string.gsub(sensor.label, "%W", "")
	    table.insert(tt.sensorLalist, l1 .. "_" .. l2)
	    table.insert(tt.sensorLslist, sensor.label)	    
	    table.insert(tt.sensorIdlist, sensor.id)
	    table.insert(tt.sensorPalist, sensor.param)
	    table.insert(tt.sensorUnlist, sensor.unit)
	    table.insert(tt.sensorDplist, sensor.decimals)
	 end
      end
   end
   teleSensors = #tt.sensorLalist

   l1 = "txTel"
   for i, label in ipairs(txSensorNames) do
      table.insert(tt.sensorLalist, l1 .. "_" .. label)
      table.insert(tt.sensorLslist, label)	    
      table.insert(tt.sensorIdlist, 0)
      table.insert(tt.sensorPalist, i)
      table.insert(tt.sensorUnlist, txSensorUnits[i])
      table.insert(tt.sensorDplist, txSensorDP[i])
   end
   txTeleSensors = #tt.sensorLalist

   l1 = "txRSSI"
   for i, label in ipairs(txRSSINames) do
   table.insert(tt.sensorLalist, l1 .. "_" .. label)
      table.insert(tt.sensorLslist, label)	    
      table.insert(tt.sensorIdlist, 0)
      table.insert(tt.sensorPalist, -i)
      table.insert(tt.sensorUnlist, " ")
      table.insert(tt.sensorDplist, 0)
   end

   for i,v in ipairs(tt.sensorLalist) do
      tt.sensorTable[v] = {SeId = tt.sensorIdlist[i], SePa = tt.sensorPalist[i],
			   SeUn = tt.sensorUnlist[i], SeDp = tt.sensorDplist[i]}
   end
   
end

local function initPanels(tbl)
   tbl.panels = {}
   tbl.panels[1] = {}
   tbl.panelImages = {}
   tbl.panelImages[1] = {}
   tbl.panelImages[1].instImage = "---"
   tbl.panelImages[1].backImage = "---"
   --tbl.panelImages[1].auxWin = 1
end

local function prefix()
   local pf
   if (select(2, system.getDeviceType()) == 1) then pf = "" else pf = "/" end
   return pf
end

local function drawFilledBezel(xc,yc,w,h,z)
   local x = xc - w/2
   local y = yc - h/2
   --print(xc, yc, x, y, w, h, z)
   local ren = lcd.renderer()
   ren:reset()
   ren:addPoint(x, y+z)
   ren:addPoint(x+z, y)
   ren:addPoint(x+w-z, y)
   ren:addPoint(x+w, y+z)
   ren:addPoint(x+w, y+h-z)
   ren:addPoint(x+w-z, y+h)
   ren:addPoint(x+z, y+h)
   ren:addPoint(x, y+h-z)
   ren:renderPolygon()

end

local function drawTextCenter(x, y, str, font)
   if font and font < 0 then return end -- an "invisible" font :-)
   if not font then
      font = FONT_NORMAL
   end
   
   lcd.drawText(math.floor(x - lcd.getTextWidth(font, str)/2 + 0.5),
		math.floor(y - lcd.getTextHeight(font)/2 + 0.5), str, font)
end

local function keyExit(k)
   if k == KEY_5 or k == KEY_ESC then
      return true else return false end
end

local function drawShape(col, row, shape, f, rotation, x0, y0, r, g, b)

   local sinShape, cosShape
   local ren = lcd.renderer()
   local fw = f^0.55
   if not x0 then x0 = 0 end
   if not y0 then y0 = 0 end
   sinShape = math.sin(rotation)
   cosShape = math.cos(rotation)
   ren:reset()
   for _, point in pairs(shape) do
      ren:addPoint(
	 col + ((fw*point[1]+x0) * cosShape - (f*point[2]+y0) * sinShape + 0.5),
	 row + ((fw*point[1]+x0) * sinShape + (f*point[2]+y0) * cosShape + 0.5)
      ) 
   end
   ren:renderPolygon()
   if r and g and b then
      lcd.setColor(r,g,b)
      ren:renderPolyline(2)
   end
end

local function drawShapeXY(col, row, shape, f, rotation)

   local sinShape, cosShape
   local ren = lcd.renderer()
   local fw = f^0.55
   local x0,y0 = 0,0
   sinShape = math.sin(rotation)
   cosShape = math.cos(rotation)
   ren:reset()
   for _, point in pairs(shape) do
      ren:addPoint(
	 col + ((fw*point.x+x0) * cosShape - (f*point.y+y0) * sinShape + 0.5),
	 row + ((fw*point.x+x0) * sinShape + (f*point.y+y0) * cosShape + 0.5)
      ) 
   end
   ren:renderPolygon()
end

local function drawArc(theta, x0, y0, a0, ri, ro, im, alp)
   local ren = lcd.renderer()
   ren:reset()
   ren:addPoint(x0 - ri * math.cos(a0), y0 - ri * math.sin(a0))
   ren:addPoint(x0 - ro * math.cos(a0), y0 - ro * math.sin(a0))   
   
   for i=1,im-1,1 do
      ren:addPoint(x0 - ro * math.cos(a0 + i*theta/im), y0 - ro * math.sin(a0 + i*theta/im))
   end
   
   ren:addPoint(x0 - ro * math.cos(a0+theta), y0 - ro * math.sin(a0+theta))
   ren:addPoint(x0 - ri * math.cos(a0+theta), y0 - ri * math.sin(a0+theta))
   
   for i=im-1,1,-1 do
      ren:addPoint(x0 - ri * math.cos(a0+i*theta/im), y0 - ri * math.sin(a0+i*theta/im))
   end
   ren:renderPolygon(alp)
end

local function setToPanel(iisp)
   local fn
   local isp = iisp

   --print("setToPanel", iisp)
   
   if isp < 1 then isp = 1 end
   if isp > #InsP.panels then isp = #InsP.panels end
   InsP.settings.selectedPanel = isp

   if not InsP.panels[isp] then
      fn = pDir .. "/"..InsP.settings.panels[isp]..".json"
      print("DFM-InsP: <setToPanel> reading " .. fn)
      local file = io.readall(fn)
      local decode = file and json.decode(file)
      if decode and decode.panel then
	 InsP.panels[isp] = decode.panel
	 InsP.panelImages[isp].timestamp = decode.timestamp
	 print("DFM-InsP: New json format " .. tostring(decode.timestamp))
      else
	 InsP.panels[isp] = decode or {}
	 print("DFM-InsP: Old json format - no timestamp")	 
      end
   end
end
--[[
local function setToPanelName(pn)
   local isel = 0
   for i, p in ipairs(InsP.panelImages) do
      if p.instImage == pn then
	 isel = i
	 break
      end
   end
   if isel > 0 then
      setToPanel(isel)
   end
end
--]]
local function getPanelNumber(name)
   local num = 0
   for i, p in ipairs(InsP.panelImages) do
      if p.instImage == name then
	 num = i
	 break
      end
   end
   return num
end

-- remove sequencer entry k. Each entry's switch is saved under
-- "stateSwitch"..position (switches, switchInfo with seqIdx, pSave) and
-- init restores it by seqIdx, so the keys of entries k+1..n move down one
local function seqRemove(k)
   local n = #stateSw
   if k < 1 or k > n then return end
   local si = InsP.settings.switchInfo
   table.remove(stateSw, k)
   for j = k, n do -- j = k overwrites the deleted key, j = n clears the last
      local old, new = "stateSwitch" .. (j + 1), "stateSwitch" .. j
      switches[new] = switches[old] -- nil past the end
      si[new] = si[old]
      if si[new] then
	 si[new].seqIdx = j
	 system.pSave(new, switches[new])
      end
   end
end

-- the sequencer names panels by their image (From, To), so when a panel's
-- image changes the entries naming the old one follow it (newName), and
-- when the panel is deleted or cleared to "---" (no newName) they are
-- removed. Before, they kept naming a panel that was gone: the editor
-- showed them as "*" and "+", and in flight such a To blanked window 1
local function seqPanelChanged(old, newName)
   if not old or old == "---" or old == newName then return end
   local gone = 0
   for k = #stateSw, 1, -1 do
      local s = stateSw[k]
      if s.from == old or s.to == old then
	 if newName then
	    if s.from == old then s.from = newName end
	    if s.to == old then s.to = newName end
	 else
	    seqRemove(k)
	    gone = gone + 1
	 end
      end
   end
   if gone > 0 then
      print(string.format("DFM-InsP: removed %d sequencer entr%s for %s",
			  gone, gone == 1 and "y" or "ies", old))
      appMsg(string.format("%d seq. removed", gone))
   end
end

-- the next panel after p that has an image, wrapping round past the last;
-- p itself if no other panel has one. A "---" panel (added, no image
-- chosen yet, or cleared) only shows "No Panel Image", so the sequencer's
-- "+" and the rotate switch step over it
local function nextPanel(p)
   local n = #InsP.panelImages
   for k = 1, n do
      local q = ((p or 0) + k - 1) % n + 1
      local im = InsP.panelImages[q].instImage
      if im and im ~= "---" then return q end
   end
   if p and p >= 1 and p <= n then return p end
   return 1
end

local function accEnv(arg, typ)
   if type(arg) == "string" then
      local ivar = 0
      for i,v in ipairs(InsP.variables) do
	 if v.name == arg then
	    ivar = i
	    break
	 end
      end
      if ivar > 0 then
	 return InsP.variables[ivar][typ]
      else
	 return nil
      end
   else
      return nil
   end
end


lua.env = {string=string, math=math, table=table, print=print,
	   tonumber=tonumber, tostring=tostring, pairs=pairs,
	   require=require, ipairs=ipairs, type=type, abs=math.abs, sqrt=math.sqrt,
	   getSensorByID=(function(a1,a2) return system.getSensorByID(a1,a2) end),
	   minV = (function(a1) return accEnv(a1, "min") end),
	   maxV = (function(a1) return accEnv(a1, "max") end),
	   avgV = (function(a1) return accEnv(a1, "avg") end),
	   
}

-- Pilot variable names. Other variables' expressions and gauges with a Lua
-- input refer to a variable by its name (minV('S1') too), so a rename is
-- carried into them, a variable in use can't be deleted, and a new name
-- must be a Lua name that nothing else has

-- names the expressions already use: lua.env as above (not the sensor
-- labels added to it later), val, _ptr and Lua's keywords
local reservedNames = {val = true, _ptr = true}
for k in pairs(lua.env) do reservedNames[k] = true end
for k in string.gmatch("and break do else elseif end false for function goto if in " ..
			  "local nil not or repeat return then true until while", "%a+") do
   reservedNames[k] = true
end

-- the pattern for a name as a whole word: S1 is not part of S10
local function namePattern(name)
   return "%f[%w_]" .. string.gsub(name, "%p", "%%%0") .. "%f[^%w_]"
end

-- what uses variable name (besides variable self): a list of
-- {text for the pilot, owner table with a luastring}
local function nameUsers(name, self)
   local pat, users = namePattern(name), {}
   for _, v in ipairs(InsP.variables) do
      if v ~= self and v.source == "Lua" and v.luastring and v.luastring[1] and
      string.find(v.luastring[1], pat) then
	 users[#users + 1] = {what = v.name, owner = v}
      end
   end
   for ip, panel in ipairs(InsP.panels) do
      for iw, w in ipairs(panel) do
	 if w.dataSrc == "Lua" and w.luastring and w.luastring[1] and
	 string.find(w.luastring[1], pat) then
	    users[#users + 1] = {what = "a gauge", owner = w,
				 where = "panel " .. ip .. " widget " .. iw ..
				    " (" .. tostring(w.label or w.type) .. ")"}
	 end
      end
   end
   return users
end

-- the reason a variable can't be named name, or nil
local function badVariableName(name, self)
   if not string.match(name, "^[%a_][%w_]*$") or reservedNames[name] then
      return reservedNames[name] and "name in use" or "not a valid name"
   end
   for _, v in ipairs(InsP.variables) do
      if v ~= self and v.name == name then return "name in use" end
   end
   for _, f in ipairs(lua.funcext or {}) do
      if f.name == name or f.name == name .. "(" then return "name in use" end
   end
end

-- rename variable var to name in every expression that uses it. Panel
-- text ('name', luaE:) comes from the website's panel file and isn't
-- changed, nor are extensions that look a variable up by name: both are
-- listed on the console
local function renameVariable(var, name)
   local old = var.name
   if old and old ~= "" then
      local pat = namePattern(old)
      for _, u in ipairs(nameUsers(old, var)) do
	 u.owner.luastring[1] = string.gsub(u.owner.luastring[1], pat, name)
	 print("DFM-InsP: " .. old .. " -> " .. name .. " in " .. (u.where or u.what))
      end
      for ip, panel in ipairs(InsP.panels) do
	 for iw, w in ipairs(panel) do
	    for _, t in ipairs(type(w.text) == "table" and w.text or {}) do
	       if type(t) == "string" and string.find(t, pat) then
		  print("DFM-InsP: panel " .. ip .. " widget " .. iw .. " text still says " ..
			   old .. " (change it on the website): " .. t)
		  break
	       end
	    end
	 end
      end
   end
   var.name = name
end

local pCallErr = 0
local luaLoadErr = 0

local function evaluateLua(es, luastring, val)
   local luaReturn = ""
   local err, status, result
   local varenv = {}

   -- for now, copy the std env and add the variables each time we are called
   -- inefficient but can improve later
   -- assume that setVariables has been called first so that all variables are
   -- up-to-date

   --print("evaluateLua: es, luastring, val", es, luastring, val)
   
   for k,v in pairs(lua.env) do
      varenv[k] = v
   end

   -- add in the external function modules
   
   for _,v in ipairs(lua.funcext) do
      if string.sub(v.name, -1) == "(" then -- func names have "foo(" for convenience
	 varenv[string.sub(v.name, 1, -2)] = v.func 
      else
	 varenv[v.name] = v.func
      end
   end

   -- and finally the special "val" and "_ptr" variables
   --local sn
   for _,v in ipairs(InsP.variables) do
      --sn = InsP.sensorLalist[v.sensor]
      --InsP.variables[i].value = lua.env[sn]
      varenv[v.name] = v.value
   end

   varenv["_ptr"] = InsP
   if val then varenv["val"] = val end
   
   if luastring and lua.completePass then
      if es == "E" then
	 lua.chunk, err = load("return "..luastring,"","t", varenv)
      elseif es == "S" then
	 lua.chunk, err = load(luastring,"","t", varenv)
      else
	 err = "lua exp or stmt not present"
      end

      lua.loadErr = err
      
      if err then
	 luaLoadErr = luaLoadErr + 1
	 --if luaLoadErr < 10 then
	    --print("DFM-InsP - lua load error: " .. err)
	 --end
	 luaReturn = "<load Error>"
      end
      
      if not err then
	 status, result = pcall(lua.chunk)
	 if not status then
	    pCallErr = pCallErr + 1
	    if pCallErr < 10 then
	       print("DFM-InsP - pcall error: " .. result)
	       print("DFM-InsP - lua: ", luastring)
	    end
	    
	    luaReturn = "Check lua console"
	 else
	    luaReturn = result
	 end
      end
   end
   --print("evaluate ret", luaReturn, type(luaReturn))
   return luaReturn or "<no value>"
end

local setVarIndex = 0
local function setVariables()
   --print("setVariables")
   local nvar = #InsP.variables
   local i, var
   local doPerLoop = 6
   for _ = 1, math.min(doPerLoop, nvar) do
   --for i, var in ipairs(InsP.variables) do
      setVarIndex = setVarIndex + 1
      if setVarIndex > nvar then
	 setVarIndex = 1
      end
      i = setVarIndex
      var = InsP.variables[i]
      if InsP.variables[i].source == "Sensor" then
	 --local name = InsP.sensorLalist[var.sensor]
	 --InsP.variables[i].value = lua.env[name]
	 -- by the sensor's id and param (as gauges do), so the variable
	 -- follows its sensor if the sensor list changes; the list index
	 -- only for variables saved without them
	 local id, pa = var.SeId, var.SePa
	 if not id or id == 0 then
	    id = InsP.sensorIdlist[var.sensor]
	    pa = InsP.sensorPalist[var.sensor]
	 end
	 -- in the pilot's default units, like gauges (docs: Units)
	 local v = getSensorValueConv(id, pa)
	 if v then InsP.variables[i].value = v end
      elseif InsP.variables[i].source == "Lua" then
	 InsP.variables[i].value = evaluateLua("E", InsP.variables[i].luastring[1])
	 if type(InsP.variables[i].value) ~= "number" then
	    InsP.variables[i].value = 0
	 end
	 --print("setV 2", InsP.variables[i].value, type(InsP.variables[i].value))
	 --print("setV 2", i, var.name, "*"..var.value.."*", InsP.variables[i].luastring[1])
      elseif InsP.variables[i].source == "Control" then -- control
	 local info = system.getSwitchInfo(switches[InsP.variables[i].control])
	 if info then InsP.variables[i].value = info.value end
      end
      if var.value then
	 if not var.min or var.value < var.min then
	    var.min = var.value
	 end
	 if not var.max or var.value > var.max then
	    var.max = var.value
	 end
	 if not var.avg then
	    var.count = 1
	    var.sum = var.value 
	    var.avg = var.value
	    if not var.avgtype then var.avgtype = 1 end
	    if not var.avgnumber then var.avgnumber = 10 end
	 else
	    --if i == 4 then print(var.avgtype, var.avgnumber) end
	    if var.avgtype == 1 then -- general average
	       var.sum = var.sum + var.value
	       var.count = var.count + 1
	       var.avg = var.sum / var.count
	    else -- running average
	       var.avg = (var.value - var.avg) / var.avgnumber + var.avg
	    end
	 end
      end
   end
end

local function evaluate(es, luastring, val)
   setVariables()
   return evaluateLua(es, luastring, val)
end

local function expandStr(stri, val, widget)

   local str, stro
   
   if not stri then return "" end
   
   -- first check if it's lua expression

   if string.find(stri, "luaE:") == 1 then
      return evaluate("E", string.sub(stri, 6, -1), val)
   end

   if string.find(stri, "luaS:") == 1 then
      return evaluate("S", string.sub(stri, 6, -1), val)
   end

   -- or an escaped :luaE or :luaS
   
   if string.find(stri, "%%luaE:") == 1 or string.find(stri, "%%luaS:") == 1 then 
      str = string.sub(stri, 2, -1)
   else
      str = stri
   end

   -- if not .. substitute sensor value for 'v', sensor unit for 'u'
   
   stro = str
   for ww in string.gmatch(str, "(%b'')") do
      local q1, q2 = string.find(stro, ww)
      if q1 and q2 then
	 local v
	 local bb,aa
	 local fmt
	 local cc = string.sub(ww,2,2)
	 local dd = string.sub(ww,2,-2)
	 bb,aa = string.match(dd, "(.+)%.(.+)")
	 if aa and (aa == "0") then fmt = "%.0f" end
	 if aa and (aa == "1") then fmt = "%.1f" end
	 if aa and (aa == "2") then fmt = "%.2f" end
	 if cc == 'v' then
	    if val then
	       if not fmt then
		  fmt = string.format("%%.%df", widget.SeDp or 1)
	       end
	       v = string.format(fmt, val)
	    else
	       v = "---"
	    end
	 elseif cc == 'u' then
	    if widget.SeUnDisp then
	       v = widget.SeUnDisp
	    elseif widget.SeUn then
	       v = widget.SeUn
	    else
	       v = ""
	    end
	 else -- see if the single quoted item is a variable .. else leave it in
	    --setVariables() -- causing excessive cpu usage .. now called from loop()
	    cc = string.sub(ww, 2, -2)
	    v = ww
	    --print("ww,cc", ww, cc, bb, aa, fmt)
	    if aa then cc = bb end
	    for _,var in ipairs(InsP.variables) do
	       if cc == var.name then
		  --print("match", cc, var.value)
		  if var.value then
		     --print("var.value", var.value, type(var.value))
		     if type(var.value) == "number" then
			if fmt then
			   v = string.format(fmt, var.value)
			else
			   v = string.format("%.2f", var.value)
			end
		     else
			v="---"
		     end
		  else
		     v = ww
		  end
		  break
	       end
	    end
	 end
	 local b = string.sub(stro, 1, q1 - 1)
	 local a = string.sub(stro, q2 + 1, -1)
	 stro = b .. v .. a
      end
   end
   return stro
end

local function newpanel()
   local is = InsP.settings
   --print("key 3 add panel")
   local ii = #InsP.panels+1
   InsP.panels[ii] = {}
   InsP.panelImages[ii] = {}
   is.selectedPanel = #InsP.panels
   InsP.panelImages[is.selectedPanel].instImage = "---"
   InsP.panelImages[is.selectedPanel].backImage = "---"
   lastPanel1 = 0 -- force reread of png files
   lastPanel2 = 0
   setToPanel(#InsP.panels)
   form.reinit(formN.panels)
end

local function keyForm(key)
   
   local is = InsP.settings
   local ip = InsP.panels
   local sp = is.selectedPanel

   if key == KEY_MENU then
      form.preventDefault()
      print("subForm", subForm)
      if subForm ~= formN.panels then
	 showExternal(subForm)
      else
	 local foc = form.getFocusedRow() - 1
	 print("foc", foc)
	 if foc > 0 then
	    local pname = InsP.panelImages[foc].instImage
	    --print("pname: " .. pname)
	    showExternalPanel(pname)
	 end
      end
      return
   end
   
   if subForm == formN.main then
      if key == KEY_1 then
	 showExternal(subForm)
      end
      
      if key == KEY_2 then
	 if not sp then return end
	 local temp = sp
	 temp = temp + 1
	 if temp > #ip  then is.selectedPanel = 1 else is.selectedPanel = temp end
	 setToPanel(is.selectedPanel)
	 form.reinit(1)
      end
   end

   if subForm == formN.luavariables then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end

      if key == KEY_3 then -- add variable
	 local l
	 local found
	 for i=1,1000,1 do
	    found = false
	    for _,v in ipairs(InsP.variables) do
	       if v.name == "S"..i then found = true break end
	    end
	    if not found then l = i break end
	 end
	 
	 table.insert(InsP.variables,
		      {name="S"..l, source = 1, luastring={}, sensor = 0, SeId = 0, SePa = 0,
		       control = 0, avgtype = 1, avgnumber = 10})
	 form.reinit(formN.luavariables)
	 return
      end

      if key == KEY_2 then -- remove variable
	 local row = form.getFocusedRow()
	 if not row or row > #InsP.variables or not InsP.variables[row] then return end
	 -- refused while another variable or a gauge uses it
	 local users = nameUsers(InsP.variables[row].name, InsP.variables[row])
	 if #users > 0 then
	    for _, u in ipairs(users) do
	       print("DFM-InsP: " .. InsP.variables[row].name .. " is used by " .. (u.where or u.what))
	    end
	    appMsg(InsP.variables[row].name .. " used by " .. users[1].what)
	    return
	 end
	 if InsP.variables[row].source == "Control" then
	    local cvarName = InsP.variables[row].control
	    if not cvarName then
	       print("InsP.variables[row].control nil for row", row)
	    else
	       switches[cvarName] = nil
	       InsP.settings.switchInfo[cvarName] = nil
	    end
	 end
	 table.remove(InsP.variables, row)
	 form.reinit(formN.luavariables)
	 return
      end
   end
   
   if subForm == formN.editlua then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end

      --print("formN.editlua, savedRow, savedRow2", savedRow, savedRow2)

      -- YUK! savedRow = 3 and savedRow = 6 refer to what line in the main
      -- panel is "Input" and "Lua variables" respectively .. this is bad bad bad
      -- in case things rearrange
      
      if savedRow == 3 then -- sensors top level command
	 local ssp = InsP.settings.selectedPanel
	 --print("ssp, savedRow, savedRow2", sp, savedRow, savedRow2)
	 if not InsP.panels[ssp][savedRow2].luastring then
	    InsP.panels[ssp][savedRow2].luastring = {}
	 end
	 LE.luaEditKey(InsP.panels[ssp][savedRow2], 1, key, evaluate)
      elseif savedRow == 6 then -- lua variables top level command
	 --print("about to editkey", InsP.variables[savedRow2].name)
	 LE.luaEditKey(InsP.variables[savedRow2], 1, key, evaluate)	 
      end
      
   end
   
   if subForm == formN.panels then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end
      if key == KEY_1 then
	 InsP.settings.window1Panel = form.getFocusedRow() - 1
	 form.reinit(formN.panels)
      end
      if key == KEY_2 then
	 InsP.settings.window2Panel = form.getFocusedRow() - 1
	 form.reinit(formN.panels)
      end
      if key == KEY_3 then -- add panel
	 newpanel()
      end
      if key == KEY_4 then -- delete panel
	 local row = form.getFocusedRow() - 1
	 if row < 1 or  row > #InsP.panels then return end

	 -- remove switchInfo "soft switch" data for this panel
	 for k,_ in pairs(InsP.settings.switchInfo) do
	    if  string.match(k, "(.+)%-") == InsP.panelImages[row].instImage then
	       InsP.settings.switchInfo[k] = nil
	       switches[k] = nil
	    end
	 end

	 seqPanelChanged(InsP.panelImages[row].instImage)
	 table.remove(InsP.panels, row)
	 table.remove(InsP.panelImages, row)

	 -- the windows and the selected panel hold panel numbers: a panel after
	 -- the deleted one moved up one place. (Finding them again by image name
	 -- picked the wrong one when two panels shared an image, or were "---")
	 if is.window1Panel == row then
	    appMsg("W1 panel deleted")
	    is.window1Panel = 1
	 elseif is.window1Panel > row then
	    is.window1Panel = is.window1Panel - 1
	 end
	 if is.window2Panel == row then -- window 2 off (0) stays off
	    appMsg("W2 panel deleted")
	    is.window2Panel = math.min(#InsP.panels, 2)
	 elseif is.window2Panel > row then
	    is.window2Panel = is.window2Panel - 1
	 end
	 lastPanel1, lastPanel2 = 0, 0 -- same number may now be a different panel

	 if row == is.selectedPanel then
	    --system.messageBox("Selected Panel deleted")
	    is.selectedPanel = 1
	 elseif is.selectedPanel > row then
	    -- the panel being edited moved up one place
	    is.selectedPanel = is.selectedPanel - 1
	 end
	 
	 if #InsP.panels < 1 then
	    initPanels(InsP)
	    is.window1Panel = 1
	    is.window2Panel = 0
	 end
	 setToPanel(is.selectedPanel)
	 form.reinit(formN.panels)
      end
   end
   
   if subForm == formN.inputs then
      if keyExit(key) and key ~= KEY_ENTER then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end
      if key == KEY_1 or key == KEY_ENTER then -- edit
	 savedRow2 = form.getFocusedRow()
	 savedRow3 = form.getFocusedRow()
	 form.reinit(formN.editgauge) 
      end
   end

   if subForm == formN.settings then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end
   end

   if subForm == formN.editgauge then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(formN.inputs)
	 return
      end
   end

   if subForm == formN.editpanelsub then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(formN.editpanel)
	 return
      end
      if key == KEY_2 and (editWidget.type == "sequencedTextBox" or editWidget.type == "rawText")  then
	 table.remove(editWidget.text, form.getFocusedRow())
	 if #editWidget.text < 1 then
	    editWidget.text = {"..."}
	 end
	 form.reinit(formN.editpanelsub)
      end
      if key == KEY_3 and (editWidget.type == "sequencedTextBox" or editWidget.type == "rawText") then
	 table.insert(editWidget.text, "...")
	 form.reinit(formN.editpanelsub)
      end
   end
   
   if subForm == formN.editpanel then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 -- dispSave is 0 if the editor never drew a frame (it borrows window 1
	 -- in prtForm); 0 would blank window 1. closeForm checks the same way
	 if dispSave ~= 0 then
	    InsP.settings.window1Panel = dispSave
	    dispSave = 0 -- ready for next time
	    lastPanel1 = 0 -- force re-read
	 end
	 return
      end

      local ipsp = InsP.panels[InsP.settings.selectedPanel]
      local ipeg = ipsp[edit.gauge]
      if not ipeg then return end
      
      local en = edit.gaugeName[ipeg.type].en[edit.opsIdx]
      local eo = edit.ops[edit.opsIdx]
      local ed = edit.dir[edit.dirIdx]
      local en4

      local et, editState
      if key ~= KEY_RELEASED then
	 et, editState = form.getButton(4)
      end
      
      if key == KEY_RELEASED then -- set up for next press
	 form.setButton(1, "Select", ENABLED)
	 form.setButton(2, string.format("%s", edit.ops[edit.opsIdx]), en)
	 form.setButton(3, string.format("%s", edit.dir[edit.dirIdx]), ENABLED)	 	 
	 if (eo == "Text" or eo == "MinMx" or eo == "Label" or eo == "Tape" or eo == "Chart")
	 and en == 1 then
	    en4 = ENABLED
	 else
	    en4 = DISABLED
	 end
	 form.setButton(4, "Edit", en4)
      elseif key == KEY_1 then
	 edit.gauge = edit.gauge + 1
	 if edit.gauge > #ipsp then edit.gauge = 1 end
	 --ipeg = ipsp[edit.gauge] 
      elseif key == KEY_2  then
	 edit.opsIdx = edit.opsIdx + 1
	 if edit.opsIdx > #edit.ops then edit.opsIdx = 1 end
      elseif key == KEY_3  then
	 edit.dirIdx = edit.dirIdx + 1
	 if edit.dirIdx > #edit.dir then edit.dirIdx = 1 end
      elseif key == KEY_4 and editState ~= 0 then
	 editWidget = ipeg
	 editWidgetType = eo
	 --print("calling Edit", eo)
	 form.reinit(formN.editpanelsub)
      elseif key == KEY_UP or key == KEY_DOWN then
	 local inc
	 if key == KEY_UP then inc = 1 else inc = -1 end
	 -- hack: make TicSpc work with X or Y or Font
	 if eo == "TicSpc" then ed = "Font" end
	 
	 if ed == "X" then
	    if eo == "Value" and ipeg.xV then
	       ipeg.xV = ipeg.xV + inc
	    end
	    
	    if eo == "Label" and ipeg.xL then
	       ipeg.xL = ipeg.xL + inc
	    end

	    if eo == "Text" and ipeg.xT then
	       ipeg.xT = ipeg.xT + inc
	    end
	    
	    if eo == "MMLbl" and ipeg.xLV and ipeg.xRV then
	       ipeg.xLV = ipeg.xLV + inc
	       ipeg.xRV = ipeg.xRV - inc
	    end

	    if eo == "Center" and ipeg.xPL then
	       ipeg.xPL = ipeg.xPL + inc
	    end

	    if eo == "Center" and ipeg.xRT then
	       ipeg.xRT = ipeg.xRT + inc
	    end

	 elseif ed == "Y" then
	    if eo == "Value" and ipeg.yV then
	       ipeg.yV = ipeg.yV + inc
	    end
	    
	    if eo == "Label" and ipeg.yL then
	       ipeg.yL = ipeg.yL + inc	       
	    end

	    if eo == "Text" and ipeg.yT then
	       ipeg.yT = ipeg.yT + inc
	    end
	    
	    if eo == "MMLbl" and ipeg.yLV and ipeg.yRV then
	       ipeg.yLV = ipeg.yLV + inc
	       ipeg.yRV = ipeg.yRV + inc
	    end

	    if eo == "Center" and ipeg.yPL then
	       ipeg.yPL = ipeg.yPL + inc
	    end

	    if eo == "Center" and ipeg.yRT then
	       ipeg.yRT = ipeg.yRT + inc
	    end

	 elseif ed == "Font" then
	    if eo == "Value" and ipeg.fV then
	       local i = edit.icode[ipeg.fV]
	       i = i + inc
	       if i > #edit.fonts then i = 1 end
	       if i < 1 then i = #edit.fonts end
	       --print("Setting .fV")
	       ipeg.fV = edit.fonts[i]
	    end
	    
	    if eo == "Label" and ipeg.fL then
	       local i = edit.icode[ipeg.fL]
	       i = i + inc
	       if i > #edit.fonts then i = 1 end
	       if i < 1 then i = #edit.fonts end
	       ipeg.fL = edit.fonts[i]
	    end

	    if eo == "Text" and ipeg.fT then
	       local i = edit.icode[ipeg.fT]
	       i = i + inc
	       if i > #edit.fonts then i = 1 end
	       if i < 1 then i = #edit.fonts end
	       ipeg.fT = edit.fonts[i]
	    end

	    if eo == "MMLbl" and ipeg.fLRV then
	       local i = edit.icode[ipeg.fLRV]
	       i = i + inc
	       if i > #edit.fonts then i = 1 end	       
	       if i < 1 then i = #edit.fonts end
	       ipeg.fLRV = edit.fonts[i]
	    end

	    if eo == "TicLbl" and ipeg.fTL then
	       local i = edit.icode[ipeg.fTL]
	       i = i + inc
	       if i > #edit.fonts then i = 1 end	       
	       if i < 1 then i = #edit.fonts end
	       ipeg.fTL = edit.fonts[i]
	    end

	    if eo == "TicSpc" and ipeg.TS then
	       if ipeg.TS + inc > -100 and ipeg.TS + inc < 100 then
		  ipeg.TS = ipeg.TS + inc
	       end
	    end
	    
	 elseif ed == "DecPt" then
	    if eo == "TicLbl" and ipeg.dp then
	       if ipeg.dp + inc >= 0 and ipeg.dp + inc <= 2 then
		  ipeg.dp = ipeg.dp + inc
	       end
	       if ipeg.tickDigits == "Auto" then
		  ipeg.tickDigits = ipeg.dp
	       end
	    end
	    if eo == "MMLbl" and ipeg.dp then
	       if ipeg.dp + inc >= 0 and ipeg.dp + inc <= 2 then
		  ipeg.dp = ipeg.dp + inc
	       end
	       if ipeg.tickDigits == "Auto" then
		  ipeg.tickDigits = ipeg.dp
	       end
	    end
	    if eo == "Value" and ipeg.decPt then
	       if ipeg.decPt + inc >= 0 and ipeg.decPt + inc <= 2 then
		  ipeg.decPt = ipeg.decPt + inc
	       end
	    end
	 end
      end
   end

   if subForm == formN.editlinks then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end
      if key == KEY_1 then
	 -- To "+" (next panel) is what the screen shows for a new entry; it
	 -- was "*", which in flight was looked up as a panel name
	 table.insert(stateSw, {switch=nil, dir=1, from="*", to="+", lastSw=0})
	 form.setFocusedRow(#stateSw + 1)
	 form.reinit(formN.editlinks)
      elseif key == KEY_2 then
	 -- each entry's switch is saved under "stateSwitch"..position (switches,
	 -- switchInfo with seqIdx, pSave) and init restores it by seqIdx, so
	 -- after removing entry k the keys of entries k+1..n move down one
	 seqRemove(form.getFocusedRow() - 1)
	 form.reinit(formN.editlinks)
      end
   end
   
   if subForm == formN.backcolors then
      if keyExit(key) then
	 form.preventDefault()
	 -- see if a new background color was set for a panel and update if so
	 for i,p in ipairs(InsP.panelImages) do
	    --print("exiting .. setting to", p.newBackImage)
	    if p.newBackImage then
	       InsP.panelImages[i].backImage = p.newBackImage
	       InsP.panelImages[i].newBackImage = nil
	       lastPanel1, lastPanel2 = 0, 0 -- force re-read of backgnd color
	    end
	 end
	 
	 form.reinit(1)
	 return
      end
      if key == KEY_2 then -- delete
	 local fr = form.getFocusedRow()
	 if fr - 1 > 0 then
	    table.remove(InsP.colors, fr - 1)
	    form.reinit(formN.backcolors)
	 end
      elseif key == KEY_3 then -- add
	 table.insert(InsP.colors, {colorname="newcolor", red=0, green=0, blue=0})
	 form.reinit(formN.backcolors)
      end
      return
   end

   if subForm == formN.widgetcolors then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(1)
	 return
      end
      if key == KEY_2 then -- delete
	 local fr = form.getFocusedRow()
	 if fr - 1 > 0 then
	    table.remove(InsP.widgetColors, fr - 1)
	    form.reinit(formN.widgetcolors)
	 end
      elseif key == KEY_3 then -- add
	 table.insert(InsP.widgetColors, {colorname="newcolor", red=0, green=0, blue=0})
	 savedRow2 = #InsP.widgetColors
	 form.reinit(formN.widgetcolors)
      end
      return
   end

   if subForm == formN.units then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(formN.settings)
	 return
      end
   end

   if subForm == formN.colors then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(formN.settings)
	 return
      end
   end

   if subForm == formN.more then
      if keyExit(key) then
	 form.preventDefault()
	 form.reinit(formN.luavariables)
	 return
      end
   end
   
end

local function changedSensor(val, i, ip)
   ip[i].SeId = InsP.sensorIdlist[val]
   ip[i].SePa = InsP.sensorPalist[val]
   ip[i].SeUn = InsP.sensorUnlist[val]
   ip[i].SeDp = InsP.sensorDplist[val]
   ip[i].SeLa = InsP.sensorLalist[val]
   ip[i].SeUnDisp = nil
   form.reinit(formN.editgauge)
end

local function changedAHSensor(val, i, ip, rp)
   if rp == "roll" then
      ip[i].SeId = 0
      ip[i].SePa = 0      
      ip[i].rollSeId = InsP.sensorIdlist[val]
      ip[i].rollSePa = InsP.sensorPalist[val]
      ip[i].rollSeUn = InsP.sensorUnlist[val]
      ip[i].rollSeDp = InsP.sensorDplist[val]
      ip[i].rollSeLa = InsP.sensorLalist[val]
   elseif rp == "pitch" then
      ip[i].SeId = 0
      ip[i].SePa = 0      
      ip[i].pitchSeId = InsP.sensorIdlist[val]
      ip[i].pitchSePa = InsP.sensorPalist[val]
      ip[i].pitchSeUn = InsP.sensorUnlist[val]
      ip[i].pitchSeDp = InsP.sensorDplist[val]
      ip[i].pitchSeLa = InsP.sensorLalist[val]
   end
end

local function panelChanged(val, sp)
   local fn
   local decodedfile
   --local ii
   --local bi
   --local instImg
   local pv = InsP.settings.panels[val]

   --print("panelChanged val, sp", val, sp)

   -- a panel's image name is its identity (the website's png/json pair; the
   -- sequencer and soft switches refer to panels by it), so two panels may
   -- not use the same image. "---" (val 1, no panel yet) may repeat
   if val ~= 1 then
      for j, p in ipairs(InsP.panelImages) do
	 if j ~= sp and p.instImage == pv then
	    print("DFM-InsP: " .. pv .. " is already panel " .. j)
	    appMsg("image is panel " .. j)
	    form.reinit(formN.panels) -- the selectbox shows the old image again
	    return
	 end
      end
   end
   
   if val ~= 1 then
      --ii = InsP.panelImages[sp].instImage
      --bi = InsP.panelImages[sp].backImage
      fn = pDir .. "/"..pv..".json"
      --print("panelChanged reading fn sp pv", fn, sp, pv)
      local file = io.readall(fn)

      decodedfile =  file and json.decode(file)
      if decodedfile and decodedfile.panel then
	 InsP.panels[sp] = decodedfile.panel
	 InsP.panelImages[sp].timestamp = decodedfile.timestamp
	 print("DFM-InsP: new json format " .. tostring(decodedfile.timestamp))
      else
	 InsP.panels[sp] = decodedfile or {}
	 print("DFM-InsP: old json format - no timestamp")
      end
      seqPanelChanged(InsP.panelImages[sp].instImage, pv)
      InsP.panelImages[sp].instImage = pv
      -- force reload of panels
      lastPanel1 = 0
      lastPanel2 = 0
      --print("sp, #InsP.panels", sp, #InsP.panels)
      if sp == 1 and #InsP.panels == 1  then
	 InsP.settings.window1Panel = sp
      end
      if sp == 2 and #InsP.panels == 2 then
	 InsP.settings.window2Panel = sp
      end
   else
      -- the windows hold panel numbers: compare with the panel cleared (sp),
      -- not the selectbox item (val is always 1, "---", here)
      if (InsP.settings.window1Panel or 0) == sp then
	 InsP.settings.window1Panel = 1
      end
      if (InsP.settings.window2Panel or 0) == sp then
	 InsP.settings.window2Panel = 0
      end
      --instImg = nil
      --InsP.panelImages[sp].instImage = nil
      seqPanelChanged(InsP.panelImages[sp].instImage)
      InsP.panels[sp] = {}
      InsP.panelImages[sp].instImage = "---"
      InsP.panelImages[sp].backImage = "---"
      lastPanel1 = 0
      lastPanel2 = 0
   end
   form.reinit(formN.panels)
end

local function backGndChanged(val, sp, tbl)
   if val ~= 1 then
      InsP.panelImages[sp].backImage = tbl[val]
      --print("set Panel1Images["..sp.."].backImage to", tbl[val])
   else
      InsP.panelImages[sp].backImage = nil
   end
   -- force reread of backgrounds
   lastPanel1 = 0
   lastPanel2 = 0
end

local function changedSwitch(val, switchName, j, wid)
   local Invert = 1.0
   
   local swInfo = system.getSwitchInfo(val)

   system.pSave(switchName, val)
   --print("changedSwitch pSave", switchName, val)
   
   local swTyp = string.sub(swInfo.label,1,1)
   if swInfo.assigned then
      if string.sub(swInfo.mode,-1,-1) == "I" then Invert = -1.0 end
      local prop = string.find(swInfo.mode, "P")
      if prop or swInfo.value == Invert or swTyp == "L" or swTyp =="M" then
	 switches[switchName] = val
	 InsP.settings.switchInfo[switchName] = {} 
	 if j then -- special adder for sequencer screen (sorry)
	    InsP.settings.switchInfo[switchName].seqIdx = j
	    stateSw[j].switch = val
	 end
	 if wid then
	    --print("if wid", switchName)
	    wid.control = switchName
	 end
	 InsP.settings.switchInfo[switchName].name = swInfo.label
	 if swTyp == "L" or swTyp =="M" then
	    InsP.settings.switchInfo[switchName].activeOn = 0
	 else
	    local ao = system.getInputs(string.upper(swInfo.label))
	    InsP.settings.switchInfo[switchName].activeOn = ao
	    --if ao > -1.0 and ao < 1.0 and swInfo.mode == "S" then swInfo.mode = "P" end
	 end
	 InsP.settings.switchInfo[switchName].mode = swInfo.mode
      else
	 appMsg("hold switch on")
	 if switches[switchName] then
	    form.setValue(swtCI[switchName], switches[switchName])
	 else
	    form.setValue(swtCI[switchName],nil)
	 end
      end
   else
      if InsP.settings.switchInfo[switchName] then
	 switches[switchName] = nil
	 InsP.settings.switchInfo[switchName] = nil
      end
   end
end

local function changedMinMax(val, sel, ipig, dp)
   ipig[sel] = val / (10^dp)
end
--[[
local function changedLabel(val, ipig, f)
   val = string.gsub(val, "''", "'")
   val = string.gsub(val, "'d", "°")
   ipig.label = val
   form.reinit(f)
end
--]]
local function changedShowMM(val, ipig)
   ipig.showMM = tostring(not val)
   form.setValue(mmCI, not val)
end

local function changedDataSrc(val, wid)
   wid.dataSrc = dataSources[val]
   form.reinit(formN.editgauge)
end

local function changedMultiplier(val, wid)
   wid.multiplier = val
end

local function changedModule(val, wid, ttb)
   wid.modext = val - 1 -- {"..."} is index 1
   wid.modextName = ttb[val]
   form.reinit(formN.editgauge)   
end

local function initForm(sf)

   subForm = sf

   if sf == 1 then
      form.setButton(1, ":help", ENABLED)
      form.setButton(2, "Select", ENABLED)
      
      local sp = InsP.panelImages[InsP.settings.selectedPanel].instImage
      form.setTitle(string.format("Selected Panel: %s", sp))
      
      form.addRow(2)
      form.addLabel({label="Panels >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.reinit(formN.panels)
	       form.waitForRelease()
      end))      

      form.addRow(2)
      form.addLabel({label="Settings >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.reinit(formN.settings)
	       form.waitForRelease()
      end))      
      
      form.addRow(2)
      form.addLabel({label="Inputs >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.reinit(formN.inputs)
	       form.waitForRelease()
      end))      

      form.addRow(2)
      form.addLabel({label="Edit Panel >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.setTitle("")
	       edit.gauge = 1
	       edit.opsIdx = 1
	       edit.dirIdx = 2 -- default to "Y"
	       form.reinit(formN.editpanel)
	       form.waitForRelease()
      end))      

      form.addRow(2)
      form.addLabel({label="Edit Links >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.reinit(formN.editlinks)
	       form.waitForRelease()
      end))      

      form.addRow(2)
      form.addLabel({label="Lua variables >>", width=220})
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       savedRow2 = 1
	       form.reinit(formN.luavariables)
	       form.waitForRelease()
      end))


      form.setFocusedRow(savedRow)
   elseif sf == formN.inputs then

      local ip = InsP.panels[InsP.settings.selectedPanel]
      print("ip #ip InsP.settings.selectedPanel", ip, #ip, InsP.settings.selectedPanel)
      
      if not ip or #ip == 0 then
	 form.addRow(1)
	 form.addLabel({label="No panel defined or selected"})
	 form.addRow(1)
	 form.addLabel({label="Use F2 in main menu to select a panel"})
	 form.setFocusedRow(1)
	 return
      end

      form.setTitle("Data for panel " ..
		       InsP.panelImages[InsP.settings.selectedPanel].instImage)

      form.setButton(1, ":edit", ENABLED)
      
      
      for i, widget in ipairs(ip) do
	 form.addRow(3)
	 local str
	 if widget.label then
	    str = "  "..widget.label
	 else
	    str = "  Widget"..i
	 end
	 local typ = edit.gaugeName[widget.type].sn
	 if not typ then typ = "---" end
	 --print("widget.type", widget.type, typ)
	 form.addLabel({label = string.format("%d %s", i, typ), width=60})
	 form.addLabel({label = string.format("%s", str), width=160})
	 if not widget.dataSrc then widget.dataSrc = "Sensor" end
	 if widget.dataSrc == "Sensor" then
	    local id = widget.SeId
	    local pa = widget.SePa
	    local isel = 1
	    for k, _ in ipairs(InsP.sensorLalist) do
	       if id == InsP.sensorIdlist[k] and pa == InsP.sensorPalist[k] then
		  isel = k
		  break
	       end
	    end
	    if InsP.sensorLslist[isel] == "..." and typ == "StkT" then
	       form.addLabel({label="<Text>", width=100})
	    elseif InsP.sensorLslist[isel] == "..." and typ == "ArtH" then
	       form.addLabel({label="<AH>", width=100})
	    else
	       form.addLabel({label=InsP.sensorLslist[isel], width=100})
	    end
	 elseif widget.dataSrc == "Control" then
	    local info = system.getSwitchInfo(switches[widget.control])
	    if info then
	       --print("?? widget.control", widget.control)
	       form.addLabel({label="<C:"..info.label..">", width=100})
	    else
	       form.addLabel({label="<C:--->", width=100})	       
	    end
	 elseif widget.dataSrc == "Lua" then
	    form.addLabel({label="<Lua>"})
	 elseif widget.dataSrc == "Extension" then
	    form.addLabel({label="<Ext>"})
	 end
	 
      end
      form.setFocusedRow(savedRow2)
   elseif sf == formN.resetall then
      local ans
      ans = form.question("Are you sure?", "Reset all app settings?",
			  "",
			  0, false, 5)
      if ans == 1 then
	 io.remove(InsP.settings.fileBD)
	 InsP.settings.writeBD = false
	 appMsg("deleted, restart")
      end
      form.reinit(1)
   elseif sf == formN.settings then
      
      form.setTitle("DFM-InsP " .. InsPVersion)

      form.addRow(2)
      form.addLabel({label="Switch to reset min/max markers", width=240})
      swtCI.resetMinMax = form.addInputbox(switches.resetMinMax, false,
			      (function(x) return changedSwitch(x, "resetMinMax") end))

      form.addRow(2)
      form.addLabel({label="Switch to rotate panels", width=240})
      swtCI.rotatePanels = form.addInputbox(switches.rotatePanels, false,
					    (function(x) return changedSwitch(x, "rotatePanels") end))

      form.addRow(2)
      form.addLabel({label="Units >>", width=220})
      form.addLink((function()
	       form.reinit(formN.units)
	       form.waitForRelease()
      end))

      form.addRow(2)
      form.addLabel({label="Colors >>", width=220})
      form.addLink((function()
	       form.reinit(formN.colors)
	       form.waitForRelease()
      end))

      form.addRow(2)
      form.addLabel({label="Reset all app data >>", width=220})
      form.addLink((function()
	       form.reinit(formN.resetall)
	       form.waitForRelease()
      end))
      
      form.setFocusedRow(savedRow2)
   elseif sf == formN.editpanel then
      form.setTitle("")
      keyForm(KEY_RELEASED)
   elseif sf == formN.editgauge then -- edit item on sensor menu
      local ig = savedRow3
      local isp = InsP.settings.selectedPanel
      --print("isp, InsP.panels[isp]", isp, InsP.panels[isp])
      local ip = InsP.panels[isp]
      --print("ip, #ip, ig", ip,#ip, ig)

      if ig > #ip then -- this should not really be happening .. hack for now
	 form.reinit(1)
	 return
      end

      local lbl
      if #ip ~= 0 then
	 lbl = ip[ig].label or "Widget"..ig
      else
	 lbl = "Widget" .. ig
      end

      
      local pnl = InsP.panelImages[isp].instImage
      local widget = ip[ig]

      form.setTitle("Edit Widget "..ig.."  ("..lbl..")", savedRow3)

      if not widget.dataSrc then widget.dataSrc = "Sensor" end

      -- check for special case first: Artificial Horizon
      
      if widget.type == "artHorizon" then

	 local rollId = widget.rollSeId or 0
	 local rollPa = widget.rollSePa or 0
	 local pitchId = widget.pitchSeId or 0
	 local pitchPa = widget.pitchSePa or 0
	 
	 local rollSel = 1 -- index 1 is "..."
	 for k, _ in ipairs(InsP.sensorLalist) do
	    if rollId == InsP.sensorIdlist[k] and rollPa == InsP.sensorPalist[k] then
	       rollSel = k
	       break
	    end
	 end

	 local pitchSel = 1 -- index 1 is "..."
	 for k, _ in ipairs(InsP.sensorLalist) do
	    if pitchId == InsP.sensorIdlist[k] and pitchPa == InsP.sensorPalist[k] then
	       pitchSel = k
	       break
	    end
	 end

	 form.addRow(2)
	 form.addLabel({label="Roll Sensor", width=120})
	 form.addSelectbox(InsP.sensorLalist, rollSel, true,
			   (function(x) return changedAHSensor(x, ig, ip, "roll") end),
			   {width=240, alignRight=true})

	 form.addRow(2)
	 form.addLabel({label="Pitch Sensor", width=120})
	 form.addSelectbox(InsP.sensorLalist, pitchSel, true,
			   (function(x) return changedAHSensor(x, ig, ip, "pitch") end),
			   {width=240, alignRight=true})

	 form.setFocusedRow(1)
	 return
      end


      form.addRow(2)
      form.addLabel({label="Widget input source"})
      local isel = 0
      for k in ipairs(dataSources) do
	 if widget.dataSrc == dataSources[k] then
	    isel = k
	    break
	 end
      end

      form.addSelectbox(dataSources, isel, true,
			(function(x) return changedDataSrc(x, widget) end) )

      if widget.dataSrc == "Sensor" then
	 local id = widget.SeId
	 local pa = widget.SePa
	 local un = widget.SeUn or "---"
	 
	 --local isel = 1
	 isel = 1
	 for k, _ in ipairs(InsP.sensorLalist) do
	    if id == InsP.sensorIdlist[k] and pa == InsP.sensorPalist[k] then
	       isel = k
	       break
	    end
	 end
	 form.addRow(2)
	 form.addLabel({label="Sensor", width=80})
	 form.addSelectbox(InsP.sensorLalist, isel, true,
			   (function(x) return changedSensor(x, ig, ip) end),
			   {width=240, alignRight=true})
	 form.addRow(3)
	 local typ = units.type[un]
	 local utl
	 if typ then
	    utl = InsP.settings.units[typ] -- units.typeList[typ][1] 
	 else
	    utl = un
	 end
	 
	 form.addLabel({label="Sensor: " .. un .. "  Def: " .. utl, width=175})
	 form.addLabel({label="Display:", width=65})
	 --print("un, typ:", un, typ)
	 --if not widget.SeUnDisp and typ then
	    --print("setting widget.SeUnDisp to", units.typeList[typ][1])
	    --widget.SeUnDisp = units.typeList[typ][1]
	 --end
	 local SeUnDisp = widget.SeUnDisp
	 if not SeUnDisp then SeUnDisp = InsP.settings.units[typ] end
	 --local isel = 0
	 isel = 0
	 --print("before loop widget.SeUnDisp", widget.SeUnDisp)
	 if typ then
	    for i,v in ipairs(units.typeList[typ]) do
	       if v == SeUnDisp then
		  isel = i
		  break
	       end
	    end
	 end

	 if typ then
	    utl = units.typeList[typ]
	 else
	    utl = {un}
	    isel = 1
	 end
	 
	 if widget.modext and widget.modext ~= 0 then
	    utl = {"f(x)"}
	    isel = 1
	 end
	 
	 form.addSelectbox(utl, isel, true,
			   (function(val)
				 if typ then
				    widget.SeUnDisp = units.typeList[typ][val]
				 end
			   end),
			   {width=70})
	 
      elseif widget.dataSrc == "Control" then
	 widget.SeUn = ""
	 form.addRow(2)
	 form.addLabel({label="Control", width=80})

	 if not widget.control then
	    widget.control = pnl .. "-" .. string.gsub(lbl, "%W", "_") .."_"..system.getTime()
	    switches[widget.control] = nil
	 end

	 local ud = system.pLoad(widget.control)
	 swtCI[widget.control] = form.addInputbox(ud, true,
					    (function(x) return changedSwitch(x, widget.control,
									      nil, widget) end),
					    {width=240, alignRight=true})
	 form.addRow(2)
	 form.addLabel({label="Control multiplier", width=240})
	 if not widget.multiplier then widget.multiplier = 100.0 end
	 form.addIntbox(widget.multiplier, -10000, 10000, 100, 0, 1,
			(function(x) return changedMultiplier(x, widget) end) )
	 
      elseif widget.dataSrc == "Lua" then
	 widget.SeUn = ""
	 form.addRow(1)
	 --form.addLabel({label="Edit lua >>", width=220})
	 form.addLink((function()
		  form.reinit(formN.editlua)
		  form.waitForRelease()
		      end), {label="Edit Lua>>"})
      end

      --form.addRow(2)
      --form.addLabel({label="Sensor units " .. widget.SeUn .. " Widget units, width=140})
      --form.addSelectbox()
      
      form.addRow(2)
      form.addLabel({label="Lua f(x) extension", width=140})
	 
      local ttbi = 0
      local ttb = {"..."}
      for i,v in ipairs(lua.modext) do
	 if widget.modext == i then ttbi = i+1 end
	 table.insert(ttb, v.name)
      end
      if not widget.modext then widget.modext = 0 end
      form.addSelectbox(ttb, ttbi, true,
			(function(x) return changedModule(x, widget, ttb) end), {width=180})

      form.addRow(2)
      form.addLabel({label="Enable min/max value markers", width=270})
      isel = ip[ig].showMM == "true"
      mmCI = form.addCheckbox(isel, (function(x) return changedShowMM(x, ip[ig]) end), {width=60} ) 

      local function rndMM(val, dp)
	 local sign
	 local mag
	 --print("rndMM", val, dp)
	 if val >= 0 then sign = 1 else sign = -1 end
	 mag = math.abs(val)
	 return sign * math.floor(mag * (10^dp) + 0.5)
      end
      
      if ip[ig].max and ip[ig].min then
	 local decpl
	 local mmr
	 mmr = math.abs(math.max(ip[ig].min, ip[ig].max))
	 if mmr < 10 then
	    decpl = 2
	 elseif mmr < 100 then
	    decpl = 1
	 else
	    decpl = 0
	 end
	 
	 form.addRow(2)
	 form.addLabel({label="Max warning value"})
	 if not ip[ig].maxWarn then ip[ig].maxWarn = ip[ig].max end
	 form.addIntbox(rndMM(ip[ig].maxWarn, decpl), -32768, 32767, ip[ig].max, decpl, 1,
			(function(x) return changedMinMax(x, "maxWarn", ip[ig], decpl) end))
	 
	 form.addRow(2)
	 form.addLabel({label="Min warning value"})
	 if not ip[ig].minWarn then ip[ig].minWarn = ip[ig].min end
	 form.addIntbox(rndMM(ip[ig].minWarn, decpl), -32768, 32767, ip[ig].min, decpl, 1,
			(function(x) return changedMinMax(x, "minWarn", ip[ig], decpl) end))

	 local stickShake = {"...", "Left 1 Long", "Left 1 Short", "Left 2 Short", "Left 3 Short",
			     "Right 1 Long", "Right 1 Short", "Right 2 Short", "Right 3 Short"}
	 --[[
	 local stickCode = {
	    {lr = false, vib = 0},
	    {lr = false, vib = 1}, {lr = false, vib = 2},
	    {lr = false, vib = 3}, {lr = false, vib = 4},
	    {lr = true, vib = 0},
	    {lr = true, vib = 1}, {lr = true, vib = 2},
	    {lr = true, vib = 3}, {lr = true, vib = 4}
	 }
	 --]]
	 form.addRow(2)
	 form.addLabel({label="Min warning stick shake", width=200})
	 if not ip[ig].minShake then ip[ig].minShake = 0 end
	 form.addSelectbox(stickShake, ip[ig].minShake, true,
			   (function(val) ip[ig].minShake = val end), {width=110})
				 
	 form.addRow(2)
	 form.addLabel({label="Max warning stick shake", width=200})
	 if not ip[ig].maxShake then ip[ig].maxShake = 0 end
	 form.addSelectbox(stickShake, ip[ig].maxShake, true,
			   (function(val) ip[ig].maxShake = val end), {width=110})
	 
      end
      
      form.setFocusedRow(1)
   elseif sf == formN.editlinks then
      local function dirChanged(val, j)
	 stateSw[j].dir = val
	 form.reinit(formN.editlinks)
      end

      local function fromChanged(val, j)
	 if val == 1 then
	    stateSw[j].from = "*"
	 else
	    stateSw[j].from = InsP.panelImages[val-1].instImage
	 end
	 form.reinit(formN.editlinks)
      end
      
      local function toChanged(val, j)
	 if val == 1 then
	    stateSw[j].to = "+"
	 else
	    stateSw[j].to = InsP.panelImages[val-1].instImage
	 end
	 form.reinit(formN.editlinks)
      end

      form.setTitle("Sequence switch setup")
      
      form.setButton(1, ":add", 1)
      form.setButton(2, ":delete", 1)
      form.addRow(1)
      form.addLabel({label="  Sw         Trig           From               To"})
      local ipi = InsP.panelImages
      local teleLabel={}
      for i in ipairs(ipi) do
	 teleLabel[i+1] = ipi[i].instImage
      end
      for j in ipairs(stateSw) do
	 local to = 1
	 local from = 1
	 for i in ipairs(ipi) do
	    if ipi[i].instImage == stateSw[j].to then to = i+1 end
	    if ipi[i].instImage == stateSw[j].from then from = i+1 end
	 end
	 form.addRow(5)
	 local stateSwitchN = "stateSwitch"..j
	 swtCI[stateSwitchN] = form.addInputbox(switches[stateSwitchN], true,
					      (function(x)
						    return
						    changedSwitch(x, stateSwitchN, j)
					      end),
					      {width=50})
	 form.addSelectbox({"+", "-"}, stateSw[j].dir, false,
	    (function(x) return dirChanged(x,j)  end), {width=70})
	 teleLabel[1] = "*"
	 form.addSelectbox(teleLabel, from, true,
			   (function(x) return fromChanged(x,j) end), {width=100})
	 teleLabel[1] = "+"
	 form.addSelectbox(teleLabel, to  , true,
			   (function(x) return toChanged(x,j)   end), {width=100})
      end
   elseif sf == formN.panels then
      form.setTitle("Edit Panels")

      form.setButton(1, "Win 1", ENABLED)
      form.setButton(2, "Win 2", ENABLED)
      form.setButton(3, ":add", ENABLED)
      form.setButton(4, ":delete", ENABLED)

      form.addRow(3)

      form.addLabel({label="Window", width=65})
      form.addLabel({label="Panel     ", width=130, alignRight = true})
      form.addLabel({label="Background  ", width=115, alignRight = true})

      for i in ipairs(InsP.panelImages) do
	 form.addRow(3)

	 local lbl="     "
	 if i == InsP.settings.window1Panel then
	    lbl = lbl .. "1  "
	 end
	 if i == InsP.settings.window2Panel then
	    lbl = lbl .. "2 "
	 end
	 form.addLabel({label=lbl, width=65})
	 
	 local pnl = InsP.panelImages[i].instImage
	 local isel = 0
	 if InsP.settings.panels then
	    for ii, p in ipairs(InsP.settings.panels) do
	       if p == pnl then
		  isel = ii
		  break
	       end
	    end
	 end
	 form.addSelectbox(InsP.settings.panels, isel, true,
			   (function(x) return panelChanged(x, i) end),
			   {width=130, alignRight = true})

	 local bgt = {}
	 for _, p in ipairs(InsP.settings.backgrounds) do
	    table.insert(bgt, p)
	 end
	 for _, p in ipairs(InsP.colors) do
	    --print("makeRGB(p)", makeRGB(p))
	    table.insert(bgt, makeRGB(p))
	 end
	 
	 local bak = InsP.panelImages[i].backImage
	 
	 isel = 0
	 for ii, p in ipairs(bgt) do
	    if p == bak then
	       isel = ii
	       break
	    end
	 end
	 form.addSelectbox(bgt, isel, true,
			   (function(x) return backGndChanged(x, i, bgt) end),
			   {width=115, alignRight = true})
      end

      local isp = InsP.settings.selectedPanel
      if isp > 1 then
	 form.setFocusedRow(isp + 1)
      else
	 form.setFocusedRow(2)
      end
      
   elseif sf == formN.editlua then
      --print("about to luaEdit", subForm, savedRow, savedRow2)
      -- a variable's own name isn't offered in its expression
      LE.luaEdit(InsP.variables, lua.funcext, savedRow == 6 and savedRow2 or 0)

   elseif sf == formN.luavariables then

      local varopts = {"Sensor", "Control", "Lua"}

      form.setTitle("Lua Variables")

      local function changedVariableName(val, i)
	 local var = InsP.variables[i]
	 if val ~= var.name then
	    local bad = badVariableName(val, var)
	    if bad then
	       print("DFM-InsP: can't name a variable " .. val .. ": " .. bad)
	       appMsg(bad)
	    else
	       renameVariable(var, val)
	    end
	 end
	 form.reinit(formN.luavariables)
      end

      local function changedSensor2(val, i)
	 InsP.variables[i].sensor = val
	 InsP.variables[i].SeId = InsP.sensorIdlist[val]
	 InsP.variables[i].SePa = InsP.sensorPalist[val]
	 --print("Id, Pa", InsP.variables[i].SeId, InsP.variables[i].SePa)
	 form.reinit(formN.luavariables)
      end

      local function changedSource(val, i)
	 InsP.variables[i].source = varopts[val]
	 --print("set source to", varopts[val], val)
	 form.reinit(formN.luavariables)
      end
      
      form.setButton(3, ":add", ENABLED)
      form.setButton(2, ":delete", ENABLED)
      
      if #InsP.variables == 0 then
	 form.addRow(1)
	 form.addLabel({label="No lua variables defined"})
	 form.addRow(1)
	 form.addLabel({label="Press plus key to add new variables"})
	 form.setFocusedRow(1)
	 return
      end

      for i in ipairs(InsP.variables) do

	 -- the selectbox shows the list entry for the saved sensor id/param
	 local vr = InsP.variables[i]
	 if vr.SeId and vr.SeId ~= 0 then
	    for k = 1, #InsP.sensorIdlist do
	       if InsP.sensorIdlist[k] == vr.SeId and InsP.sensorPalist[k] == vr.SePa then
		  vr.sensor = k
		  break
	       end
	    end
	 end

	 form.addRow(4)
	 
	 form.addTextbox(InsP.variables[i].name, 63,
			 (function(x) return changedVariableName(x, i) end), {width=80})
	 if not InsP.variables[i].source then InsP.variables[i].source = "Sensor" end

	 local iv = 0
	 if InsP.variables and #InsP.variables  > 0 then
	    for k,v in ipairs(varopts) do
	       if InsP.variables[i].source == v then
		  iv = k
		  break
	       end
	    end
	    if iv == 0 then InsP.variables[i].source = "Sensor"; iv = 1 end
	 end
	    
	 form.addSelectbox(varopts, iv, true,
			   (function(x) return changedSource(x, i) end), {width=80})	    
	 if InsP.variables[i].source == "Sensor" then
	    form.addSelectbox(InsP.sensorLalist, InsP.variables[i].sensor, true,
			      (function(x) return changedSensor2(x, i) end), {width=85, alignRight=false})
	 elseif InsP.variables[i].source == "Lua" then 
	    --form.addIntbox(1, 1, 9999, 10, 0, 1, nil, {width=60})
	    form.addLink((function()
		     savedRow2 = form.getFocusedRow()
		     --print("lua edit var, savedRow2", savedRow2)
		     form.waitForRelease()
		     form.reinit(formN.editlua)
			 end), {label="Edit Lua >>", width=85})
	 elseif InsP.variables[i].source == "Control" then
	    local cvarName
	    --print("top", i, InsP.variables[i].control)
	    if not InsP.variables[i].control or InsP.variables[i].control == 0 then
	       --print("searching for cvarName")
	       for k=1,1000,1 do
		  if not InsP.settings.switchInfo["var"..k.."ctl"] then
		     cvarName = "var"..k.."ctl"
		     break
		  end
	       end
	    else
	       cvarName = InsP.variables[i].control
	    end
	    
	    --print("before inputbox", cvarName)
	    swtCI[cvarName] = form.addInputbox(switches[cvarName], true,
					       (function(x)
						     return
							changedSwitch(x, cvarName,
								      nil, InsP.variables[i])
					       end),
					       {width=85, alignRight=true})
	 end
	 form.addLink((function()
		  savedRow2 = form.getFocusedRow()
		  --print("lua edit var, savedRow2", savedRow2)
		  form.waitForRelease()
		  form.reinit(formN.more)
		      end), {label="More >>", width=65})
	 
	 form.setFocusedRow(savedRow2)
	 
      end
      
      
   elseif sf == formN.editpanelsub then
      --[[
      local colors = {"black", "silver", "gray",   "white", "maroon",
		      "red",   "purple", "fuscia", "green", "lime",
		      "olive", "yellow", "navy", "blue", "teal",
		      "aqua"}
      local rgbColors = {
	 {0,0,0},     {192,192,192}, {128,128,128}, {255,255,255}, {128,0,0},
	 {255,0,0},   {128,0,128},   {255,0,255},   {0,128,0},     {0,255,0},
	 {128,128,0}, {255,255,0},   {0,0,128},     {0,0,255},     {0,128,128},
	 {0,255,255}

      }
      --]]
      local function editTextCB(val, i)
	 editWidget.text[i] = val 
      end
      local function editMinMaxCB(val, mm, ii)
	 --print("val, mm, ii", val, mm, ii)
	 if mm == "min" then
	    editWidget.min = val / (10^ii)
	 else
	    editWidget.max = val / (10^ii)
	 end
      end
      local function editLabelCB(val)
	 editWidget.label = val
      end
      local function editTapeCB(val, ns)
	 if ns == "numbers" then
	    editWidget.numbers = val
	 else
	    editWidget.step = val
	 end
      end
      local function editTimeCB(val)
	 --print("editTimeCB - resetting")
	 editWidget.timeSpan = stampVals[val]
	 editWidget.chartInterval = tonumber(string.sub(editWidget.timeSpan,2)) * 1000 / MAXSAMPLE
	 editWidget.chartSample = {}
	 editWidget.chartSamples = 0
	 editWidget.chartSampleYP = {}
	 editWidget.chartSampleXP = {}
	 editWidget.chartStartTime = system.getTimeCounter()
      end
      
      local function editTraceColorCB(val)
	 editWidget.chartTraceColor = InsP.widgetColors[val].colorname
	 editWidget.rgbChartTraceColor.r = InsP.widgetColors[val].red
	 editWidget.rgbChartTraceColor.g = InsP.widgetColors[val].green
	 editWidget.rgbChartTraceColor.b = InsP.widgetColors[val].blue
      end
      
      form.setTitle("Widget Editor")

      if editWidgetType == "Text" then
	 if not editWidget.text then return end
	 --print("#text", #editWidget.text, "type", editWidget.type)
	 if editWidget.type == "sequencedTextBox" or editWidget.type == "rawText" then
	    form.setButton(3, ":add", ENABLED)
	    form.setButton(2, ":delete", ENABLED)
	 end
	 
	 for i, _ in ipairs(editWidget.text) do
	    --print(i, editWidget.text[i])
	    form.addRow(1)
	    if #editWidget.text[i] <= 63 then
	       form.addTextbox(editWidget.text[i], 63,
			       (function(v)
				     return editTextCB(v, i)
	       end))
	    else
		  form.addLabel({label="<Line too long to edit>", alignRight=true})
	    end
	    
	 end 
      elseif editWidgetType == "MinMx" then
	 form.addRow(2)
	 form.addLabel({label="Min"})
	 local ii
	 if math.abs(editWidget.min) < 1000 and math.abs(editWidget.max) < 1000 then
	    ii = 1
	 else
	    ii = 0
	 end
	 form.addIntbox((10^ii) * editWidget.min, -32768, 32767, 0, ii, 1,
			(function(v) return editMinMaxCB(v, "min", ii) end))
	 form.addRow(2)	 
	 form.addLabel({label="Max"})
	 form.addIntbox((10^ii) * editWidget.max, -32768, 32767, 100, ii, 1,
			(function(v) return editMinMaxCB(v, "max", ii) end))
      elseif editWidgetType == "Label" then
	 form.addRow(1)
	 if not editWidget.label then editWidget.label = '---' end
	 if #editWidget.label <= 63 then
	    form.addTextbox(editWidget.label, 63, editLabelCB)
	 else
	       form.addLabel({label="<Line too long to edit>", alignRight=true})
	 end
      elseif editWidgetType == "Tape" then
	 form.addRow(2)
	 form.addLabel({label="Numbers"})
	 form.addIntbox(editWidget.numbers, 1, 10, 6, 0, 1,
			(function(v) return editTapeCB(v, "numbers") end))
	 form.addRow(2)
	 form.addLabel({label="Step"})
	 form.addIntbox(editWidget.step, 1, 100, 10, 0, 1,
			(function(v) return editTapeCB(v, "step") end))
      elseif editWidgetType == "Chart" then
	 local tt = 0
	 for k,t in ipairs(stampVals) do
	    --print(t, editWidget.timeSpan)
	    if t == editWidget.timeSpan then
	       tt = k
	       break
	    end
	 end
	 form.addRow(1)
	 form.addLabel({label="NOTE: Ensure stacked chart time scales are the same", font=FONT_MINI})
	 form.addRow(2)
	 form.addLabel({label="Time scale"})
	 form.addSelectbox(stampTimes, tt, true, editTimeCB)
	 form.addRow(2)
	 form.addLabel({label="Trace Color"})
	 local cc = 0
	 --print("traceColor", editWidget.chartTraceColor)
	 for k,c in ipairs(InsP.widgetColors) do
	    if c.colorname == editWidget.chartTraceColor then
	       cc = k
	       break
	    end
	 end

	 local tmp = {}
	 if cc == 0 then
	    tmp[1] = string.format("rgb(%d,%d,%d)", editWidget.rgbChartTraceColor.r,
				   editWidget.rgbChartTraceColor.g, editWidget.rgbChartTraceColor.b)
	    cc = 1
	 end
	 
	 for _,c in ipairs(InsP.widgetColors) do
	    table.insert(tmp, c.colorname)
	 end
	 
	 form.addSelectbox(tmp, cc, true, editTraceColorCB)
      end

   elseif sf == formN.widgetcolors then
      form.setTitle("Define Widget Colors")
      
      form.setButton(3, ":add", ENABLED)
      form.setButton(2, ":delete", ENABLED)

      local function changedColorName(val, i)
	 InsP.widgetColors[i].colorname = val
      end

      local function changedColor(val, i, clr)
	 InsP.widgetColors[i][clr] = val
      end

      form.addRow(4)
      form.addLabel({label="Name    ", width=120, alignRight=true})
      form.addLabel({label="R", width=60})
      form.addLabel({label="G", width=60})
      form.addLabel({label="B", width=60})
	 
      for i,c in ipairs(InsP.widgetColors) do
	 form.addRow(4)
	 form.addTextbox(c.colorname, 16, (function(x) return changedColorName(x,i) end), {width=120})
	 form.addIntbox(c.red, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "red") end), {width=60})
	 form.addIntbox(c.green, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "green") end), {width=60})
	 form.addIntbox(c.blue, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "blue") end), {width=60})	 
      end
      form.setFocusedRow(savedRow2 + 1)
      
   elseif sf == formN.backcolors then

      form.setTitle("Define Background Colors")
      
      form.setButton(3, ":add", ENABLED)
      form.setButton(2, ":delete", ENABLED)

      local oldColor
      local newColor
      
      local function checkColorChange(_, i)
	 --print("checkColorChange", oldColor, newColor, InsP.panelImages[i].backColor)
	 if InsP.panelImages[i].backImage == oldColor or InsP.panelImages[i].newBackImage == oldColor then
	    --print("newbackColor", newColor)
	    InsP.panelImages[i].newBackImage = newColor
	 end
      end
      
      local function changedColorName(val, i)
	 oldColor = makeRGB(InsP.colors[i])
	 InsP.colors[i].colorname = val
	 newColor = makeRGB(InsP.colors[i])
	 checkColorChange(val, i)
      end
      
      local function changedColor(val, i, clr)
	 --print("changedColor", val, i, clr)
	 oldColor = makeRGB(InsP.colors[i])
	 InsP.colors[i][clr] = val
	 newColor = makeRGB(InsP.colors[i])
	 checkColorChange(val, i)
      end

      --InsP.colors[1] = {colorname="red", red=255, green=0, blue=0}
      
      form.addRow(4)
      form.addLabel({label="Name    ", width=120, alignRight=true})
      form.addLabel({label="R", width=60})
      form.addLabel({label="G", width=60})
      form.addLabel({label="B", width=60})
	 
      for i,c in ipairs(InsP.colors) do
	 form.addRow(4)
	 form.addTextbox(c.colorname, 16, (function(x) return changedColorName(x,i) end), {width=120})
	 form.addIntbox(c.red, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "red") end), {width=60})
	 form.addIntbox(c.green, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "green") end), {width=60})
	 form.addIntbox(c.blue, 0, 255, 0, 0, 1,
			(function(x) return changedColor(x, i, "blue") end), {width=60})	 
      end

   elseif sf == formN.units then

      form.setTitle("Set Default Units")

      for _,v in pairs(units.typeName) do
	 local kk,vv = next(v)
	 form.addRow(2)
	 form.addLabel({label=vv, width=220})
	 local isel = 0
	 for i,u in ipairs(units.typeList[kk]) do
	    if u == InsP.settings.units[kk] then
	       isel = i
	       break
	    end
	 end
	 form.addSelectbox(units.typeList[kk], isel, true,
			   (function(val)
				 --print("~", kk, val, units.typeList[kk][val])
				 InsP.settings.units[kk] = units.typeList[kk][val]
			   end),
			   {width=90})
      end
   elseif sf == formN.colors then
      form.setTitle("Set Colors")
      form.addRow(2)
      form.addLabel({label="Widget Colors >>", width=220})
      form.addLink((function()
	       form.reinit(formN.widgetcolors)
	       form.waitForRelease()
      end))

      form.addRow(2)
      form.addLabel({label="Background Colors >>", width=220})
      form.addLink((function()
	       form.reinit(formN.backcolors)
	       form.waitForRelease()
      end))
   elseif sf == formN.more then
      form.setTitle("Lua Variables - More")
      form.addRow(2)
      form.addLabel({label="avgV() func mode", width=170})
      form.addSelectbox({"Global Average", "Running Average"}, InsP.variables[savedRow2].avgtype, true,
	 (function(val)
	       InsP.variables[savedRow2].avgtype = val
	       --print("set", savedRow2, val)
	       form.reinit(formN.more)
	 end),
	 {width = 150})
      if InsP.variables[savedRow2].avgtype == 2 then
	 form.addRow(2)
	 form.addLabel({label="avgV() Running Average length", width=220})
	 form.addIntbox(InsP.variables[savedRow2].avgnumber, 1, 9999, 10, 0, 1,
			(function(val)
			      InsP.variables[savedRow2].avgnumber = val
			      --print("set", savedRow2, val)
			      --form.reinit(formN.more)
			end),
			{width=90})
      end
   end
end


local swrLast
local swpLast
--local lastindex = 0

local function loop()

   local sensor
   local swr, swp, swt

   setVariables()
   prof.mark("setVariables")
   
   -- see if sequencer has triggered a change

   local w1 = InsP.settings.window1Panel
   local w1img = InsP.panelImages[w1] and InsP.panelImages[w1].instImage
   for i in ipairs(stateSw) do
      swt = system.getInputsVal(stateSw[i].switch)
      if not stateSw[i].lastSw then stateSw[i].lastSw = swt end
      if swt and stateSw[i] and stateSw[i].lastSw ~= 0 and (swt ~= stateSw[i].lastSw) then
	 -- "pos" is index 1 and "neg" is index 2
	 if (swt == 1 and stateSw[i].dir == 1) or (swt == -1 and stateSw[i].dir == 2) then
	    if stateSw[i].from == "*" or stateSw[i].from == w1img then
	       local to = stateSw[i].to
	       local tp = to ~= "+" and getPanelNumber(to) or 0
	       if to ~= "+" and tp == 0 then
		  -- no panel has that image (any more): leave window 1 alone,
		  -- rather than set it to panel 0 and blank it
		  print("DFM-InsP: sequencer entry " .. i .. ": no panel " .. tostring(to))
	       elseif to ~= "+" then
		  system.messageBox("InsP W1: " .. to)
		  InsP.settings.window1Panel = tp
	       else
		  InsP.settings.window1Panel = nextPanel(InsP.settings.window1Panel)
		  system.messageBox("InsP W1: " ..
				       InsP.panelImages[InsP.settings.window1Panel].instImage)
	       end
	    end
	 end
      end
      stateSw[i].lastSw = swt
   end

   -- set displayed window to 0 if not shown for 200ms or more
   
   if system.getTimeCounter() > dispWindowLast + 200 then
      dispWindow = 0
   end
   
   -- see if we need to rotate panels from the manual switch
   -- rotate the panel being looked at ... dispWindow times out to 0
   -- after 200ms
   swp = system.getInputsVal(switches.rotatePanels)
   if not swpLast then swpLast = swp end
   if swp and swp == 1 and swpLast ~= 1 then
      local is = InsP.settings
      if dispWindow == 1 then
	 is.window1Panel = nextPanel(is.window1Panel)
      elseif dispWindow == 2 then
	 is.window2Panel = nextPanel(is.window2Panel)
      end
   end
   swpLast = swp

   -- see if the reset min/max switch has moved
   swr = system.getInputsVal(switches.resetMinMax)
   if not swrLast then swrLast = swr end
   if swr and swr == 1 and swrLast ~= 1 then
      --first reset the widget "bug" pointers
      for _, panel in pairs(InsP.panels) do
	 for _, gauge in pairs(panel) do
	    gauge.minval = nil
	    gauge.maxval = nil
	 end
      end
      --and then the accumulating lua variables
      for _,v in ipairs(InsP.variables) do
	 v.min, v.max, v.avg, v.sum, v.count = nil, nil, nil, nil, nil
      end
   end
   swrLast = swr

   -- now loop over all panels and all widgets in panels to update min,max and keep
   -- chart data up to date even if not on the screen
   
   local val
   for _, panel in ipairs(InsP.panels) do
      for _, widget in ipairs(panel) do
	 -- could special case for Art Horiz here .. but for now just ignore min and max for that
	 -- it has SeId and SePa set to 0,0
	 val = nil
	 if widget.dataSrc == "Sensor" then
	    sensor = getSensorByID(widget.SeId, widget.SePa)
	    if sensor and sensor.valid then
	       val = convertDispUnits(widget, sensor)
	    end
	 elseif widget.dataSrc == "Control" then
	    local info = system.getSwitchInfo(switches[widget.control])
	    if info then
	       val = (widget.multiplier or 100.0) * info.value
	    end
	 elseif widget.dataSrc == "Lua" and widget.luastring and widget.luastring[1] then
	    val = tonumber(evaluate("E", widget.luastring[1]))
	 end
	 
	 --[[
	 local stickShake = {"...", "Left 1 Long", "Left 1 Short", "Left 2 Short", "Left 3 Short",
			     "Right 1 Long", "Right 1 Short", "Right 2 Short", "Right 3 Short"}
	 --]]
	 local stickCode = {
	    {lr = false, vib = 0},
	    {lr = false, vib = 1}, {lr = false, vib = 2},
	    {lr = false, vib = 3}, {lr = false, vib = 4},
	    {lr = true,  vib = 1}, {lr = true,  vib = 2},
	    {lr = true,  vib = 3}, {lr = true,  vib = 4}
	 }

	 -- the warning limits are set by the gauge's edit form; a gauge given a
	 -- value without going through it has none, so use the form's defaults
	 if not widget.minWarn then widget.minWarn = widget.min end
	 if not widget.maxWarn then widget.maxWarn = widget.max end

	 if val and widget.min then
	    if not widget.minval then
	       widget.minval = val
	    end
	    if val >= widget.minWarn then
	       widget.minvalArmed = true
	       widget.minvalCount = 0
	    end
	    if (val < widget.minWarn) and widget.minvalArmed == true then
	       if not widget.minvalCount then widget.minvalCount = 0 end
	       widget.minvalCount = math.min(widget.minvalCount + 1, 100)

	       if widget.minvalCount == 1 then
		  if widget.minShake and widget.minShake > 1 then
		     system.vibration(stickCode[widget.minShake].lr, stickCode[widget.minShake].vib)
		  end
	       end
	    end
	    if val < widget.minval then
	       widget.minval = val
	    end
	 end
	 
	 if val and widget.max then
	    if not widget.maxval then
	       widget.maxval = val
	    end
	    if val <= widget.maxWarn then
	       widget.maxvalArmed = true
	       widget.maxvalCount = 0
	    end
	    if (val > widget.maxWarn) and widget.maxvalArmed == true then
	       if not widget.maxvalCount then widget.maxvalCount = 0 end
	       widget.maxvalCount = math.min(widget.maxvalCount + 1, 100)

	       if widget.maxvalCount == 1 then
		  if widget.maxShake and widget.maxShake > 1 then
		     system.vibration(stickCode[widget.maxShake].lr, stickCode[widget.maxShake].vib)
		  end
	       end
	    end
	    if val > widget.maxval then
	       widget.maxval = val
	    end
	 end
	 
	 local yc, fy, yp --, xp
	 local ymin, ymax = widget.min, widget.max
	 
	 if widget.type == "chartRecorder" then
	    local now = system.getTimeCounter()
	    if (not widget.chartInterval) or (#widget.chartSample < 1) then
	       widget.chartInterval = tonumber(string.sub(widget.timeSpan,2)) * 1000 / MAXSAMPLE
	       --print("chartSample init", widget.chartInterval, val)
	       widget.chartSample = {}
	       widget.chartSamples = 0
	       widget.chartSampleYP = {}
	       widget.chartSampleXP = {}
	       widget.chartStartTime = now
	    end
	    if (now >= (widget.chartStartTime + widget.chartInterval * widget.chartSamples)) and val then
	       --print("sample", widget.chartSamples)
	       widget.chartSamples = widget.chartSamples + 1
	       if #widget.chartSample + 1 > MAXSAMPLE then
		  table.remove(widget.chartSample, 1)
		  table.remove(widget.chartSampleYP, 1)
		  table.remove(widget.chartSampleXP, 1)
	       end
	       table.insert(widget.chartSample, val)
	       yc = math.max(ymin, math.min(val, ymax))
	       fy = (yc - ymin) / (ymax - ymin)	    
	       yp = widget.boxYL + (1 - fy) * widget.boxH
	       table.insert(widget.chartSampleYP, yp)
	       table.insert(widget.chartSampleXP, now)
	    end
	 end
      end
   end

   -- keep txTel values up to date every 200 ms
   
   if not lua.txTelLastUpdate or system.getTimeCounter() - lua.txTelLastUpdate > 200 then
      lua.txTel = system.getTxTelemetry()
      lua.txTelLastUpdate = system.getTimeCounter()
   end
   
   local v, SeId, SePa

   -- throttle the update rate of tele sensors by moving the upper loop index up and
   -- down to determine how many updates are done per Hollywood call

   -- leave this off for now .. until we decide to have variables for all tele sensors
   -- which was the intent when this was done
   
   local doPerLoop = 0
   for _ = 1, doPerLoop do -- 
      --if lua.index == 1 then
	 --print("#s. time (ms)",#InsP.sensorLalist,  system.getTimeCounter() - lastindex)
	 --lastindex = system.getTimeCounter()
      --end
      lua.index = lua.index + 1
      if lua.index <= #InsP.sensorLalist then
	 SeId = InsP.sensorIdlist[lua.index]
	 SePa = InsP.sensorPalist[lua.index]
	 v = getSensorValueConv(SeId, SePa)
	 if v then
	    lua.env[InsP.sensorLalist[lua.index]] = v
	 end
      else
	 lua.index = 1
	 lua.completePass = true
      end
   end

   if doPerLoop == 0 then lua.completePass = true end
   
   loopCPU = loopCPU + (system.getCPU() - loopCPU) / 10
end

local foo

-- A panel or background image can come in four quarters, kept in a folder
-- named after it: Panels/TurbineL/UL.png, UR.png, LL.png, LR.png next to
-- Panels/TurbineL.png (a folder, so the Panels and Backgrounds scans skip
-- them). Each quarter is decoded in a frame of its own, so no frame decodes
-- more than a quarter of an image, and drawQuads draws them at their
-- offsets. Without the folder, the whole <name>.png is decoded in one frame.
-- An experiment (2026-11-20): on the emulator a 456x342 panel decodes in
-- ~11 ms whole and ~4 ms a quarter, against the TX's 10 ms budget at 100%
local quadLoad = {QUADS = {"UL", "UR", "LL", "LR"}}

-- one frame's loading of image <dir>/<name> for slot key (e.g. "panel1"):
-- returns the image (nil if it can't be loaded) and true when done, or
-- nil, false while quarters remain; the third value names it for the profile
function quadLoad.step(key, dir, name, what)
   local ql = quadLoad[key]
   local whole = dir .. "/" .. name .. ".png"
   if ql and ql.name == name and ql.whole then -- a quarter was missing
      quadLoad[key] = nil
      return lcd.loadImage(whole), true, "load " .. what .. " png"
   end
   if not ql or ql.name ~= name then
      local fp = io.open(dir .. "/" .. name .. "/UL.png", "r")
      if not fp then
	 quadLoad[key] = nil
	 return lcd.loadImage(whole), true, "load " .. what .. " png"
      end
      io.close(fp)
      ql = {name = name, q = {}}
      quadLoad[key] = ql
   end
   local k = #ql.q + 1
   local qf = dir .. "/" .. name .. "/" .. quadLoad.QUADS[k] .. ".png"
   local img = lcd.loadImage(qf)
   if not img then
      print(appName .. ": can't load " .. qf .. ", loading " .. whole)
      quadLoad[key] = {name = name, whole = true} -- next frame
      return nil, false, "load " .. what .. " quarter"
   end
   ql.q[k] = img
   if k < 4 then return nil, false, "load " .. what .. " quarter" end
   quadLoad[key] = nil
   local q = ql.q
   return {quads = q, width = q[1].width + q[2].width, height = q[1].height + q[3].height},
      true, "load " .. what .. " quarter"
end

local function drawQuads(img)
   local q = img.quads
   if not q then return lcd.drawImage(0, 0, img) end
   local w, h = q[1].width, q[1].height
   lcd.drawImage(0, 0, q[1])
   lcd.drawImage(w, 0, q[2])
   lcd.drawImage(0, h, q[3])
   lcd.drawImage(w, h, q[4])
end

local function blankLoading()
   -- while a window changes panel, its panel PNG is decoded in one frame and
   -- its background PNG in the next, and nothing else is drawn in those two
   -- frames. Both decodes plus the full panel draw in one callback went over
   -- the TX's CPU limit (opening the panel editor, a 458x343 24-II image)
   lcd.setColor(0,0,0)
   lcd.drawFilledRectangle(0, 0, Screen.image_width_px - 1, Screen.image_height_px - 2)
end

local function printForm(_,_,tWin) --ww0,hh0,tWin)

   local backLoaded -- what the background frame decoded, for the profile

   local ctl
   local rot, rotmin, rotmax
   local sensor

   local ip, pv, bv
   local isp1 = InsP.settings.window1Panel
   local isp2 = InsP.settings.window2Panel

   local backI, instI

   --[[
   local rgbt, bv
   local vs = string.match(val, "rgb%(")
   if vs then
      rgbt = {}
      rgbt.r,rgbt.g,rgbt.b = string.match(val, "(%d+),(%d+),(%d+)")
   end
   --]]
   
   dispWindow = tWin
   dispWindowLast = system.getTimeCounter()
   
   if tWin == 1 and isp1 and isp1 ~= 0 then
      if isp1 < 1 or isp1 > #InsP.panels then
	 --print("bad isp1", isp1)
	 InsP.settings.window1Panel = 1
	 isp1 = 1
      end
      if lastPanel1 ~= isp1 and lastPanel1 ~= -isp1 then
	 -- frame 1 of 2 (1-4 for a panel in quarters): the panel image
	 -- (-isp1 = background still to load)
	 pv = InsP.panelImages[isp1].instImage
	 --print("win 1 loading panel " .. isp1 .. " " .. pv)
	 if pv then
	    local img, done, what = quadLoad.step("panel1", pDir, pv, "panel")
	    prof.mark(what)
	    if not done then return blankLoading() end -- more quarters to load
	    instImg1 = img
	    if instImg1 then
	       --print("instImg1 w,h", instImg1.width, instImg1.height)
	       InsP.panelImages[isp1].width = instImg1.width
	       InsP.panelImages[isp1].height = instImg1.height
	       if math.abs(instImg1.width - Screen.dcds24ii_width_px) < 10 and
		  (not Screen.dcds24ii) then
		  print("DFM-InsP: window " .. tWin .. " panel image is for a DS-24 II")
		  appMsg("W" .. tWin .. " panel is 24-II")
	       end
	    end
	 else
	    --print("pv was nil")
	    instImg1 = nil
	 end
	 --print("instImg1, pv, lastPanel1", instImg1, pv, lastPanel1)
	 
	 lastPanel1 = -isp1
	 return blankLoading()
      end
      if lastPanel1 == -isp1 then
	 -- frame 2 of 2 (5-8 for a background in quarters): the background
	 -- image; the panel is drawn from the frame after
	 bv = InsP.panelImages[isp1].backImage
	 if bv and bv ~= "..." then
	    --print("bv", bv, string.match(bv, "rgb%("))
	    if string.match(bv, "rgb%(") then
	       backImg1 = {}
	       backImg1.r, backImg1.g, backImg1.b = string.match(bv, "(%d+),(%d+),(%d+)")
	       --print("backImg1 to {}", backImg1.r, backImg1.g, backImg1.b)
	    else
	       local img, done, what = quadLoad.step("back1", bDir, bv, "backgnd")
	       if not done then -- more quarters to load
		  prof.mark(what)
		  return blankLoading()
	       end
	       backLoaded = what
	       backImg1 = img
	       if backImg1 then
		  if math.abs(backImg1.width - InsP.panelImages[isp1].width) > 10 then
		     print("DFM-InsP: window 1 background width " .. backImg1.width ..
			   ", panel " .. InsP.panelImages[isp1].width)
		     appMsg("W1 backgnd size?")
		  end
		  --print("backImg1 w,h", backImg1.width, instImg1.height)
	       end
	    end
	 else
	    backImg1 = nil
	 end
	 lastPanel1 = isp1
	 prof.mark(backLoaded or "load backgnd png")
	 return blankLoading()
      end
      ip = InsP.panels[isp1]
      instI = instImg1
      backI = backImg1
   end
   
   if tWin == 2 and isp2 and isp2 ~= 0 then
      if isp2< 1 or isp2 > #InsP.panels then
	 --print("bad isp2", isp2)
	 InsP.settings.window2Panel = 1
	 isp2 = 1
      end
      if lastPanel2 ~= isp2 and lastPanel2 ~= -isp2 then
	 -- frame 1 of 2 (1-4 for a panel in quarters): the panel image
	 -- (-isp2 = background still to load)
	 pv = InsP.panelImages[isp2].instImage
	 --print("win 2 loading panel " .. isp2 .. " " ..pv)
	 if pv then
	    local img, done, what = quadLoad.step("panel2", pDir, pv, "panel")
	    prof.mark(what)
	    if not done then return blankLoading() end -- more quarters to load
	    instImg2 = img
	    if instImg2 then
	       --print("instImg2 w,h", instImg2.width, instImg2.height)
	       InsP.panelImages[isp2].width = instImg2.width
	       InsP.panelImages[isp2].height = instImg2.height
	       if math.abs(instImg2.width - Screen.dcds24ii_width_px) < 10 and (not Screen.dcds24ii) then
		  print("DFM-InsP: window " .. tWin .. " panel image is for a DS-24 II")
		  appMsg("W" .. tWin .. " panel is 24-II")
	       end
	    end
	 else
	    instImg2 = nil
	 end
	 lastPanel2 = -isp2
	 return blankLoading()
      end
      if lastPanel2 == -isp2 then
	 -- frame 2 of 2 (5-8 for a background in quarters): the background
	 -- image; the panel is drawn from the frame after
	 bv = InsP.panelImages[isp2].backImage
	 if bv and bv ~= "..." then
	    if string.match(bv, "rgb%(") then
	       backImg2 = {}
	       backImg2.r, backImg2.g, backImg2.b = string.match(bv, "(%d+),(%d+),(%d+)")
	    else
	       --print("bv2", bv)
	       local img, done, what = quadLoad.step("back2", bDir, bv, "backgnd")
	       if not done then -- more quarters to load
		  prof.mark(what)
		  return blankLoading()
	       end
	       backLoaded = what
	       backImg2 = img
	       if backImg2 and math.abs(backImg2.width - InsP.panelImages[isp2].width) > 10 then
		  appMsg("W2 backgnd size?")
		  print("DFM-InsP: window 2 background width " .. backImg2.width ..
			", panel " .. InsP.panelImages[isp2].width)
	       end
	       --if backImg2 then print("backImg2 w,h", backImg2.width, instImg2.height) end
	    end
	 else
	    backImg2 = nil
	 end
	 lastPanel2 = isp2
	 prof.mark(backLoaded or "load backgnd png")
	 return blankLoading()
      end
      ip = InsP.panels[isp2]
      instI = instImg2
      backI = backImg2
   end
   
   prof.mark("setup")
   if backI  then
      if backI.width then
	 drawQuads(backI)
      else
	 lcd.setColor(backI.r, backI.g, backI.b)
	 lcd.drawFilledRectangle(0,0, Screen.image_width_px - 1, Screen.image_height_px - 2) --319,158)
      end
   else
      lcd.setColor(0,0,0)
      lcd.drawFilledRectangle(0, 0, Screen.image_width_px - 1, Screen.image_height_px - 2) --319,158)
   end
   prof.mark("background")

   local nd = system.getProperty("NativeDraw") -- returns 0 for Compat, 1 for NativeDraw
   prof.mark("getProperty")

   --[[
   Screen.legacy_width_px = 320
   Screen.legacy_height_px = 160
   Screen.dcds24ii_width_px = 458
   Screen.dcds24ii_height_px = 343
   --]]
   
   if instI then
      -- use the math.abs approach in case image sizes are a few pixels off
      -- only change drawing mode if we need to
      if math.abs(instI.width - Screen.dcds24ii_width_px) < 10 and Screen.dcds24ii and nd == 0 then
	 --print("DFM-InsP: Set NativeDraw")
	 system.setProperty("NativeDraw", 1)
	 Screen.image_width_px = Screen.dcds24ii_width_px
	 Screen.image_height_px = Screen.dcds24ii_height_px
      end

      if math.abs(instI.width - Screen.legacy_width_px) < 10 and nd == 1 then
	 --print("DFM-InsP: Set Compatibility Draw")
	 system.setProperty("NativeDraw", 0)
	 Screen.image_width_px = Screen.legacy_width_px
	 Screen.image_height_px = Screen.legacy_height_px
      end

      drawQuads(instI)
   else
      lcd.setColor(255,255,255)
      drawTextCenter(Screen.image_width_px / 2, Screen.image_height_px * 0.4 - 40,
		     "No Panel Image", FONT_BOLD)
   end
   prof.mark("panel image")

   lcd.setColor(255,255,255)
   if not ip or #ip == 0 then
      drawTextCenter(Screen.image_width_px / 2, Screen.image_height_px * 0.4,
		     "Window " .. (tWin or 0) .. ": No inst panel selected", FONT_BOLD)
      drawTextCenter(Screen.image_width_px / 2, Screen.image_height_px * 0.4 + 20,
		     "Use F2 on Main Menu to Select", FONT_BOLD)
      --print("tWin, isp1, isp2", tWin, isp1, isp2)
      return
   end
   
   local sensorVal
   --local sensorValNative
   local rollVal
   local pitchVal
   local textVal
   --local modret

   local tC = 255
   
   for idxW, widget in ipairs(ip) do

      sensorVal = nil
      --sensorValNative = nil
      
      if widget.dataSrc == "Sensor" then
	 if widget.type ~= "artHorizon" then
	    sensor = getSensorByID(widget.SeId, widget.SePa)

	    --if sensor then print("$", sensor.label, sensor.valid, sensor.value)
	    --else print("sensor nil") end
	    
	    -- remember native value returned by getSensorByID before changing
	    -- to display units
	    
	    if sensor and sensor.value then
	       --sensorValNative = sensor.value
	       sensorVal = convertDispUnits(widget, sensor)
	    end

	 else
	    rollVal = 0
	    pitchVal = 0
	    if widget.rollSeId and widget.rollSePa then
	       sensor = getSensorByID(widget.rollSeId, widget.rollSePa)
	       if sensor and sensor.value then rollVal = sensor.value end
	    end
	    if widget.pitchSeId and widget.pitchSePa then
	       sensor = getSensorByID(widget.pitchSeId, widget.pitchSePa)
	       if sensor and sensor.value then pitchVal = sensor.value end	       
	    end
	 end
      elseif widget.dataSrc == "Control" then
	 local info = system.getSwitchInfo(switches[widget.control])
	 --if idxW == 1 then print("widget.control", widget.control) end
	 if info then
	    sensorVal = (widget.multiplier or 100.0) * info.value
	 end
      elseif widget.dataSrc == "Lua" and widget.luastring and  widget.luastring[1] then
	 sensorVal = tonumber(evaluate("E", widget.luastring[1]))
      end

      textVal = nil
      if widget.modext and widget.modext > 0 then
	 --print("calling", idxW, widget.modext, lua.modext[widget.modext].name,
	 --lua.modext[widget.modext].func)
	 --print("sensorValNative", sensorValNative)
	 --setVariables() -- now called from loop()
	 local modret = lua.modext[widget.modext].func(InsP, sensorVal)
	 
	 --print("modret, type", modret, type(modret))
	       
	 if type(modret) == "number" then
	    sensorVal = modret
	 elseif type(modret) == "table" and type(modret[1]) == "string" then
	    textVal = modret
	 end
      end
      
      ctl = nil
      rot = nil
      rotmin, rotmax = nil, nil
      local minarc = -0.75 * math.pi
      local maxarc =  0.75 * math.pi

      --print("b",math.deg(minarc), math.deg(maxarc))

      --if widget.start then minarc = math.pi/2 + math.rad(widget.start) end
      if widget.start then minarc = math.rad(widget.start) end
      --if widget["end"] then maxarc = math.pi/2 + math.rad(widget["end"]) end
      if widget["end"] then maxarc = math.rad(widget["end"]) end      

      --print("a",math.deg(minarc), math.deg(maxarc), widget.start, widget["end"])

      if sensorVal then
	 if widget.min and widget.max then
	    if widget.min == widget.max then widget.max = widget.min + 1 end -- should not happen!
	    ctl = math.min(math.max((sensorVal - widget.min) / (widget.max - widget.min), 0), 1)
	    rot = minarc * (1-ctl) + maxarc * (ctl)
	    --print(ctl, math.deg(rot))
	 end
	 if widget.min and widget.max and widget.minval then
	    local ctlmin = math.min(math.max((widget.minval - widget.min) /
				       (widget.max - widget.min), 0), 1)
	    rotmin = minarc * (1-ctlmin) + maxarc * (ctlmin) end
	 if widget.min and widget.max and widget.maxval then
	    local ctlmax = math.min(math.max((widget.maxval - widget.min) /
				       (widget.max - widget.min), 0), 1)
	    rotmax = minarc * (1-ctlmax) + maxarc * (ctlmax)
	 end
      end


      if widget.type == "roundNeedleGauge" or widget.type == "roundArcGauge" or
	 widget.type == "virtualGauge" then

	 local gro = widget.ro or 0.87 * (widget.radius or 58)
	 local gf  = 0.90 * gro / 58
	 local gx, gy = widget.xPL or widget.x0, widget.yPL or widget.y0

	 if sensorVal and widget.maxWarn and widget.minWarn then
	    local hiwarn = false
	    local lowarn = false
	    if widget.maxWarn >= widget.minWarn then
	       if sensorVal > widget.maxWarn then hiwarn = true
	       elseif sensorVal < widget.minWarn then lowarn = true end
	    else
	       if sensorVal > widget.minWarn then hiwarn = true
	       elseif sensorVal < widget.maxWarn then lowarn = true end
	    end
	    --print("@", sensorVal, hiwarn, lowarn)
	    if (hiwarn or lowarn) and (system.getTimeCounter() // 500) % 2 == 0 then
	       local ren = lcd.renderer()
	       ren:reset()
	       for th = 0, 2 * math.pi, 2 * math.pi / 20 do
		  ren:addPoint(
		     gx + 0.85 * (widget.gaugeRadius or widget.radius) * math.sin(th),
		     gy + 0.85 * (widget.gaugeRadius or widget.radius) * math.cos(th)
		  ) 
	       end
	       if hiwarn then
		  lcd.setColor(255,0,0)
	       else
		  lcd.setColor(0,0,255)
	       end
	       ren:renderPolygon(0.6)
	    end
	 end
	 
	 lcd.setColor(255,255,255)

	 local val

	 if widget.type == "roundNeedleGauge" or widget.type == "roundArcGauge" then
	    local ro = widget.ro or 0.87 * widget.radius
	    local ri = widget.ri or 0.85 * widget.radius
	    local factor = 0.90 * ro / 58
	    if widget.type ~= "roundArcGauge" then
	       if not widget.TS then widget.TS = ri - 1.8 * (ro - ri) end
	       --local rt = widget.TS
	       if widget.tickDigits and widget.tickDigits ~= "Auto" and not widget.dp then
		  widget.dp = widget.tickDigits
	       end
	       if not widget.dp then
		  local max = widget.max
		  local min = widget.min
		  if max and min and (max ~= min) then
		     widget.dp = math.max(1-math.floor(math.log(math.abs((max - min)))/math.log(10)), 0)
		  else
		     widget.dp = 0
		  end
	       end
	       
	       local dp = math.floor(widget.dp)
	       local fstr = "%."..dp.."f"
	       
	       if not widget.fTL then
		  --print("widget.fTL <"..tostring(widget.fTL)..">")
		  --print("widget.tickFont", widget.tickFont)
		  widget.fTL = widget.tickFont or "Mini"
	       end
	       local vv, vt
	       --print(widget.tickLabels, widget.subdivs, widget.majdivs, widget.fTL)
	       if widget.tickLabels and widget.subdivs > 0 and widget.majdivs > 0 and
		  widget.fTL ~= "None" then
		  --print(#widget.tickLabels)
		  --print("widget.tickDigits", widget.tickDigits)
		  for i,v in ipairs(widget.tickLabels) do
		     vv = widget.min + (i - 1) * (widget.max - widget.min) / (widget.majdivs)
		     if (not widget.tickDigits) or widget.tickDigits == "Auto" then
			fstr = "%."..math.floor(v.dp).."f"
		     end
		     --print("fstr", fstr, math.floor(v.dp))
		     vt = string.format(fstr, vv)
		     --vt = tostring(vv)
		     --print("widget.fTL, edit.fcode[widget.fTL]", widget.fTL, edit.fcode[widget.fTL])
		     local vrt = widget.TS
		     --print(vrt)
		     drawTextCenter(widget.x0 + vrt * v.ca, widget.y0 + vrt * v.sa,
				    vt, edit.fcode[widget.fTL])
		  end
	       end
	       if widget.needleType ~= "None" and ctl then
		  lcd.setColor(255,255,255)
		  if widget.needle then
		     drawShapeXY(widget.x0, widget.y0, widget.needle, factor, rot + math.pi)
		  end
		  if widget.inner then
		     lcd.setColor(widget.rgbInnerFillColor.r,
				  widget.rgbInnerFillColor.g, widget.rgbInnerFillColor.b)
		     drawShapeXY(widget.x0, widget.y0, widget.inner, factor, rot + math.pi)
		  end
	       end
	    else
	       --print(widget.type, widget.tickDigits, widget.dp)
	       if widget.tickDigits and widget.tickDigits ~= "Auto" and not widget.dp then
		  widget.dp = widget.tickDigits
	       end
	       local r,g,b = 255,255,255
	       if widget.TXspectrum then
		  local wmax = widget.TXspectrum[#widget.TXspectrum]
		  r,g,b = wmax.r, wmax.g, wmax.b		     
		  for _, tt in ipairs(widget.TXspectrum) do
		     --print(tt.v, widget.min,sensorVal)
		     if tt.v >= (sensorVal or math.min(widget.min, widget.max)) then
			r,g,b = tt.r, tt.g, tt.b
			break
		     end
		  end
	       end
	       if widget.TXcolorvals then
		  local wmax = widget.TXcolorvals[#widget.TXcolorvals]
		  r,g,b = wmax.r, wmax.g, wmax.b
		  for _, tt in pairs(widget.TXcolorvals) do
		     if tt.v >= (sensorVal or math.min(widget.min, widget.max)) then
			r,g,b = tt.r, tt.g, tt.b
			break
		     end
		  end
	       end
	       --print(sensorVal, math.deg(rot), r, g, b)
	       lcd.setColor(r, g, b)
	       if rot then
		  local ratio = (rot - minarc) / math.abs(maxarc - minarc)		  
		  local arcNP
		  if widget.radius > 40 then
		     arcNP = 2 + ratio * 22
		  else
		     arcNP = 2 + ratio * 14
		  end
		  drawArc(rot - minarc, widget.x0, widget.y0, minarc + math.pi/2, ri, ro+1, arcNP, 1)
	       end
	    end
	 elseif widget.type == "virtualGauge" then
	    ---- Claude wrote this to cache needle shape-----------------
	    ---- and guard against rot and factor being un-initialized
	    if not widget.xPL then
	       widget.xPL, widget.yPL = widget.x0, widget.y0
	    end
	    local vro = widget.ro or 0.87 * (widget.radius or 58)
	    local vf = 0.90 * vro / 58                   -- its own scale, not the last gauge's
	    if widget.needle and rot then
	       drawShapeXY(widget.xPL, widget.yPL, widget.needle, vf, rot + math.pi)
	    end
	    ------------------------------------------------------------
	 end

	 --[[
	 if not widget.xPL then
	    widget.xPL = widget.x0
	    widget.yPL = widget.y0
	 end
	 
	 if widget.needle then
	    local shp = {}
	    for ii,v in ipairs(widget.needle) do
	       shp[ii] = {v.x, v.y}
	    end
	    drawShape(widget.xPL, widget.yPL, shp, factor, rot + math.pi)
	 end
	 --]]

	 lcd.setColor(255,255,255)


	 if rotmin and widget.showMM == "true" then
	    --print("rotmin")
	    --defend against widget.ro being nil
	    drawShape(gx, gy, rectangle, gf, rotmin + math.pi, 0,
		      gro+10, 255,255,255)
	 end
	 
	 if rotmax and widget.showMM == "true" then
	    --print("rotmax")
	    drawShape(gx, gy, rectangle, gf, rotmax + math.pi, 0,
		      gro+10, 255,255,255)
	 end
	 lcd.setColor(255,255,255)

	 local fmt
	 --print(widget.type, widget.valDigits, widget.tickDigits)
	 if widget.valDigits and widget.valDigits ~= "Auto" and not widget.decPt then
	    widget.decPt = widget.valDigits
	    fmt = string.format("%%.%df", widget.decPt)
	 else
	    if widget.dataSrc == "Sensor" and sensor and sensor.decimals == 0 then
	       if not widget.decPt then
		  fmt = "%.0f"
		  widget.decPt = 0
	       else
		  fmt = string.format("%%.%df", widget.decPt)	       		  
	       end
	    elseif widget.dataSrc == "Sensor" and sensor and sensor.decimals == 1 then
	       if not widget.decPt then
		  fmt = "%.1f"
		  widget.decPt = 1
	       else
		  fmt = string.format("%%.%df", widget.decPt)	       		  
	       end
	    else
	       local decims
	       if not widget.decPt then
		  local max = widget.max
		  local min = widget.min
		  if max and min and (max ~= min) then
		     decims = math.max(2 - math.floor(math.log(math.abs(max - min)) / math.log(10)), 0)
		  else
		     decims = 1
		  end
		  widget.decPt = decims
	       else
		  decims = widget.decPt
	       end
	       fmt = string.format("%%.%df", decims)	       
	    end
	 end
	 
	 if sensorVal then
	    --print("fmt", fmt, sensorVal, decims, widget.decPt)
	    val = string.format(fmt, sensorVal)
	 else
	    val = "---"
	 end
	 --val = string.format(fmt, sensorVal or math.min(widget.min, widget.max))
	 --else
	 --    val = "---"
	 --end

	 local str
	 if widget.label then str = widget.label else str = "Widget"..idxW end

	 if not widget.fL then
	    widget.fL = widget.labelFont or "Mini"
	 end

	 if not widget.fV then
	    widget.fV = widget.valueFont or "Mini"
	 end
	 
	 if not widget.fLRV then
	    if widget.type ~= "roundNeedleGauge" then
	       widget.fLRV = widget.tickFont or "Mini"
	    else
	       widget.fLRV = "None"
	    end
	 end

	 local valmin, valmax
	 --if widget.tickDigits and widget.tickDigits ~= "Auto" then
	 if widget.dp then
	    --local fmt
	    fmt = string.format("%%.%df", widget.dp)
	    valmax = string.format(fmt, widget.max)
	    valmin = string.format(fmt, widget.min)
	 else
	    valmax = string.format("%d", widget.max)
	    valmin = string.format("%d", widget.min)	    
	 end
	 
	 -- a virtualGauge from the panel creator has no gaugeRadius: needle only
	 local gaugeRadius = widget.gaugeRadius or 0
	 if gaugeRadius > 30 then -- really ought to consolidate with >= 20 code below

	    if not widget.xL then
	       widget.xL = widget.x0
	       widget.yL = widget.y0 + 1.0 * widget.radius - 15
	    end

	    if widget.labelBoxColor and widget.labelBoxColor ~= "transparent" then
	       lcd.setColor(widget.rgbLabelBoxColor.r, widget.rgbLabelBoxColor.g, widget.rgbLabelBoxColor.b)
	       --drawFilledBezel(widget.xLB+14, widget.yLB+1, widget.wLB-28, widget.hLB, 2)
	       local lH = lcd.getTextHeight(edit.fcode[widget.fL]) - 2 -- 2 is a fudge
	       local lW = lcd.getTextWidth(edit.fcode[widget.fL], str)
	       drawFilledBezel(widget.xL, widget.yL, lW, lH, 2)	       
	    end

	    
	    if widget.rgbLabelColor then
	       lcd.setColor(widget.rgbLabelColor.r, widget.rgbLabelColor.g, widget.rgbLabelColor.b)
	       drawTextCenter(widget.xL, widget.yL, str, edit.fcode[widget.fL])
	    end

	    if not widget.xV then
	       widget.xV = widget.x0
	       widget.yV = widget.y0-- + 0.17 * widget.radius
	    end

	    lcd.setColor(255,255,255)
	    --lcd.setColor(255,255,0)
	    if widget.fV ~= "None" then
	       drawTextCenter(widget.xV, widget.yV, string.format("%s", val), edit.fcode[widget.fV])
	    end
	    
	    if widget.subdivs == 0 and widget.fLRV ~= "None" then
	       if not widget.xLV then
		  widget.xLV = widget.x0 - 0.55 * widget.radius
		  widget.xRV = widget.x0 + 0.55 * widget.radius
		  widget.yLV = widget.y0 + 0.9 * widget.radius
		  widget.yRV = widget.y0 + 0.9 * widget.radius
	       end
	       drawTextCenter(widget.xLV, widget.yRV, string.format("%s", valmin), edit.fcode[widget.fLRV])
	       drawTextCenter(widget.xRV, widget.yRV, string.format("%s", valmax), edit.fcode[widget.fLRV])
	    end
	 elseif gaugeRadius >= 15 then

	    if not widget.xV then
	       widget.xV = widget.x0
	       widget.yV = widget.y0 --+ 0.25 * widget.radius
	    end

	    lcd.setColor(255,255,255)
	    drawTextCenter(widget.xV, widget.yV,
			   string.format("%s", val), edit.fcode[widget.fV])	    

	    if not widget.xL then
	       widget.xL = widget.x0
	       widget.yL = widget.y0 + 1.0 * widget.radius - 9
	    end

	    if widget.labelBoxColor ~= "transparent" and widget.rgbLabelBoxColor then
	       lcd.setColor(widget.rgbLabelBoxColor.r, widget.rgbLabelBoxColor.g, widget.rgbLabelBoxColor.b)
	       drawFilledBezel(widget.xLB+12, widget.yLB+4, widget.wLB-24, widget.hLB-4, 2)
	    end

	    if widget.rgbLabelColor then
	       lcd.setColor(widget.rgbLabelColor.r, widget.rgbLabelColor.g, widget.rgbLabelColor.b)
	       drawTextCenter(widget.xL, widget.yL, str, edit.fcode[widget.fL])
	    end

	    if widget.subdivs == 0 then
	       if not widget.xLV then
		  widget.xLV = widget.x0 - 0.55 * widget.radius
		  widget.xRV = widget.x0 + 0.55 * widget.radius
		  widget.yLV = widget.y0 + 1.0 * widget.radius
		  widget.yRV = widget.y0 + 1.0 * widget.radius
	       end
	       drawTextCenter(widget.xLV, widget.yLV, string.format("%s", valmin), edit.fcode[widget.fLRV])
	       drawTextCenter(widget.xRV, widget.yRV, string.format("%s", valmax), edit.fcode[widget.fLRV])
	    end
	 end

      elseif widget.type == "horizontalBar" then
	 local xc = widget.x0 - widget.barW // 2 - 2
	 local yc = widget.y0 - widget.barH // 2

	 if widget.backColor and (widget.backColor.t == "false") then
	    lcd.setColor(widget.backColor.r, widget.backColor.g, widget.backColor.b)
	    lcd.drawFilledRectangle(xc, yc, widget.barW, widget.barH)
	 end
	 
	 if ctl then
	    lcd.setClipping(xc, yc, widget.barW * ctl + 2, widget.barH)
	    for _, p in ipairs(widget.rects) do
	       lcd.setColor(p.r, p.g, p.b)
	       local px, py, pw, ph = math.floor(p.x + 0.5), math.floor(p.y + 0.5),
	       math.floor(p.w + 0.5), math.floor(p.h + 0.5)
	       lcd.drawFilledRectangle(px - xc, py - yc, pw + 1, ph)
	    end
	 end
	 lcd.resetClipping()

	 lcd.setColor(255,255,255)
	 lcd.setClipping(xc, yc, widget.barW + 2, widget.barH)
	 for ii, p in ipairs(widget.rects) do
	    local px, py, ph = math.floor(p.x + 0.5), math.floor(p.y + 0.5),
	    math.floor(p.h + 0.5)
	    lcd.drawLine(p.x - xc, p.y - yc, p.x - xc, p.y - yc + ph)
	    if widget.subdivs > 0 and (ii - 1) % widget.subdivs == 0 then
	       lcd.drawFilledRectangle(px - xc - 1, py - yc, 2, ph)
	    end
	    if widget.subdivs > 0 and ii == #widget.rects and ii % widget.subdivs == 0 then
	       lcd.drawFilledRectangle(widget.x0 + widget.barW//2 - xc - 2, p.y - yc, 2, ph)
	    end
	 end
	 lcd.resetClipping()
	 
	 lcd.setColor(255,255,255)

	 local str
	 local hPad = widget.height / 4
	 local vPad = widget.height / 8
	 local hh = math.floor(widget.height - 2 * vPad + 0.5)
	 local vv, vt

	 if not widget.fTL then widget.fTL = widget.tickFont or "Mini" end
	 if not widget.TS then widget.TS = 0 end

	 local decims
	 if widget.tickDigits then
	    decims = widget.tickDigits
	 else
	    decims = 0
	 end
	 if not widget.dp then widget.dp = decims end
	 local fmt = string.format("%%.%df", widget.dp)	       
	 
	 if sensorVal then
	    for i,v in ipairs(widget.hbarLabels) do
	       vv = widget.min + (i - 1) * (widget.max - widget.min) / (widget.majdivs)
	       vt = string.format(fmt, vv) --string.format("%d", vv)
	       drawTextCenter(v.x, v.y + widget.TS,
			      vt, edit.fcode[widget.fTL])
	    end
	 end
	 
	 if widget.label then str = widget.label else str = "Widget"..idxW end

	 if not widget.fL then
	    widget.fL = widget.labelFont or "Mini"
	 end
	 if not widget.xL then
	    widget.xL = widget.x0
	    widget.yL = widget.y0 + hh / 2 - hPad / 5
	 end
	 
	 drawTextCenter(widget.xL, widget.yL, str, edit.fcode[widget.fL])

      elseif widget.type == "verticalBar" then
	 local xc = widget.x0 - widget.barW // 2 - 2
	 local yc = widget.y0 - widget.barH // 2 - 0
	 
	 if widget.backColor and (widget.backColor.t == "false") then
	    lcd.setColor(widget.backColor.r, widget.backColor.g, widget.backColor.b)
	    lcd.drawFilledRectangle(xc, yc, widget.barW, widget.barH)
	 end

	 if ctl then
	    --lcd.setClipping(xc, yc - widget.barH * (1-ctl), widget.barW + 2, widget.barH * ctl)
	    --print(xc, yc, ctl, yc + widget.barH * (1-ctl))
	    --lcd.drawRectangle(xc, yc + widget.barH * (1-ctl), widget.barW + 2, widget.barH * (ctl))
	    lcd.setClipping(xc, yc + widget.barH * (1-ctl), widget.barW + 2, widget.barH * (ctl))
	    for _, p in ipairs(widget.rects) do
	       lcd.setColor(p.r, p.g, p.b)
	       local px, py, pw, ph = math.floor(p.x + 0.5), math.floor(p.y + 0.5),
	       math.floor(p.w + 0.5), math.floor(p.h + 0.5)
	       lcd.drawFilledRectangle(px - xc, py - yc - widget.barH * (1-ctl), pw + 1, ph)
	    end
	 end
	 lcd.resetClipping()

	 lcd.setColor(255,255,255)
	 lcd.setClipping(xc, yc, widget.barW + 2, widget.barH)
	 for ii, p in ipairs(widget.rects) do
	    local px, py, pw = math.floor(p.x + 0.5), math.floor(p.y + 0.5), math.floor(p.w + 0.5)
	    --lcd.drawLine(p.x - xc, p.y - yc, p.x - xc, p.y - yc + ph)
	    lcd.drawLine(p.x - xc + 1, p.y - yc, p.x - xc + pw, p.y - yc)	    
	    if widget.subdivs > 0 and (ii - 1) % widget.subdivs == 0 then
	       --print("#", ii,  p.y - yc, ph, widget.divs, ph / widget.divs)
	       lcd.drawFilledRectangle(px - xc, py - yc + p.h, pw, 2)
	    end
	    if widget.subdivs > 0 and ii == #widget.rects and ii % widget.subdivs == 0 then
	       --print("#", ii,  p.y - yc, ph / widget.divs)
	       --lcd.setColor(255,0,0)
	       lcd.drawFilledRectangle(px - xc, p.y - yc + 1, pw, 2)
	       --lcd.drawFilledRectangle(widget.x0 + widget.barW//2 - xc - 2, p.y - yc, pw, ph)
	    end
	 end
	 lcd.resetClipping()
	 
	 lcd.setColor(255,255,255)

	 local str
	 local hPad = widget.height / 4
	 local vPad = widget.height / 8
	 local hh = math.floor(widget.height - 2 * vPad + 0.5)
	 local vv, vt

	 if not widget.fTL then widget.fTL = widget.tickFont or "Mini" end
	 if not widget.TS then widget.TS = 0 end
	 
	 local decims
	 if widget.tickDigits then
	    decims = widget.tickDigits
	 else
	    decims = 0
	 end
	 if not widget.dp then widget.dp = decims end
	 local fmt = string.format("%%.%df", widget.dp)	       

	 
	 if sensorVal then
	    for i,v in ipairs(widget.vbarLabels) do
	       vv = widget.min + (i - 1) * (widget.max - widget.min) / (widget.majdivs)
	       vt = string.format(fmt, vv) --string.format("%d", vv)
	       local lr
	       --print("widget.labelside", widget.labelside)
	       if widget.labelside ~= "left" then
		  lr = 2 * widget.barW + 4
	       else
		  lr = -4
	       end
	       
	       drawTextCenter(v.x + lr + widget.TS, v.y,
			      vt, edit.fcode[widget.fTL])
	    end
	 end
	 
	 if widget.label then str = widget.label else str = "Widget"..idxW end

	 if not widget.fL then
	    widget.fL = widget.labelFont or "Mini"
	 end
	 if not widget.xL then
	    widget.xL = widget.x0
	    widget.yL = widget.y0 + hh / 2 - hPad / 5
	 end

	 local tb
	 if widget.labeltopbot ~= "bottom" then
	    tb = hh + hPad / 5
	 else
	    tb = 0
	 end
	 
	 drawTextCenter(widget.xL, widget.yL - tb, str, edit.fcode[widget.fL])

	 
      elseif widget.type == "sequencedTextBox" or widget.type == "stackedTextBox" then

	 if not widget.xT then
	    widget.xT = widget.x0 
	    widget.yT = widget.y0
	 end

	 if not widget.fT then
	    widget.fT = widget.textFont or "Mini"
	 end

	 if not widget.fL then
	    widget.fL = widget.labelFont or "Mini"
	 end

	 lcd.setColor(255,255,255)
	 
	 if widget.xL and widget.yL then
	    drawTextCenter(widget.xL, widget.yL, widget.label, edit.fcode[widget.fL])
	 end

	 lcd.setColor(0,0,0)
	 
	 local str
	 if textVal then
	    str = textVal
	 else
	    str = widget.text or {"..."}
	 end

	 if widget.type == "sequencedTextBox" then

	    local stro
	    if (not widget.modext) or (widget.modext < 1) then
	       if string.find(str[1], "luaE:") == 1 or string.find(str[1], "luaS:") == 1 then
		  stro = expandStr(str[1], sensorVal, widget)
	       else
		  local idx, jj
		  if sensorVal then
		     jj = math.floor(sensorVal + 0.5)
		     if jj >= 1 and jj <= #str then
			idx = jj
		     end
		  end
		  if idx then
		     stro = str[idx]
		  else
		     if sensorVal and jj then
			stro = string.format("Index %.2f/%d", sensorVal, jj)
		     else
			stro = "<No Index>"
		     end
		  end
	       end
	    else
	       if textVal then
		  stro = str[1]
	       else
		  local jj = math.floor((sensorVal or 0) + 0.5)
		  if jj >= 1 and jj <= #str then
		     stro = str[jj]
		  else
		     if sensorVal and jj then
			stro = string.format("Index %.2f/%d", sensorVal, jj)
		     else
			stro = "<No Index>"
		     end
		  end
	       end
	    end
	    
	    if stro and widget.fT ~= "None" then
	       lcd.drawText(widget.xT - lcd.getTextWidth(edit.fcode[widget.fT], stro)/2,
			    widget.yT - lcd.getTextHeight(edit.fcode[widget.fT])/2 -1,
			    stro, edit.fcode[widget.fT])
	    end
	 else -- stackedTextBox
	    if widget.fT ~= "None" then
	       local strL = #str
	       local txH = lcd.getTextHeight(edit.fcode[widget.fT])
	       --local txW
	       local yc = widget.y0 + 0.85 * txH - 0.5 * (.41 * txH) * (3 * #widget.text + 1)
	       local stro
	       for ii = 0, strL - 1 , 1 do

		  if not widget.modext or widget.modext < 1 then
		     stro = expandStr(str[ii + 1], sensorVal,
				      widget)
		  else
		     stro = str[ii+1]
		  end
		  		  
		  --txW = lcd.getTextWidth(edit.fcode[widget.fT], stro)
		  drawTextCenter(widget.x0, yc + 1.16 * txH * ii, stro, edit.fcode[widget.fT])		  
	       end
	    end
	 end
      
      elseif widget.type == "panelLight" then
	 local nS = 18
	 local ren = lcd.renderer()

	 if not widget.xPL then
	    widget.xPL = widget.x0
	    widget.yPL = widget.y0
	 end

	 if not widget.xL then
	    widget.xL = widget.xPL;
	    widget.yL = widget.yPL + 12;
	 end

	 if not widget.fL then
	    widget.fL = widget.labelFont or "Mini"
	 end

	 ren:reset()
	 for th = 0, 2 * math.pi, 2 * math.pi / nS do
	    ren:addPoint(
	       widget.xPL + widget.radius * math.sin(th),
	       widget.yPL + widget.radius * math.cos(th)
	    ) 
	 end
	 --if idxW == 1 then print("pl", sensorVal, widget.max, widget.min) end

	 if sensorVal and sensorVal > (widget.max - widget.min) / 2  then
	    if widget.rgbLightColor then
	       lcd.setColor(widget.rgbLightColor.r, widget.rgbLightColor.g, widget.rgbLightColor.b)
	       ren:renderPolygon(1)
	    end
	 else
	    if widget.rgbBackColor and widget.backColor ~= "transparent" then
	       lcd.setColor(widget.rgbBackColor.r, widget.rgbBackColor.g, widget.rgbBackColor.b)
	       ren:renderPolygon(1)
	    end
	 end
	 	 
	 if widget.rgbBezelColor then
	    lcd.setColor(widget.rgbBezelColor.r, widget.rgbBezelColor.g, widget.rgbBezelColor.b)
	    ren:renderPolyline(2)
	 end

	 --print(widget.y0, widget.yL)
	 
	 lcd.setColor(255,255,255)

	 if widget.xL and widget.fL ~= "None" then
	    lcd.drawText(widget.xL - lcd.getTextWidth(edit.fcode[widget.fL], widget.label) / 2,
			 widget.yL - lcd.getTextHeight(edit.fcode[widget.fL]) / 2,
			 widget.label, edit.fcode[widget.fL])
	 end
	 
      elseif widget.type == "rawText" then
	 
	 if not widget.xRT then
	    widget.xRT = widget.x0
	    widget.yRT = widget.y0
	 end
	 
	 if not widget.fT then
	    widget.fT = widget.textFont or "Mini"
	 end

	 local tJ
	 if widget.textJust then
	    tJ = widget.textJust
	 else
	    tJ = "center"
	 end

	 local str = widget.text or {"..."}

	 if widget.fT ~= "None" then
	    local strL = #str
	    local txH = lcd.getTextHeight(edit.fcode[widget.fT])
	    local hgt = strL * 0.94 * txH
	    local txW
	    local maxW = lcd.getTextWidth(edit.fcode[widget.fT], widget.text[1])
	    for ii = 2, strL, 1 do
	       if lcd.getTextWidth(edit.fcode[widget.fT], widget.text[ii]) > maxW then
		  maxW = lcd.getTextWidth(edit.fcode[widget.fT], widget.text[ii])
	       end
	    end

	    local xB = txH / 2
	    local yB = txH / 4
	    local xb0
	    if tJ == "center" then
	       xb0 = 0
	    elseif tJ == "left" then
	       xb0 = maxW / 2 
	    elseif tJ == "right" then
	       xb0 = -maxW / 2
	    end

	    if widget.backColor and widget.backColor ~= "transparent" then
	       setColorRGB(widget.rgbBackColor)
	       drawFilledBezel(widget.xRT + xb0, widget.yRT, maxW + 2 * xB, hgt + 2 * yB, 2)
	    end
	    
	    if widget.rgbTextColor then
	       setColorRGB(widget.rgbTextColor)
	    else
	       lcd.setColor(255,255,255)
	    end

	    local yc = math.floor(widget.yRT  - hgt / 2 + 0.5) + txH / 2 - 2
	    local stro
	    local x00
	    for ii = 0, strL - 1 , 1 do
	       if not widget.modext or widget.modext < 1 then
		  stro = expandStr(str[ii + 1], sensorVal,
				   widget)
	       else
		  stro = str[ii+1]
	       end
	       txW = lcd.getTextWidth(edit.fcode[widget.fT], stro)
	       if tJ == "center" then
		  x00 = 0
	       elseif tJ == "left" then
		  x00 = txW / 2
	       elseif tJ == "right" then
		  x00 = -txW / 2
	       end
	       drawTextCenter(widget.xRT + x00, yc + (0.94 * txH) * ii, stro,
			    edit.fcode[widget.fT])
	    end
	 end
      elseif widget.type == "verticalTape" then
	 
	 local ren = lcd.renderer()
	 local width = widget.width;
	 local height = widget.height;
	 local barW = width - 110;
	 local barH = height - 30;
	 
	 local val = sensorVal or 0
	 
	 local wH
	 if not widget.handed then wH = "left" else wH = widget.handed end

	 -- background rectangle
	 if (widget.backColor ~= "transparent") then
	    lcd.setColor(0,0,0)
	    if widget.rgbBackColor then
	       lcd.setColor(widget.rgbBackColor.r, widget.rgbBackColor.g, widget.rgbBackColor.b)
	    end
	    lcd.drawFilledRectangle(widget.x0 - barW/2, widget.y0 - barH/2, barW, barH);
	 end
	 
	 -- outline
	 lcd.setColor(255,255,255)
	 lcd.drawRectangle(widget.x0 - barW/2, widget.y0 - barH/2, barW, barH);
	 
	 -- draw label
	 
	 local fL
	 if not widget.labelFont then
	    fL = "Mini"
	 else
	    fL = widget.labelFont
	 end
	 
	 local xL, yL
	 if not widget.xL then
	    xL = widget.x0
	    yL = widget.y0 + barH / 2 + lcd.getTextHeight(edit.fcode[fL])
	 else
	    xL = widget.xL
	    yL = widget.yL
	 end
	 
	 if (widget.labelFont ~= "None") then
	    lcd.setColor(255,255,255)
	    drawTextCenter(xL, yL, widget.label, edit.fcode[fL]);
	 end

	 local pV
	 if not widget.valuePos then
	    pV = "side"
	 else
	    pV = widget.valuePos
	 end
	 
	 local xV
	 local yV
	 local fV
	 if not widget.valueFont then
	    fV = "Mini"
	 else
	    fV = widget.valueFont
	 end
	 
	 --draw value on top
	 if (pV == "Top") then
	    if not widget.xV then
	       xV = widget.x0
	       yV = widget.y0 - barH / 2 
	    end
	    if (widget.labelFont ~= "None") then
	       lcd.setColor(255,255,255)
	       lcd.drawText(string.format("%g", val), xV, yV, edit.fcode[fV])
	    end
	 end
	 
	 -- draw pointer triangle
	 local dx, dx1
	 
	 if (wH == "left") then
	    dx = barW / 2;
	    dx1 = -5;
	 else
	    dx = -barW / 2;
	    dx1 = 5;
	 end
	 
	 lcd.setColor(255,255,255)
	 
	 ren:reset()
	 ren:addPoint(widget.x0 + dx, widget.y0 + 5)
	 ren:addPoint(widget.x0 + dx, widget.y0 - 5)
	 ren:addPoint(widget.x0 + dx + dx1, widget.y0)
	 ren:addPoint(widget.x0 + dx, widget.y0 + 5)
	 ren:renderPolygon()
	 
	 -- draw side value label box and number
	 
	 if (pV == "Side") then
	    if (wH == "left") then
	       xV = widget.x0 + barW;
	    else 
	       xV = widget.x0 - barW;
	    end
	    yV = widget.y0 + .04 * lcd.getTextHeight(edit.fcode[fV])
	    lcd.setColor(0,0,0)
	    if (widget.backColor ~= "transparent") then
	       if widget.rgbBackColor then
		  lcd.setColor(widget.rgbBackColor.r, widget.rgbBackColor.g, widget.rgbBackColor.b)
	       end
	       if (wH == "left") then
		  lcd.drawFilledRectangle(widget.x0 + barW/2, widget.y0 - 10, barW, 20)
	       else
		  lcd.drawFilledRectangle(widget.x0 - 3 * barW/2, widget.y0 - 10, barW, 20)
	       end
	    end
	    
	    lcd.setColor(255,255,255)
	    
	    if (wH == "left") then
	       lcd.drawRectangle(widget.x0 + barW/2, widget.y0 - 10, barW, 20)
	    else
	       lcd.drawRectangle(widget.x0 - 3 * barW/2, widget.y0 - 10, barW, 20)
	    end
	    
	    lcd.setColor(255,255, tC)
	    local str = string.format("%d", math.floor(val + 0.5))
	    --local dy = lcd.getTextHeight(edit.fcode[fV]) / 2 + 1
	    if (wH == "left") then
	       drawTextCenter(xV, yV - 1, str, edit.fcode[fV]);
	    else
	       drawTextCenter(xV, yV - 1, str, edit.fcode[fV])
	    end
	 end

	 local step = widget.step or 1;
	 local delta = val % step;
	 local xp, yp, yv 
	 local nums = widget.numbers; -- # of numbers shown in tape
	 local zp = nums / 2;
	 local inc = step / nums;
	 local k1 = (zp * nums) / step - (zp+1); -- should be zp .. + 1 to make sure 
	 local k2 = (zp * nums) / step + (zp+1); -- we go past clip point on both ends

	 --print(step, delta, zp, inc, k1, k2)
	 
	 local fT
	 if not widget.tapeFont then
	    fT = "Mini"
	 else
	    fT = widget.tapeFont
	 end

	 if (wH == "left") then
	    xp = widget.x0 + barW/4 + 3;
	 else
	    xp = widget.x0 - barW/4 - 2;
	 end

	 -- draw the actual tape
	 lcd.setColor(255,255,255)
	 lcd.setClipping(widget.x0 - barW / 2, widget.y0 - barH / 2, barW, barH)

	 local xc0 = widget.x0 -  barW / 2 -- clip resets 0,0 to 
	 local yc0 = widget.y0 - barH / 2  -- top left of clip region
	 local idx
	 local kdx = k1
	 local str, dy

	 
	 repeat
	    --for kdx = k1, k2, 1 do
	    idx = kdx * inc
	    yp = widget.y0 - zp * (barH / step) + (barH/step) * (delta/step) * inc + (barH / step) * idx
	    yv = zp * step / inc - step * idx / inc  + (val - delta)
	    yv = math.floor(yv * 100 + 0.5) / 100
	    str = string.format("%g", yv)
	    dy = lcd.getTextHeight(edit.fcode[fT]) / 2
	    if wH == "left" then
	       lcd.drawText(xp - xc0 - lcd.getTextWidth(edit.fcode[fT], str), yp - yc0 - dy, str,
			    edit.fcode[fT])
	    else
	       lcd.drawText(xp - xc0, yp - yc0 - dy, str, edit.fcode[fT])
	    end
	    if (wH == "left") then
	       lcd.drawLine(widget.x0 - barW/2 - xc0, yp - yc0, widget.x0 - barW/2 + 7 - xc0, yp - yc0)
	    else
	       lcd.drawLine(widget.x0 + barW/2 - xc0, yp - yc0, widget.x0 + barW/2 - 7 - xc0, yp - yc0)
	    end
	    kdx = kdx + 1
	 until kdx > k2
	 lcd.resetClipping()

	 foo = (foo or 0) + 1
	 
	 -- draw the value in overlay mode
	 if (pV == "Overlay") then
	    if (widget.backColor ~= "transparent") then
	       lcd.setColor(widget.rgbBackColor.r, widget.rgbBackColor.g, widget.rgbBackColor.b)
	       lcd.drawFilledRectangle(widget.x0 - barW/2, widget.y0 - 14, barW, 28);
	    end
	    
	    lcd.drawRectangle(widget.x0 - barW/2, widget.y0 - 12, barW, 24);
	    
	    if not widget.xV then
	       xV = widget.x0 + 20;
	       yV = widget.y0;
	    else
	       xV = widget.xV
	       yV = widget.yV
	    end
	    
	    if (widget.valueFont ~= "None") then
	       str = string.format("%g", math.floor(val * 100 + 0.5) / 100)
	       lcd.drawText(str, xV - lcd.getTextWidth(edit.fcode[widget.valueFont], str) ,
			    yV, edit.fcode[widget.valueFont]);
	    end
	    --ctx.strokeStyle = "white";
	    --ctx.beginPath();
	    lcd.setColor(255,255,255)
	    lcd.drawRectangle(widget.x0 - barW/2, widget.y0 - barH/2, barW, barH);
	    --ctx.stroke();
	 end
      elseif widget.type == "artHorizon" then
	 
	 local HP = require 'DFM-InsP/hp1345a'
	 local function drawPitch(roll, pitch, pitchR, radAH, X0, Y0, scl)

	    local XH,YH,X1,X2,X3,Y1,Y2,Y3,X4,Y4
	    local pp, pps
	    local XHS = 18 * radAH / 70
	    local  XHL = 40 * radAH / 70
	    local  scale = scl * radAH / 70
	    
	    local sinRoll = math.sin(math.rad(-roll))
	    local cosRoll = math.cos(math.rad(-roll))
	    local delta = pitch % 15    
	    local ren = lcd.renderer()
	    
	    --for (let i = delta - 45; i < 45 + delta; i = i + 15) {

	    local i = delta - 45
	    repeat
	       --if (math.abs(pitch - i % 360) < 0.01) then
	       if math.abs(pitch - i) < 0.01 then
		  XH = XHL;
	       else
		  XH = XHS;
	       end
	       YH = pitchR * i                      
	       pp = pitch - i
	       pps = string.format("%d", math.floor(pp*10 + 0.5) / 10)
	       
	       X1 = -XH * cosRoll - YH * sinRoll;
	       Y1 = -XH * sinRoll + YH * cosRoll;
	       X2 = (XH - 0) * cosRoll - YH * sinRoll;
	       Y2 = (XH - 0) * sinRoll + YH * cosRoll;
	       X3 = (XH + 5) * cosRoll - (YH - 3) * sinRoll;
	       Y3 = (XH + 5) * sinRoll + (YH - 3) * cosRoll;	
	       X4 = (-XH - 18 * scale * #pps - 5) * cosRoll - (YH - 3) * sinRoll;
	       Y4 = (-XH - 18 * scale * #pps - 5) * sinRoll + (YH - 3) * cosRoll;	
	       
	       if( not ( (X1 < -radAH and X2 < -radAH) or  (X1 > radAH and X2 > radAH)
		      or (Y1 < -radAH and Y2 < -radAH) or  (Y1 > radAH and Y2 > radAH) ) ) then
		  lcd.setColor(255,255,255)
		  ren:reset()
		  ren:addPoint(X0 + radAH + X1, Y0 + radAH + Y1)
		  ren:addPoint(X0 + radAH + X2, Y0 + radAH + Y2)
		  if (XH == XHL) then
		     ren:renderPolyline(3)
		  else
		     ren:renderPolyline(2)
		  end
		  
		  if (XH == XHS) then
		     HP.drawHP1345A(X0 + radAH + X3, Y0 + radAH + Y3, pps, scale,
				    math.rad(roll), 2);
		     HP.drawHP1345A(X0 + radAH + X4, Y0 + radAH + Y4, pps, scale,
				    math.rad(roll), 2);
		  end
	       end
	       i = i + 15
	    until i >= 45 + delta
	 end

	 --[[
	    function artHorizon is based on code in the Jeti Artificial Horizon App
	    
	    Copyright (c) 2016 JETI
	    Copyright (c) 2015 dandys.
	    Copyright (c) 2014 Marco Ricci.
	    
	    Use here conforms with the license terms
	 --]]
    
	 local pitch = pitchVal or 0 -- system.getInputs("P2") * 90
	 local roll = rollVal or 0 --system.getInputs("P3") * 180

	 local rowAH = widget.width / 2 - 20;
	 local radAH = widget.width / 2 - 20;
	 local pitchR = radAH / 25;

	 local tanRoll
	 local cosRoll
	 
	 local dPitch_1
	 local dPitch_2

	 local X0, Y0, X1, Y1, Y2, YH
	 local ren = lcd.renderer()

	 if pitch >= 0 then -- heaven knows why we have to do this
	    dPitch_1 = pitch % 180
	 else
	    dPitch_1 = -1*(-pitch % 180)
	 end
	 
	 --print(pitch, dPitch_1)
	 if (dPitch_1 > 90) then
	    dPitch_1 = 180 - dPitch_1
	 end
	 if (roll == 270) then
	    roll = 269.99;
	 end
	 if (roll == 90) then
	    roll = 89.99;
	 end
	 
	 cosRoll = 1 / math.cos(math.rad(roll))
	 
	 if (pitch > 270) then
	    dPitch_1 = -dPitch_1 * pitchR * cosRoll
	    dPitch_2 = radAH * cosRoll
	 elseif (pitch > 180) then
	    dPitch_1 = dPitch_1 * pitchR * cosRoll
	    dPitch_2 = -radAH * cosRoll
	 elseif (pitch > 90) then
		  dPitch_1 = -dPitch_1 * pitchR * cosRoll
		  dPitch_2 = -radAH * cosRoll
	 else
	    dPitch_1 = dPitch_1 * pitchR * cosRoll
	    dPitch_2 = radAH * cosRoll
	 end

	 --print(dPitch_1, dPitch_2)
	 
	 tanRoll = -math.tan(math.rad(roll))
	 
	 X1 = 0
	 YH = (-radAH) * tanRoll
	 Y1 = YH + dPitch_1
	 Y2 = YH + 1.5 * dPitch_2 
	 
	 -- define clipping region 
	 X0 = widget.x0 - radAH
	 Y0 = widget.y0 - radAH
	 lcd.setClipping(X0, Y0, 2 * radAH, 2 * radAH)
	 X0 = 0
	 Y0 = 0
	 -- draw sky over entire box
	 lcd.setColor(widget.rgbSkyColor.r, widget.rgbSkyColor.g, widget.rgbSkyColor.b)
	 lcd.drawFilledRectangle(X0, Y0, 2 * radAH + 1, 2 * radAH + 1);
	 
	 lcd.setColor(widget.rgbLandColor.r, widget.rgbLandColor.g, widget.rgbLandColor.b)
	 ren:reset()

	 if (Y1 < Y2) then
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y1)
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y2)
	 elseif (Y1 > Y2) then
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y2)
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y1)
	 end

	 X1 = 2 * radAH + 1
	 YH = (radAH) * tanRoll
	 Y1 = YH + dPitch_1
	 Y2 = YH + 1.5 * dPitch_2
	 
	 if (Y1 < Y2) then
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y2)
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y1)
	 elseif (Y1 > Y2) then
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y1)
	    ren:addPoint(X0 + X1, Y0 + rowAH + Y2)
	 end				       
	 ren:renderPolygon(1)
	 
	 lcd.setColor(255,255,255)
	 lcd.drawLine(X0, Y0, X0, Y0 + 2 * radAH + 1);
	 lcd.drawLine(X0 + 2 * radAH - 1, Y0, X0 + 2 * radAH - 1, Y0 + 2 * radAH - 1)
	 lcd.drawLine(X0, Y0 + 2 * radAH - 1, X0 + 2 * radAH - 1, Y0 + 2 * radAH - 1)
	 lcd.drawLine(X0, Y0, X0 + 2 * radAH, Y0)

	 lcd.drawLine(X0 + radAH - 0.7 * radAH, Y0 + radAH, X0 + radAH - 0.2 * radAH, Y0 + radAH);
	 lcd.drawLine(X0 + radAH - 0.2 * radAH, Y0 + radAH,
		      X0 + radAH - 0.2 * radAH, Y0 + radAH + radAH / 10);
	 lcd.drawLine(X0 + radAH + 0.7 * radAH, Y0 + radAH, X0 + radAH + 0.2 * radAH, Y0 + radAH);
	 lcd.drawLine(X0 + radAH + 0.2 * radAH, Y0 + radAH,
		      X0 + radAH + 0.2 * radAH, Y0 + radAH + radAH / 10);
	 drawPitch(roll, pitch, pitchR, radAH, X0, Y0, 0.4);
	 
	 lcd.resetClipping()

	 --X0 = widget.x0 - radAH
	 --Y0 = widget.y0 - radAH

	 local fL
	 if not widget.labelFont then
	    fL = "Mini"
	 else
	    fL = widget.labelFont
	 end
	 
	 if not widget.xL then
	    widget.xL = widget.x0
	    widget.yL = widget.y0 + radAH + lcd.getTextHeight(edit.fcode[fL])
	 end

	 lcd.setColor(255,255,255)
	 drawTextCenter(widget.xL, widget.yL, widget.label, edit.fcode[fL])
      elseif widget.type == "chartRecorder" then

	 --local chartOffsetXL = 12;
	 --local chartOffsetYT = 18;
	 --local chartOffsetYB = 20;
	 --local chartOffsetXV = 34;

	 local chartOffsetV = 13;
	 
	 local timeStamps = {
	    {"0:00", "0:05", "0:10", "0:15", "0:20", "0:25", "0:30"},
	    {"0:00", "0:10", "0:20", "0:30", "0:40", "0:50", "1:00"},
	    {"0:00", "0:20", "0:40", "1:00", "1:20", "1:40", "2:00"},
	    {"0:00", "0:40", "1:20", "2:00", "2:40", "3:20", "4:00"},
	    {"0:00", "1:20", "2:40", "4:00", "5:20", "6:40", "8:00"}
	 }
	 
	 local maxTraces = widget.maxTraces or 1
	 maxTraces = math.max(1, math.min(4, maxTraces));

	 local barOffset
	 local barWidth = 21;

	 local traceNumber = widget.traceNumber or 1
	 barOffset = (traceNumber - 1) *  (barWidth);
	 barOffset = math.max(0, math.min(3 * barWidth, barOffset));

	 --local chartOffsetXR = barWidth + maxTraces * barWidth;

	 local timeSpan = stampIndex[widget.timeSpan or "t60"]

	 --arrR.boxW = 2 * (arr.width / 2 - chartOffsetXR / 2 - chartOffsetXL / 2) + 4;
	 --arrR.boxH = arr.height - (chartOffsetYT + chartOffsetYB);
	 --arrR.boxXL = arr.x0 - arr.width/2 + chartOffsetXL;
	 --arrR.boxYL = arr.y0 - arr.height/2 + chartOffsetYT;
	 --arrR.vertX = arrR.boxXL + arrR.boxW + chartOffsetXV;
	 --arrR.vertYB = arrR.boxYL + arrR.boxH
	 --arrR.vertYT = arrR.boxYL
    
	 setColorRGB(widget.rgbBackColor)
	 
	 if (traceNumber == 1 and widget.backColor ~= "transparent" ) then
	    lcd.drawFilledRectangle(widget.x0 - widget.width/2,
				    widget.y0 - widget.height/2, widget.width, widget.height)
	    --lcd.setColor(255,0,0)
	    --lcd.drawRectangle(1,1,318,158)
	 end

	 lcd.setColor(255,255,255)
	 --print(widget.x0 - widget.width/2, widget.y0 - widget.height/2, widget.width, widget.height)
	 
	 --lcd.drawRectangle(widget.x0 - widget.width/2, widget.y0 - widget.height/2,
	 --widget.width, widget.height);
	 
	 setColorRGB(widget.rgbChartBackColor)
	 
	 if (traceNumber == 1) then
	    lcd.drawFilledRectangle(widget.boxXL, widget.boxYL, widget.boxW, widget.boxH);
	 end

	 lcd.setColor(255,255,255)
	 if (traceNumber == 1) then
	    lcd.drawRectangle(widget.boxXL, widget.boxYL, widget.boxW, widget.boxH);
	 end
	 
	 lcd.drawLine(widget.vertX + barOffset, widget.vertYB, widget.vertX + barOffset, widget.vertYT)
	 
	 local ticL = 6; 
	 for i=0,10,1 do 
	    local tl
	    if (i % 5 == 0) then tl = ticL else tl = ticL / 2 end
	    lcd.drawLine(widget.vertX + barOffset,
			 widget.vertYB + i * (widget.vertYT - widget.vertYB) / 10,
			 widget.vertX - tl + barOffset,
			 widget.vertYB + i * (widget.vertYT - widget.vertYB) / 10)	
	 end
	 
	 lcd.setColor(255,255,255)

	 -- set font to "Mini"
	 
	 local hh = lcd.getTextHeight(FONT_MINI) + 6

	 local str
	 str = string.format("%g", widget.min)
	 drawTextCenter(widget.vertX - chartOffsetV + barOffset, widget.vertYB + hh / 2 -2, str, FONT_MINI)
	 str = string.format("%g", widget.max)
	 drawTextCenter(widget.vertX - chartOffsetV + barOffset, widget.vertYT - hh / 2, str, FONT_MINI)

	 local xx

	 if (traceNumber == 1) then

	    local now
	    local timeS
	    local timeLine
	    local timeTic
	    local remTic
	    local intTic
	    
	    --local now = system.getTimeCounter()

	    if #widget.chartSample >= MAXSAMPLE then
	       now = system.getTimeCounter() -- widget.chartSampleXP[MAXSAMPLE]
	       timeS = (now - widget.chartStartTime) / 1000.0
	       timeLine = widget.chartInterval * MAXSAMPLE / 1000
	       timeTic = timeLine / 6
	       remTic = timeS % timeTic
	       intTic = (timeS // timeTic) * timeTic
	    end
	    
	    local mm, ss --, str
	    --print(timeS, timeLine, #widget.chartSample)
	    for i=-1,6,1 do
	       xx = widget.boxXL + i * widget.boxW / 6
	       if i == 6 then xx = xx - 1 end
	       --if timeS < timeLine then
	       if #widget.chartSample < MAXSAMPLE then
		  --if #widget.chartSample < MAXSAMPLE then
		  --print("timeS, timeLine", timeS, timeLine)
		  if i >= 0 then
		     drawTextCenter(xx, widget.vertYB + hh - 6, timeStamps[timeSpan][i + 1], FONT_MINI)
		     lcd.drawLine(xx, widget.vertYB, xx, widget.vertYB + ticL)
		  end
	       else
		  --now = widget.chartSampleXP[MAXSAMPLE]
		  --timeS = (now - widget.chartStartTime) / 1000.0
		  --remTic = timeS % timeTic
		  --intTic = (timeS // timeTic) * timeTic
		  xx = widget.boxW - math.floor(remTic * widget.boxW / timeLine + 0.5)
				     - i * math.floor(widget.boxW / 6 + 0.5)
		  mm = (intTic - timeTic * i) // 60
		  ss = intTic - timeTic * i - mm * 60
		  str = string.format("%d:%02d", mm, ss)
		  lcd.setClipping(widget.boxXL, 0, widget.boxW, Screen.image_height_px) --,160)
		  drawTextCenter(xx, widget.vertYB + hh - 6,
				 str, FONT_MINI)
		  lcd.drawLine(xx, widget.vertYB, xx, widget.vertYB + ticL)
		  lcd.resetClipping()
		  
		  --[[
		  -------------------------------------------
		  if 6 - i + 1 == 1 then
		     str = "Now"
		  else
		     str = "-" .. timeStamps[timeSpan][6 - i + 1]
		  end
		  drawTextCenter(xx, widget.vertYB + hh - 6, str, FONT_MINI)
		  lcd.drawLine(xx, widget.vertYB, xx, widget.vertYB + ticL)
		  -------------------------------------------
		  --]]

	       end
	    end
	 end

	 --local xmin = 0;
	 --local xmax = 2;
	 local ymin -- = 0;
	 local ymax -- = 100;
	 local xp, yp, fy --x, xp, y, yp, fx, fy

	 setColorRGB(widget.rgbChartTraceColor)

	 local np = 0
	 --local yc 
	 local ren = lcd.renderer()
	 --print("sensorVal, #widget.chartSample", sensorVal, #widget.chartSample)
	 if sensorVal and widget.chartSample and #widget.chartSample > 0 then
	    ren:reset()
	    local aa = widget.boxW / MAXSAMPLE
	    local bb = widget.boxXL
	    local cc = widget.chartSampleYP
	    for i, _ in ipairs(widget.chartSample) do
	       --xp = widget.chartSampleXP[i]
	       yp = cc[i]
	       xp = bb + i * aa 
	       --yc = math.max(ymin, math.min(v, ymax))
	       --fy = (yc - ymin) / (ymax - ymin)	    
	       --yp = widget.boxYL + (1 - fy) * widget.boxH
	       if np < 127 then
		  ren:addPoint(xp, yp)
		  np = np + 1
	       else
		  ren:addPoint(xp, yp)
		  ren:renderPolyline(2)
		  ren:reset()
		  ren:addPoint(xp, yp)
		  np = 1
	       end
	    end
	 end
	 ren:renderPolyline(2)

	 --[[
	 for t= 0,2,0.02 do
	    x = t;
	    y = 0.9 * math.sin(2 * math.pi * (t -  math.pi / 4 * (traceNumber - 1)));
	    fx = (x - xmin) / (xmax - xmin);
	    xp = widget.boxXL + fx * widget.boxW
	    fy = (y - ymin) / (ymax - ymin)
	    yp = widget.boxYL + (1 - fy) * widget.boxH
	    ren:addPoint(xp, yp);
	 end
	 ren:renderPolyline(2)
	 --]]

	 ymin = widget.min;
	 ymax = widget.max;

	 if sensorVal then
	    fy = (sensorVal - ymin) / (ymax - ymin);
	    fy = math.max(0, math.min(fy, 1));
	    lcd.drawFilledRectangle(widget.vertX - 3 * ticL + barOffset,
				    widget.vertYT + (1 - fy) * widget.boxH,
				    2 * ticL, fy * widget.boxH);
	    
	 end
	 hh = lcd.getTextHeight(FONT_MINI) + 2;
	 --print(hh)
	 local labelStep = 3 + widget.boxW / maxTraces;
	 local labelOffset = (traceNumber - 1) * labelStep - hh / 2
	 
	 lcd.setColor(255,255,255)
	 --local function drawFilledBezel(xc,yc,w,h,z)
	 --print(widget.boxYL, hh)
	 drawFilledBezel(widget.boxXL + labelOffset + hh / 2, widget.boxYL - hh/2 -1, hh-2, hh-2, 3)
	 --set font to "Mini"
	 --ctx.textAlign = "left";
	 lcd.drawText(widget.boxXL + labelOffset + hh + 2, widget.boxYL - hh - 1, widget.label, FONT_MINI)
	 setColorRGB(widget.rgbChartTraceColor)
	 --ctx.fillStyle = traceColor;
	 drawFilledBezel(widget.boxXL + labelOffset + hh/2, widget.boxYL - hh/2 - 1, hh - 4, hh - 4, 3)
      end
      prof.mark(widget.type or "?")
   end
   ---[[
   lcd.setColor(255,255,255)
   --if select(2, system.getDeviceType()) == 1 then
      --lcd.drawText(300,0, string.format("%02d", math.floor(loopCPU + 0.5)), FONT_MINI)   
      --lcd.drawText(300,80, string.format("%02d", system.getCPU()), FONT_MINI)
   --end
   --]]
end

local function prtForm(w,h)
   
   if subForm == formN.editlua then
      --print("prtForm formN.editlua", savedRow, savedRow2)
      --if lua.loadErr then
	 --print(lua.loadErr)
	 --lcd.drawText(5,0, lua.loadErr, FONT_MINI)
      --end
      --print("prtForm calling setVariables", savedRow, savedRow2)
      --setVariables() -- now called from loop()
      if savedRow == 3 then
	 local sp = InsP.settings.selectedPanel
	 if not InsP.panels[sp][savedRow2].luastring then
	    InsP.panels[sp][savedRow2].luastring = {}
	    --InsP.panels[sp][savedRow2].luastring[1] = ""
	 end
	 LE.luaEditPrint(InsP.panels[sp][savedRow2], 1, evaluate)
      elseif savedRow == 6 then
	 LE.luaEditPrint(InsP.variables[savedRow2], 1, evaluate)	 
      end
      
   elseif subForm == formN.editpanel and InsP.panels[InsP.settings.selectedPanel] then
      local ip = InsP.panels[InsP.settings.selectedPanel]
      if dispSave == 0 then
	 dispSave = InsP.settings.window1Panel
      end
      InsP.settings.window1Panel = InsP.settings.selectedPanel
      printForm(Screen.image_width_px - 2, Screen.image_height_px - 1,1) --318,159,1)
      prof.mark("after panel")
      lcd.setColor(180,180,180)
      lcd.drawFilledRectangle(0,Screen.image_height_px - 2,Screen.image_width_px-1,
			      h - Screen.image_height_px) --158, 318, 20)
      lcd.setColor(0,0,0)
      local ipeg = ip[edit.gauge]
      if not ipeg then return end
      local xx, yy = ipeg.x0, ipeg.y0 -- default for Center
      local ff
      local ss
      local mm
      local dd
      local ii = edit.ops[edit.opsIdx]
      if (ii == "Value") and ipeg.xV then
	 xx = ipeg.xV
	 yy = ipeg.yV
	 ff = ipeg.fV
      elseif (ii == "Label") and ipeg.xL then
	 xx = ipeg.xL
	 yy = ipeg.yL
	 ff = ipeg.fL
      elseif (ii == "Text") and (ipeg.xT or ipeg.xRT) then
	 if ipeg.xRT then
	    xx = ipeg.xRT
	    yy = ipeg.yRT
	    else
	    xx = ipeg.xT
	    yy = ipeg.yT
	 end
	 ff = ipeg.fT	 
      elseif (ii == "MMLbl") and ipeg.xLV and ipeg.xRV then
	 xx = (ipeg.xLV + ipeg.xRV) / 2
	 yy = ipeg.yLV
	 ff = ipeg.fLRV
      elseif (ii == "Center") and ipeg.xPL then
	 xx = ipeg.xPL
	 yy = ipeg.yPL
	 ff = ipeg.fL
      elseif (ii == "TicLbl") and ipeg.fTL then
	 ff = ipeg.fTL
	 dd = ipeg.dp
      elseif (ii == "TicSpc") and ipeg.TS then
	 ss = tonumber(math.floor(ipeg.TS))
      elseif (ii == "MinMx") then
	 mm = "Edit Min Max"
	 if ipeg.type == "chartRecorder" then
	    xx = ipeg.vertX - ipeg.barWidth / 2 + (ipeg.traceNumber - 1) * ipeg.barWidth
	    yy = (ipeg.vertYB + ipeg.vertYT) / 2
	    ff = "Mini"
	 end
	 
      end

      --print("typ", ipeg.type, edit.gaugeName[ipeg.type].sn)
      
      local typ = edit.gaugeName[ipeg.type].sn
      if not typ then typ = "---" end

      if not dd then dd = 0 end
      
      local fn
      if ff then fn = string.format("D: %d F: ", dd) else fn = ""; ff = "" end
      if ss then fn = "Spacing: "; ff=ss end
      if mm then fn = ""; ff = mm end

      local sss = string.format("Widget %d Type: %s  [%d,%d]  %s %s",
				edit.gauge, typ, xx, yy, fn, ff)
      lcd.setColor(255,255,255)
      --lcd.drawFilledRectangle(10, Screen.image_height_px, lcd.getTextWidth(FONT_NORMAL, sss),
			--lcd.getTextHeight(FONT_NORMAL, sss))
      lcd.setColor(0,0,0)
      lcd.drawText(10, Screen.image_height_px - 2, sss, FONT_NORMAL)

      lcd.setColor(180,180,180)
      lcd.drawLine(0, yy, w, yy)
      lcd.drawLine(xx, 0, xx, h)      
      prof.mark("editor extras")
   end
end

local function destroy(icode)
   local fp
   local save = {}
   --print("DFM-InsP: icode " .. tostring(icode))
   if InsP.settings.writeBD then
      save.panels = InsP.panels
      save.panelImages = InsP.panelImages
      save.settings = InsP.settings
      save.variables = InsP.variables
      save.colors = InsP.colors
      save.widgetColors = InsP.widgetColors      
      --print("saving jsnVersion", jsnVersion)
      save.jsnVersion = jsnVersion
      save.stateSw = stateSw
      for _,v in pairs(stateSw) do
	 -- remove switchItem keys
	 -- will reconstitute switchitem(s) on init since
	 -- we can't serialize them to json
	 v.switch = nil 
      end
      
      -- convert Id to hex, otherwise it comes in as a float and loss of precision
      -- creates invalid result on read
      if save.panels then
	 for i in ipairs(save.panels) do
	    if not save.panels[i] then print("nil panel", i) end
	    for _, v in ipairs(save.panels[i]) do
	       for kk,vv in pairs(v) do
		  if kk == "chartSample" then v[kk] = {} end
		  if kk == "chartSampleYP" then v[kk] = {} end
		  if kk == "chartSampleXP" then v[kk] = {} end		  		  
		  if kk == "SeId" or kk == "rollSeId" or kk == "pitchSeId" then
		     v[kk] = string.format("0X%X", vv)
		  end
	       end
	    end
	 end
      end

      if save.variables then
	 for i,v in ipairs(save.variables) do
	    if v.SeId then save.variables[i].SeId = string.format("0X%X", v.SeId) end
	    -- json.encode refuses NaN and inf (e.g. a ratio while the divisor
	    -- reads 0); these are run-time values anyway (min/max/avg are reset
	    -- on load), so drop any that aren't finite
	    for _, k in ipairs({"value", "min", "max", "avg", "sum"}) do
	       local x = v[k]
	       if type(x) == "number" and (x ~= x or x == math.huge or x == -math.huge) then
		  v[k] = nil
	       end
	    end
	 end
      end
      
      -- don't save the list of panels and background images, read new each time we start
      if save.settings then
	 for k, _ in pairs(save.settings) do
	    if k == "panels" then save.settings.panels = {} end
	    if k == "backgrounds" then save.settings.backgrounds = {} end	       
	 end
      end
      -- encode first: opening the file for writing empties it, so a failed
      -- encode would leave the pilot with an empty settings file
      local okE, text = pcall(json.encode, save)
      if not okE then
	 print("DFM-InsP: settings not saved: " .. tostring(text))
	 return
      end
      fp = io.open(InsP.settings.fileBD, "w")
      if fp then
	 if icode ~= -1 then
	    print("Writing", InsP.settings.fileBD)
	    io.write(fp, text, "\n")
	 else
	    print("Test Environment - Writing", InsP.settings.fileBD)
	    io.output(fp)
	    io.write(text, "\n")
	 end
	 io.close(fp)
      end
   end
end

local function initNewer(_, tbl) --sf, tbl)

   form.setTitle("Newer Panels are available")

   form.addRow(1)
   form.addLabel({label="Press OK then go to the Panels menu",
		  width=320, font=FONT_MINI})
   form.addRow(1)
   form.addLabel({label="Delete then re-read the panel(s)",
		  width=320, font=FONT_MINI})

   for i,v in ipairs(tbl) do
      form.addRow(3)
      form.addLabel({label = tostring(i)..".", width=30})      
      form.addLabel({label = v.fn, width=120})
      form.addLabel({label = string.sub(v.ts,1,19), width=160})
   end

   form.setFocusedRow(3)

end

local function luaLogCB(idx)
   --setVariables() -- now called from loop()
   local ret, dp = 0, 2
   for _,v in ipairs(InsP.variables) do
      if idx and v.logID and v.logID == idx then
	 ret = v.value or 0
	 break
      end
   end
   return math.floor(ret * 100 +  0.5), dp
end

local function closeForm()
   -- the panel editor borrows window 1 to draw the panel it edits (prtForm);
   -- the exit key puts it back, and so does closing the form any other way
   if dispSave ~= 0 then
      InsP.settings.window1Panel = dispSave
      dispSave = 0
      lastPanel1 = 0
   end
end

local function init(icode)

   local decoded
   local mn
   local file

   -- UIDriver tests only (nil on a TX): scripts check the panel list, the
   -- windows and the sequencer with expectState "insp.settings.window1Panel",
   -- "insp.panelImages.2.instImage", "seq.1.to", "count.panels"
   if system.UIDriver then
      system.UIDriver.expose("insp", function() return InsP end)
      system.UIDriver.expose("seq", function() return stateSw end)
      system.UIDriver.expose("count", function()
	 return {panels = #InsP.panelImages, seq = #stateSw, vars = #InsP.variables} end)
   end

   local backColors = {
      {colorname="grey",        red=128, green=128, blue=128},
      {colorname="lavender",    red=230, green=230, blue=250},
      {colorname="lightgrey",   red=211, green=211, blue=211},
      {colorname="lightyellow", red=255, green=255, blue=224},
      {colorname="nightrider",  red=48,  green=48,  blue=48},
      {colorname="silver",      red=192, green=192, blue=192}
   }
   
   local widgetColors = {
      {colorname="aqua",  red=0,   green=255, blue=255},
      {colorname="black", red=0,   green=0,   blue=0},
      {colorname="blue",  red=0,   green=0,   blue=255},
      {colorname="fuscia",red=255, green=0,   blue=255},
      {colorname="gray",  red=128, green=128, blue=128},
      {colorname="green", red=0,   green=128, blue=0},
      {colorname="lime",  red=0,   green=255, blue=0},
      {colorname="maroon",red=128, green=0,   blue=0},
      {colorname="navy",  red=0,   green=0,   blue=128},
      {colorname="olive", red=128, green=128, blue=0},
      {colorname="orange",red=255, green=165, blue=0},
      {colorname="purple",red=128, green=0,   blue=128},
      {colorname="red",   red=255, green=0,   blue=0},
      {colorname="silver",red=192, green=192, blue=192},
      {colorname="teal",  red=0,   green=128, blue=128},
      {colorname="white", red=255, green=255, blue=255},
      {colorname="yellow",red=255, green=255, blue=0}
   }

   if icode == -1 then
      print("DFM-InsP: Init TESTING")
   end
   
   mn = string.gsub(system.getProperty("Model"), " ", "_")
   local fd
   if icode == -1 then
      fd = "II_"
   else
      fd = "Apps/DFM-InsP/II_"
   end
   
   local ff = prefix() .. fd .. mn .. ".jsn"

   print("DFM-InsP: readall json " .. ff)
   
   file = io.readall(ff)
   if file then
      if string.find(file, "null") then print("DFM-InsP: Warning - null in JSON") end
   end
   
   if file then
      decoded = json.decode(file)
      if not decoded then
	 decoded = {}
	 initPanels(decoded)
	 decoded.stateSw = {}
      end
      
      for i=1, #decoded.panels do
	 InsP.panels[i] = decoded.panels[i]
      end
      for i=1, #decoded.panelImages do
	 InsP.panelImages[i] = decoded.panelImages[i]
      end

      InsP.settings = decoded.settings
      if not InsP.settings then InsP.settings = {} end

      InsP.colors = decoded.colors -- see below if nil
      InsP.widgetColors = decoded.widgetColors -- see below if nil
      
      InsP.variables = decoded.variables
      if not InsP.variables then InsP.variables = {} end

      for i,v in ipairs(InsP.variables) do
	 if v.SeId then InsP.variables[i].SeId = tonumber(v.SeId) end
	 v.min, v.max, v.avg, v.sum, v.count = nil, nil, nil, nil, nil
	 if not v.avgtype then v.avgtype = 1 end
	 if not v.avgnumber then v.avgnumber = 10 end
      end
      
      if decoded.jsnVersion then
	 jsnVersion = decoded.jsnVersion
      end

      --print("DFM-InsP reading jsnVersion "..jsnVersion)

      if decoded.stateSw then
	 stateSw = decoded.stateSw
      else
	 stateSw = {}
      end
      
      for i in ipairs(InsP.panels) do
	 for _ ,v in ipairs(InsP.panels[i]) do
	    for kk,vv in pairs(v) do
	       if kk == "SeId" or kk == "rollSeId" or kk == "pitchSeId" then
		  --print(v.type,kk,vv)
		  v[kk] = tonumber(vv) -- convert back from hex
	       end
	       if kk == "minval"  then v[kk] = nil end
	       if kk == "maxval"  then v[kk] = nil end
	    end
	 end
      end
   else
      print("DFM-InsP: Did not read any jsn panel file")
      initPanels(InsP)
   end

   --print("InsP.colors", InsP.colors)
   
   if not InsP.colors then
      InsP.colors = {}
      for k,v in pairs(backColors) do
	 InsP.colors[k] = v
      end
   end

   if not InsP.widgetColors then
      InsP.widgetColors = {}
      for k,v in pairs(widgetColors) do
	 InsP.widgetColors[k] = v
      end
   end
   
   InsP.settings.fileBD = ff
   InsP.settings.writeBD = true
   
   -- older setups may have two panels on one image (the app allowed it):
   -- say so once, but leave the pilot's setup as it is
   local seenImage, dups = {}, {}
   for i, p in ipairs(InsP.panelImages) do
      local n = p.instImage
      if n and n ~= "---" then
	 if seenImage[n] then
	    dups[#dups+1] = string.format("panels %d and %d (%s)", seenImage[n], i, n)
	 else
	    seenImage[n] = i
	 end
      end
   end
   if #dups > 0 then
      print("DFM-InsP: same image on " .. table.concat(dups, ", ") ..
	       "; the sequencer and soft switches can't tell them apart")
      appMsg("2 panels, 1 image")
   end

   -- sequencer entries: a new entry's To used to be "*", which the screen
   -- shows as "+" (next panel), so make it "+". Entries left naming a
   -- panel that was deleted or given another image (before 0.95) never
   -- fire, or now leave window 1 alone; say so once, so the pilot can
   -- fix or delete them in Edit Links
   local stale = {}
   for k, s in ipairs(stateSw) do
      if s.to == "*" then s.to = "+" end
      for _, nm in ipairs({s.from, s.to}) do
	 if nm ~= "*" and nm ~= "+" and not seenImage[nm] then
	    stale[#stale+1] = string.format("entry %d: %s", k, tostring(nm))
	 end
      end
   end
   if #stale > 0 then
      print("DFM-InsP: sequencer names panels that are gone: " .. table.concat(stale, ", "))
      -- message boxes must stay short: about 26 characters fit a DS-24
      appMsg("seq. see console")
   end

   -- window 1 always starts on panel 1 (the sequencer moves it in flight);
   -- window 2 keeps the pilot's Win 2 choice, 0 = off, if it is still valid
   InsP.settings.window1Panel = 1
   local w2 = tonumber(InsP.settings.window2Panel)
   if w2 and w2 % 1 == 0.0 and w2 >= 0 and w2 <= #InsP.panels then
      InsP.settings.window2Panel = math.floor(w2) -- json gives a float
   elseif #InsP.panels > 1 then
      InsP.settings.window2Panel = 2
   else
      InsP.settings.window2Panel = 0
   end
   
   -- the panel being edited: 1 if unset or past the end (an edited or
   -- damaged file), since the menus index panelImages with it
   local sel = tonumber(InsP.settings.selectedPanel)
   if not sel or sel % 1 ~= 0.0 or sel < 1 or sel > #InsP.panels then sel = 1 end
   InsP.settings.selectedPanel = math.floor(sel)

   --print("InsP.settings.units", InsP.settings.units)
   
   if not InsP.settings.units  then
      InsP.settings.units  = {}
      for k,v in pairs(units.typeList) do
	 --print("#", k, v[1])
	 InsP.settings.units[k] = v[1]
      end
      --InsP.settings.units.temp  = units.temp[1] 
      --InsP.settings.units.dist  = units.dist[1]
      --InsP.settings.units.speed = units.speed[1]
   --else
      --for k,v in pairs(InsP.settings.units) do
	 --print("%", k, v)
      --end
   end
   
   -- Populate a table with all the panel json files
   -- in the Panels/ directory

   --local t1 = system.getTimeCounter()
   
   InsP.settings.panels = {'...'}
   local dd, fn, ext
   local newerPanels = {}

   --local pDir = "Apps/DFM-InsP/Panels"
   local path
   if icode == -1 then
      pDir = "Panels"
   else
      pDir = "Apps/DFM-InsP/Panels"
   end

   path = prefix() .. pDir
   
   if dir(path) then
      --print("dir(path) true for Panels")
      for name, _, _ in dir(path) do
	 dd, fn, ext = string.match(name, "(.-)([^/]-)%.([^/]+)$")
	 if fn and ext then
	    if string.lower(ext) == "json" then
	       ff = path .. "/" .. fn .. "." .. ext
	       file = io.readall(ff)
	       if file then
		  local dc = json.decode(file)
		  local ts = dc.timestamp
		  if ts then
		     for i in ipairs(InsP.panels) do
			if InsP.panelImages[i].instImage == fn then
			   if (ts > (InsP.panelImages[i].timestamp or "0")) and
			   (InsP.panelImages[i].alreadyWarned ~= ts) then
			      InsP.panelImages[i].alreadyWarned = ts
			      table.insert(newerPanels, {fn = fn, ts = ts})
			   end
			   break
			end
		     end
		  end
		  if not InsP.settings.panels then InsP.settings.panels = {} end
		  table.insert(InsP.settings.panels, fn)
	       end
	    end
	 end
      end
   else
      appMsg("no Panels folder")
      print("DFM-InsP: bad path to dir - "..path)      
   end

   local w1II = InsP.panelImages[InsP.settings.window1Panel].instImage
   local w1 = 0
   for i,p in ipairs(InsP.settings.panels) do
      if p == w1II then
	 w1 = i
	 break
      end
   end

   if w1 == 0 then
      --print("$", w1II, w1, InsP.settings.window1Panel)
      print("DFM-InsP: no Panels files for panel 1 (" .. tostring(w1II) .. ")")
      appMsg("no panel 1 files")
   end
   
   
   if #newerPanels > 0 then
      system.registerForm(2, 0, "Newer Panels", (function(x) return initNewer(x, newerPanels) end))
   end
   
   table.sort(InsP.settings.panels)

   -- Populate a table with all the background image files
   -- in the Backgrounds/ directory
   
   InsP.settings.backgrounds = {"..."}
   --local dd, fn, ext

   --local bDir = "Apps/DFM-InsP/Backgrounds"
   if icode == -1 then
      bDir = "Backgrounds"
   else
      bDir = "Apps/DFM-InsP/Backgrounds"
   end
   
   path = prefix() .. bDir   
   if dir(path) then
      for name, _, _ in dir(path) do
	 dd, fn, ext = string.match(name, "(.-)([^/]-)%.([^/]+)$")
	 if fn and ext then
	    if string.lower(ext) == "png" then
	       ff = path .. "/" .. fn .. "." .. ext
	       file = io.open(ff)
	       if file then
		  if not InsP.settings.backgrounds then InsP.settings.backgrounds = {} end
		  table.insert(InsP.settings.backgrounds, fn)
		  io.close(file)
	       end
	    end
	 end
      end
   else
      print("DFM-InsP: bad path to dir - "..path)      
   end
   
   table.sort(InsP.settings.backgrounds)

   local lostSw = ""
   for k, swi in pairs(InsP.settings.switchInfo) do
      local ud = system.pLoad(k)
      --print("switches", k, swi.name, ud)
      if ud then
	 --print("Switch " .. k .. " using  " .. tostring(ud))
	 switches[k] = ud
      else
	 --print("swi.name", swi.name)
	 local t = string.sub(swi.name,1,1)
	 -- we don't need userdata for controls, switches and log. switches
	 -- we do need it for more exotic controls .. mark them lost if the
	 -- userdata is missing
	 if t ~= "P" and t ~= "S" and t ~= "L" then
	    lostSw = lostSw .. " "..k
	 end
	 switches[k] = system.createSwitch(swi.name, swi.mode, swi.activeOn)
      end
      local iss = InsP.settings.switchInfo[k]
      if iss.seqIdx and iss.seqIdx <= #stateSw then
	 --print("iss.seqIdx", iss.seqIdx, stateSw, #stateSw)
	 stateSw[iss.seqIdx].switch = switches[k]
      end
   end

   if lostSw ~= "" then
      appMsg("reassign switches")
      print("Please reassign "..lostSw)
   end

   --[[
   for _,v in ipairs(InsP.panelImages) do
      if not v.auxWin then v.auxWin = 1 end
   end
   --]]

   local logstr = ""
   for k,v in ipairs(InsP.variables) do
      if v.source == "Lua" then
	 logstr = logstr .. v.name .. ", "
	 InsP.variables[k].logID = system.registerLogVariable(string.sub(v.name, 1, 14), "", luaLogCB)
	 --print("registerLog", v.name, v.source, v.luastring[1], InsP.variables[k].logID)
      end
   end

   if logstr ~= "" then
      print("DFM-InsP: registering logfile entries for " .. string.sub(logstr, 1, -3))
   end
   
   readSensors(InsP)

   system.registerForm(1, MENU_APPS, "DFM-InsP", initForm, keyForm,
		       prof.wrap("menu", prtForm), closeForm)
   system.registerTelemetry(1, "DFM-InsP-1", 4,
			    prof.wrap("window 1", function(w,h) return printForm(w,h,1) end) )
   system.registerTelemetry(2, "DFM-InsP-2 ", 4,
			    prof.wrap("window 2", function(w,h) return printForm(w,h,2) end) )   

   appStartTime = system.getTimeCounter()
   prof.begin(InsPVersion)

   LE = require 'DFM-InsP/luaEdit'

   if not LE then print("DFM-InsP: could not load lua editor") end

   local fr --dd, fn, ext, fr
   --local fDir = "Apps/DFM-InsP/Functions"
   --local fmDir = "DFM-InsP/Functions"
   if icode == -1 then
      fDir = "Functions"
      fmDir = "Functions"
   else
      fDir = "Apps/DFM-InsP/Functions"
      fmDir = "DFM-InsP/Functions"
   end

   path = prefix() .. fDir   

   lua.funcmods = {}
   local ifunc = 0
   --print("functions path", path)
   if dir(path) then
      --print("path: "..path)
      for name, _, _ in dir(path) do
	 dd, fn, ext = string.match(name, "(.-)([^/]-)%.([^/]+)$")
	 if fn and ext then
	    if string.lower(ext) == "lua" then
	       ff = path .. "/" .. fn .. "." .. ext
	       file = io.open(ff)
	       if file then
		  io.close(file)
		  ifunc = ifunc + 1
		  fr = fmDir.."/"..fn
		  lua.funcmods[ifunc] = require(fr)
	       end
	    end
	 end
      end
   else
      print("DFM-InsP: bad path to dir - "..path)
   end
   

   lua.funcext = {}
   for i, m in ipairs(lua.funcmods) do
      for k,v in pairs(m) do
	 --print("i, k, v", i, k, v)
	 table.insert(lua.funcext, {idx=i, name=k.."(", func=v})
      end
   end

   print("DFM-InsP: function modules read: " .. #lua.funcext)

   --local dd, fn, fr --,ext

   --local xDir  = "Apps/DFM-InsP/Extensions"   
   if icode == -1 then
      xDir = "Extensions"
      xmDir = "Extensions"
   else
      xDir = "Apps/DFM-InsP/Extensions"
      xmDir = "DFM-InsP/Extensions"
   end
   
   path = prefix() .. xDir

   lua.extmods = {}
   local modname = {}
   local imod = 0

   --print("extensions path", path)
   
   if dir(path) then
      for name, _, _ in dir(path) do
	 dd, fn, ext = string.match(name, "(.-)([^/]-)%.([^/]+)$")
	 if fn and ext then
	    if string.lower(ext) == "lua" then
	       ff = path .. "/" .. fn .. "." .. ext
	       file = io.open(ff)
	       if file then
		  io.close(file)
		  imod = imod + 1
		  fr = xmDir.."/"..fn
		  lua.extmods[imod] = require(fr)
		  --print("modname[imod]", fn)
		  modname[imod] = fn
	       end
	    end
	 end
      end
   else
      print("DFM-InsP: bad path to dir - "..path)      
   end
   

   lua.modext = {}
   for i, m in ipairs(lua.extmods) do
      for k,v in pairs(m) do
	 table.insert(lua.modext, {idx=i, name=modname[i].."_"..k.."()", func=v})
      end
   end

   -- Look for references to modules in all panel widgets in all panels
   -- Make sure the numeric reference is set to the correct name
   -- This is in case modules were deleted which would change numbering

   for _, panel in ipairs(InsP.panels) do
      for _, widget in ipairs(panel) do
	 if widget.modext then
	    --print(InsP.panelImages[i].instImage, widget.type, widget.modext, widget.modextName)
	    widget.modext = 0
	    for k, extt in ipairs(lua.modext) do
	       if widget.modextName == extt.name then
		  widget.modext = k
		  break
	       end
	    end
	    if widget.modext == 0 then
	       widget.modextName = nil
	       widget.modext = nil
	    end
	 end
      end
   end
   
   print(string.format("DFM-InsP: %d extension modules read with %d functions",
		       #lua.extmods, #lua.modext))

   print("DFM-InsP: version " .. InsPVersion)

   --Read Config.jsn to see what size images were loaded from Jeti Studio
   --[[
   fn = prefix()..pDir.."/Config.jsn"
   file = io.readall(fn)
   if file then
      Screen = json.decode(file)
      --print("decoded Config.jsn")
   else
      print("no Config.jsn")
   end
   --]]

   Screen.legacy_width_px = 320
   Screen.legacy_height_px = 160
   Screen.dcds24ii_width_px = 458
   Screen.dcds24ii_height_px = 343
   Screen.dcds24ii = (string.find(select(1, system.getDeviceType()), "24 II"))

   if not Screen.dcds24ii then
      Screen.image_width_px = Screen.legacy_width_px
      Screen.image_height_px = Screen.legacy_height_px
   else
      Screen.image_width_px = Screen.dcds24ii_width_px
      Screen.image_height_px = Screen.dcds24ii_height_px      
   end
   
   --If Config.jsn not available, assume legacy screen otherwise it comes from the file
   --[[
   if not file then
      Screen.image_width_px = Screen.legacy_width_px
      Screen.image_height_px = Screen.legacy_height_px
   end

   if (not Screen.dcds24ii) and (Screen.image_width_px ~= Screen.legacy_width_px) then
      print(appName .. ": Incompatible maps loaded for this TX", 10)
      --system.messageBox(appInfo.Name.. ": Incompatible maps")
      form.question("Incompatible maps", appName, "Error", 0, true, 0)
   end

   Screen.NativeDraw = false
   if Screen.dcds24ii and Screen.image_width_px == Screen.dcds24ii_width_px then
      system.setProperty("NativeDraw", 1)
      if system.getProperty("NativeDraw") ~= 1 then
	 print(appName .. ": Cannot enter Native Draw")
	 appMsg("no Native Draw")	 
      else
	 print(appName .. ": DC/DS 24 Native Draw Mode")
	 Screen.NativeDraw = true
      end
   end

   if Screen.dcds24ii and Screen.image_width_px == Screen.legacy_width_px then
      form.question("Low-res Panels Images", appName, "Warning", 3000, true, 0)
      print(appName .. ": Load new Panels for full screen")	 
   end
   

   print(string.format(appName .. ": using %d x %d px panels",
		       Screen.image_width_px, Screen.image_height_px))
   --]]
end

local extaddr = {addret=addret, panelChanged=panelChanged, newpanel=newpanel}

-- The TX Applications list shows about 6 characters of version, so it
-- gets the date and letter; release is the full version, which
-- build/script.lua uses for App.json, the zip name and the app store
return {init=init, loop=prof.wrap("loop", loop), author="DFM", version=InsPVersion:sub(-5), release=InsPVersion, name="DFM-InsP",
	destroy=destroy, extaddr=extaddr}
