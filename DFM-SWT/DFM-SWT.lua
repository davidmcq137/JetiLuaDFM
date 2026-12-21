--[[

   DFM-SWT.lua

   Requested by H. Curzon. Counts presses on momentary switch. Can
   announce a telemetry value or pulse a virtual function for
   sequences of counted short presses or one long press.

   Can count from 1..maxPressCount short presses, and one long
   press. Assign one telem value or one virtual function to each of
   the short press counts or the long press to announce that telemetry
   value or pulse that function from -1 to 1 to -1 in 100ms.

   Virtual function is SL1 .. SLN for N short pulses, and SLL for the
   long pulse. After setting up in the DFM-SWT menu, look in the TX
   menu for single voice announcements. Create a new line with "+",
   then when you assign the switch look for the SL* names on the User
   Applications sub-menu.

   Value t1 controls time limit for sequential pulses being part of same
   count, t2 controls time to wait to define end of pulse train.
 
   ---------------------------------------------------------
   Released under MIT-license by DFM 2020
   ---------------------------------------------------------
   
   Version 0.1 - Sept 2020
   Version 0.2 - Sept 2020
   Version 0.3 - Oct  2020
   Version 0.4 - Apr  2022
   Version 0.5 - Nov  2024 -- added time of day
   Version 0.7 - Nov  2026 -- long press when the clock starts negative
   Version 0.8 - Dec  2026 -- choices found by name/sensor ID, not list
                              position; no "zero" for a missing value;
                              controls keep their numbers

   Created and tested on DC/DS-24 emulator, tested on DS-24 TX

   TO DO: some telem names (e.g. "Rel. Alt" "Abs. Alt" from MVARIO)
   have embedded spaces and dots. I am replacing the spaces with "_"
   but not doing anything with the dots and this is likely an issue
   with some systems e.g. it makes filenames like Rel._Alt.wav .. so
   need to deal with the dots somehow. Probably can just remove them?

   See pressAction():

   fn = "/Apps/DFM-SWT/"..locale .."/"..string.gsub(teleSeLs[pC], " ", "_")..".wav"

--]]

-- Apps whose values can be announced. Each one publishes a global table
-- {label = {...}, value = {...}, unit = {...}, dp = {...}} (declareGlobal on
-- 6.05+, see DFM-GRat). The names are the ones in the menu and in saved
-- settings ("App.DFM-GRat.GlideRatio"); add a line here for a new app
--luacheck: globals DFM_GRat DFM_Watt
local SHARED_APPS = {"DFM-GRat", "DFM-Watt"}
local function sharedTable(name)
   local t
   if name == "DFM-GRat" then t = DFM_GRat
   elseif name == "DFM-Watt" then t = DFM_Watt end
   if type(t) == "table" and type(t.label) == "table" then return t end
end

local appName = "Short/Long Switch"
local SWTVersion= 0.8
local currSwitchState
local lastSwitchState
local switch
local t1, t2
local emFlag
local ctrlOffTime = {}
local vCtrl = {}

local teleSe
local teleSeId
local teleSePa
local teleSeUn
local teleSeUd
local teleSeLs
local teleSeLa
local teleSeDp

-- unit tables in same order as Jeti UnitIDX parameter in model file

local lengthUnit = {"m", "km", "ft.", "yd.", "mi."}
local lengthMult = {1.0, 0.001, 3.2808, 1.0936, 0.0006214}
local speedUnit  = {"m/s", "km/h", "ft/s", "mph", "kt."}
local speedMult  = {1.0, 3.6, 3.2800, 2.2369, 1.9438}

-- display unit per telemetry sensor from the model file, see scanModel
local UnIDX = {}
-- (IDs are signed 32-bit integers, as JETI Lua's integers are: the model
-- file writes some receiver IDs below 0, so the patterns allow a "-")
local function modelUnitKey(id, param)
   return string.format("%d:%d", id, param)
end

local maxPressCount = 3
local locale

local sensorLalist = { "...", "<Function>"}
local sensorLslist = { "...", "<F>"}
local sensorIdlist = { "...", 0}
local sensorPalist = { "...", 0}
local sensorUnlist = { "...", ""}
local sensorDplist = { "...", 0}

local addAppValues   -- below; the menu calls it to pick up apps that started later

local txTelem = {"txVoltage", "txBattPercent", "txCurrent", "txCapacity",
		 "rx1Percent", "rx1Voltage", "rx2Percent", "rx2Voltage",
		 "rxBVoltage", "rxBPercent", "photoValue", "txClock"}

local txTelemUn = {"V", "%", "mA", "mAh",
		   "%", "V", "%", "V",
		   "V", "%", "", ""}

local txTelemDp = {2, 0, 0, 0,
		   0, 2, 0, 2,
		   2, 0, 0, -1}

local txTRSSI = {"rx1A1", "rx1A2", "rx2A1",
		 "rx2A2", "rxBA1", "rxBA2"}

local txTRSSIUn = {"", "", "",
		   "", "", ""}

local txTRSSIDp = {0,0,0,
		   0,0,0}

		      
local maxTele
local maxRSSITele

local startUp = true
local pressCount = 0
local lastUpTime   -- time of the last press or short release; nil = none

local function appMsg(s)
   system.messageBox("SWT: " .. s)
end

-- "1".."3" for the short presses, "L" for the long press
local function pressName(i)
   if i <= maxPressCount then return tostring(i) else return "L" end
end

-- What press i is set to: "func", "sensor", "sys", "rssi", "app", or nil
-- for nothing. Taken from the saved sensor ID and name, not from teleSe:
-- teleSe is a position in sensorLalist, and the positions move when the
-- model gets a sensor or a receiver more or less, or an app stops
local function kindOf(i)
   local s = teleSe[i]
   if s == 2 then return "func" end
   if not s or s < 3 then return nil end
   if teleSeId[i] and teleSeId[i] ~= 0 then return "sensor" end
   local la = teleSeLa[i] or ""
   if string.sub(la, 1, 4) == "SYS." then return "sys" end
   if string.sub(la, 1, 5) == "RSSI." then return "rssi" end
   if string.sub(la, 1, 4) == "App." then return "app" end
end

-- Where press i's choice is in sensorLalist now; 1 ("...") if it is not
-- in the list this time (the setting itself is kept)
local function listIndex(i)
   local kind = kindOf(i)
   if kind == "func" then return 2 end
   if not kind then return 1 end
   if kind == "sensor" then
      for j = 3, maxTele do
	 if sensorIdlist[j] == teleSeId[i] and sensorPalist[j] == teleSePa[i] then
	    return j
	 end
      end
   else
      for j = maxTele + 1, #sensorLalist do
	 if sensorLalist[j] == teleSeLa[i] then return j end
      end
   end
   print("DFM-SWT: press " .. pressName(i) .. " choice not found: " .. tostring(teleSeLa[i]))
   return 1
end

local function ctrlUsed(k)
   for j = 1, maxPressCount + 1 do
      if vCtrl[j] == k then return true end
   end
   return false
end

-- Register control k for press i (vCtrl[i] must be 0). True if it worked
local function tryControl(i, k)
   if not k or k < 1 or k > 10 or ctrlUsed(k) then return false end
   local ss = pressName(i)
   local ic = system.registerControl(k, "Press " .. ss, "SL" .. ss)
   if not ic then return false end
   vCtrl[i] = ic
   system.setControl(ic, -1, 0)
   ctrlOffTime[i] = nil
   print("DFM-SWT: control SL" .. ss .. " is control " .. ic)
   return true
end

-- Register the first free control for press i; vCtrl[i] = 0 if none is free
local function newControl(i)
   for k = 1, 10 do
      if tryControl(i, k) then return true end
   end
   vCtrl[i] = 0
   appMsg("no free control")
   print("DFM-SWT: cannot register a control for SL" .. pressName(i))
   return false
end

local function switchChanged(value)
   switch = value
   system.pSave("switch", switch)
end

local function unitChanged(value, idx)
   teleSeUd[idx] = value
   system.pSave("teleSeUd", teleSeUd)
end

local function dpChanged(value, idx)
   teleSeDp[idx] = value
   system.pSave("teleSeDp", teleSeDp)
end

local function unassignTele(idx)
   teleSe[idx] = 0
   teleSeId[idx] = 0
   teleSePa[idx] = 0
   teleSeLa[idx] = ""
   teleSeLs[idx] = ""
   teleSeUn[idx] = ""
   teleSeDp[idx] = 0
end

local function teleChanged(value, idx)

   if type(value) ~= "number" then
      print("DFM-SWT - teleChanged - value not number type", type(value))
      return
   end

   if value > 2 then -- a telem sensor
      --print("teleChanged value, idx", value, idx)
      teleSe[idx] = value
      teleSeId[idx] = sensorIdlist[value]
      teleSePa[idx] = sensorPalist[value]
      teleSeUn[idx] = sensorUnlist[value]
      teleSeUd[idx] = 1 -- native units
      teleSeLs[idx] = sensorLslist[value]
      teleSeLa[idx] = sensorLalist[value]      
      teleSeDp[idx] = sensorDplist[value]

      if vCtrl[idx] and vCtrl[idx] ~= 0 then
	 system.unregisterControl(vCtrl[idx])
	 vCtrl[idx] = 0
      end


      -- Jeti uses the parameter UnitIDX in the model file to record non-native units.
      -- A value of 0 indicates native units, which is the first entry in our unit
      -- tables (lengtUnit and speedUnit) hence the 1 + ...
      -- if UnIDX is nil (should not be) be defensive and use native units ( .. or 0)

      -- only telemetry sensors have a UnitIDX; SYS, RSSI and app values
      -- are in their own units
      if value <= maxTele then
	 teleSeUd[idx] = 1 + (UnIDX[modelUnitKey(teleSeId[idx], teleSePa[idx])] or 0)
      else
	 teleSeUd[idx] = 1
      end

   elseif value == 2 then -- <function>
      unassignTele(idx)
      teleSe[idx] = value
      -- a press that already has its control keeps it
      if not vCtrl[idx] or vCtrl[idx] == 0 then
	 vCtrl[idx] = 0
	 newControl(idx)
      end

   elseif value == 1 then -- "..." unassign
      unassignTele(idx)
      if vCtrl[idx] and vCtrl[idx] ~= 0 then
	 system.unregisterControl(vCtrl[idx])
	 --print("DFM-SWT: unregister", idx, vCtrl[idx])
	 vCtrl[idx] = 0
      end
   end

   --print("pSave - teleSe")
   --for k,v in ipairs(teleSe) do
   --   print(k,v, teleSeLa[k])
   --end
   
   system.pSave("teleSe", teleSe)
   system.pSave("teleSeId", teleSeId)
   system.pSave("teleSePa", teleSePa)
   system.pSave("teleSeUn", teleSeUn)
   system.pSave("teleSeUd", teleSeUd)
   system.pSave("teleSeDp", teleSeDp)
   system.pSave("teleSeLa", teleSeLa)
   system.pSave("teleSeLs", teleSeLs)
   system.pSave("vCtrl", vCtrl)

   form.reinit(1)
   
end

local function initForm(subform)

   local lab
   local idef
   
   if subform == 1 then

      addAppValues()
      form.setTitle(appName..": Main")
      form.addRow(4)

      form.addLabel({label="Switch", width=220})
      form.addInputbox(switch, true, switchChanged)

      for i = 1, maxPressCount + 1, 1 do
	 local ss = pressName(i)
	 if teleSe[i] == 2  then
	    lab = ss .. " Press - Func SL" .. ss
	 else
	    lab = ss .. " Press - Sensor"
	 end
	 form.addRow(2)
	 idef = listIndex(i)
	 form.addLabel({label=lab, width=155})
	 form.addSelectbox(sensorLalist, idef, true,
			   (function(x) return teleChanged(x, i) end) , {alignRight=true})
      end

      form.addLink((function() form.reinit(2) end), {label = "Units >>", width=140})
      form.addRow(2)
      
      form.addLink((function() form.reinit(3) end), {label = "Decimals >>", width=140})
      form.addRow(2)

      form.addRow(1)
      form.addLabel({label="DFM-SWT.lua Version "..SWTVersion.." ",
		     font=FONT_MINI, alignRight=true})
   elseif subform == 2 then

      form.setTitle(appName..": Units")
      for i = 1, maxPressCount + 1, 1 do
	 form.addRow(2)
	 if teleSe[i] == 2  then
	    lab = "Function SL" .. pressName(i)
	 elseif teleSe[i] > 2 then
	    lab = teleSeLa[i]
	 else
	    lab = pressName(i) .. " Press Units"
	 end

	 form.addLabel({label=lab, width=220}) -- was 155
	 local isSensor = (kindOf(i) == "sensor")
	 if isSensor and teleSeUn[i] == "m" then
	    form.addSelectbox(lengthUnit, teleSeUd[i], true,
			      (function(x) return unitChanged(x, i) end) )
	 elseif isSensor and teleSeUn[i] == "m/s" then
	    form.addSelectbox(speedUnit, teleSeUd[i], true,
			      (function(x) return unitChanged(x, i) end) )
	 else -- display but cannot change (SYS, RSSI, app values, other units)
	    form.addSelectbox({teleSeUn[i]}, 1, true)
	 end
	 
      end
      
      form.addRow(2)
      form.addLink((function() form.reinit(1) end),
	 {label = "Back to main menu",font=FONT_BOLD})

   elseif subform == 3 then

      form.setTitle(appName..": Decimals")

      for i = 1, maxPressCount + 1, 1 do
	 form.addRow(2)
	 if teleSe[i] == 2 then
	    lab = "Function SL" .. pressName(i)
	 elseif kindOf(i) == "sys" and teleSeLs[i] == "txClock" then
	    lab = "txClock: say seconds"
	 elseif teleSe[i] > 2 then
	    lab = teleSeLa[i]
	 else
	    lab = pressName(i) .. " Press Decimals"
	 end
	 form.addLabel({label=lab, width=220}) -- was 155
	 if kindOf(i) == "sys" and teleSeLs[i] == "txClock" then
	    -- the clock has no decimals: this setting says "seconds too"
	    -- (saved as 0/1; 0.7's default -1 reads as No)
	    form.addSelectbox({"No", "Yes"}, ((teleSeDp[i] or 0) > 0) and 2 or 1, true,
			      (function(x) return dpChanged(x - 1, i) end) )
	 elseif teleSeDp and teleSeDp[i] and teleSe[i] > 2 then
	    form.addIntbox(math.max(0, teleSeDp[i]), 0, 2, 0, 0, 1,
			   (function(x) return dpChanged(x, i) end) )
	 end
      end
      
      form.addRow(2)
      form.addLink((function() form.reinit(1) end),
	 {label = "Back to main menu",font=FONT_BOLD})
   end

end

local dev = ""
local function readSensors()
   local sensors = system.getSensors()
   for _, sensor in ipairs(sensors) do
      if (sensor.label ~= "") then
	 if sensor.param == 0 then
	    dev = sensor.label
	 else
	    table.insert(sensorLalist, dev.."."..sensor.label)
	    table.insert(sensorLslist, sensor.label)	    
	    table.insert(sensorIdlist, sensor.id)
	    table.insert(sensorPalist, sensor.param)
	    table.insert(sensorUnlist, sensor.unit)
	    table.insert(sensorDplist, sensor.decimals)
	    --print("label, units", sensor.label, sensor.unit)
	 end
      end
   end
end

-- sv, su: the value and unit the sensor reports on this read. JETI asks
-- for SI units, but some third-party sensors can be set to report ft,
-- km/h etc. themselves: so convert only when the sensor reports m or m/s
-- right now, never by the unit saved when the sensor was chosen (that
-- would convert a second time if the sensor's setting changed since)
local function convertUnits(pC, sv, su)

   local rv, ru
   local ud = teleSeUd[pC] or 1

   if su == "m" and lengthMult[ud] then
      rv = sv * lengthMult[ud]
      ru = lengthUnit[ud]
   elseif su == "m/s" and speedMult[ud] then
      rv = sv * speedMult[ud]
      ru = speedUnit[ud]
   else
      rv = sv
      ru = su
   end

   return rv, ru
end

-- DFM-SWT/<locale>/<name>.wav, or the English one when the locale has
-- no such file (de/ has only some names; fr, it, cz have no folder).
-- Each answer is kept, so the card is checked once per name
local voiceCache = {}
local function voiceFile(name)
   local fn = voiceCache[name]
   if fn then return fn end
   fn = "/Apps/DFM-SWT/" .. locale .. "/" .. name .. ".wav"
   if locale ~= "en" then
      -- io paths have no leading "/" in the emulator (as for the model
      -- file in init); playFile takes "/Apps/..." on both
      local f = io.open(emFlag and string.sub(fn, 2) or fn, "r")
      if f then
	 io.close(f)
      else
	 fn = "/Apps/DFM-SWT/en/" .. name .. ".wav"
      end
   end
   voiceCache[name] = fn
   return fn
end

local function playClock(dt, withSeconds)
   if dt.hour > 0 then
      system.playNumber(dt.hour, 0)
   else
      system.playFile(voiceFile("txClock00"), AUDIO_QUEUE)
   end
   if dt.min == 0 then
      system.playFile(voiceFile("hundred"), AUDIO_QUEUE)
   elseif dt.min > 9 then
      system.playNumber(dt.min, 0)
   else
      system.playFile(voiceFile("txClock0" .. dt.min), AUDIO_QUEUE)
   end
   if withSeconds then
      if dt.sec > 9 then
	 system.playNumber(dt.sec, 0)
      else
	 system.playFile(voiceFile("txClock0" .. dt.sec), AUDIO_QUEUE)
      end
   end
end

local function pressAction(pC)

   local kind = kindOf(pC)
   local value, unit, dp

   if kind == "func" then
      if vCtrl[pC] and vCtrl[pC] > 0 then
	 system.setControl(vCtrl[pC], 1, 0)
	 ctrlOffTime[pC] = system.getTimeCounter() + 100
      else
	 print("DFM-SWT: press " .. pressName(pC) .. " has no control")
      end
      return
   elseif kind == "sensor" then
      local sensor = system.getSensorByID(teleSeId[pC], teleSePa[pC])
      if sensor and sensor.valid then
	 value, unit = convertUnits(pC, sensor.value, sensor.unit)
      end
      dp = teleSeDp[pC]
   elseif kind == "sys" then
      if teleSeLs[pC] == "txClock" then
	 -- the Decimals setting > 0 means "say the seconds too"
	 playClock(system.getDateTime(), (teleSeDp[pC] or 0) > 0)
	 return
      end
      value = system.getTxTelemetry()[teleSeLs[pC]]
      unit = teleSeUn[pC]
      dp   = teleSeDp[pC]
   elseif kind == "rssi" then
      -- by name: the menu leaves out the receivers the model doesn't have,
      -- but the RSSI table always has all six in txTRSSI's order
      local rssi = system.getTxTelemetry().RSSI
      for k, v in ipairs(txTRSSI) do
	 if v == teleSeLs[pC] then
	    value = rssi and rssi[k]
	    break
	 end
      end
      unit = teleSeUn[pC]
      dp   = teleSeDp[pC]
   elseif kind == "app" then
      local appname = string.match(teleSeLs[pC] or "", "(.-)%.")
      local senname = string.match(teleSeLs[pC] or "", "%.(.*)")
      local t = sharedTable(appname)
      if t then
	 for k, v in ipairs(t.label) do
	    if v == senname then
	       value, unit, dp = t.value[k], t.unit[k], t.dp[k]
	       break
	    end
	 end
      else
	 print("DFM-SWT: " .. tostring(appname) .. " isn't sharing values (not running?)")
      end
   else
      print("DFM-SWT: Nothing set on pressAction - pC = ", pC)
      return
   end

   local fn = voiceFile((string.gsub(teleSeLs[pC], " ", "_")))
   if emFlag then print("Filename: " .. fn) end
   system.playFile(fn, AUDIO_QUEUE)
   -- no value (sensor lost, app not running): the name only, never "zero"
   if type(value) == "number" then
      system.playNumber(value, dp or 0, unit) -- dp must not be nil, unit can be
   else
      print("DFM-SWT: no value for " .. tostring(teleSeLa[pC]))
   end

end

local function loop()

   local now = system.getTimeCounter()

   -- control pulses end after 100 ms (nil = no pulse running: the clock
   -- can be negative or zero, so 0 can't mean "not set")
   for i=1, maxPressCount+1 do
      if ctrlOffTime[i] and now > ctrlOffTime[i] then
	 system.setControl(vCtrl[i], -1, 0)
	 ctrlOffTime[i] = nil
      end
   end
   
   if not switch then return end

   -- pressed = above the middle: not only exactly 1, so a switch with a
   -- reduced travel, a proportional control or a 3-position switch
   -- (middle = released) work too
   local v = system.getInputsVal(switch)
   currSwitchState = (type(v) == "number" and v > 0)

   if lastUpTime and now - lastUpTime > t2 then -- N presses done
      if pressCount > 0 then
	 if emFlag then print("DFM-SWT <en>: pressCount:", pressCount) end
	 if pressCount <= maxPressCount then
	    pressAction(pressCount)
	 end
      end
      lastUpTime = nil
      pressCount = 0
   end
   
   if currSwitchState ~= lastSwitchState then
      if currSwitchState then -- pressed
	 startUp = false
	 lastUpTime = now
      else -- released
	 -- lastUpTime nil = no press since the last reset: a long press
	 if lastUpTime and now - lastUpTime < t1 then
	    pressCount = pressCount + 1
	    lastUpTime = now
	 else
	    if not startUp then
	       if emFlag then print("DFM-SWT <en>: Long press") end
	       pressAction(maxPressCount + 1)
	    end
	    lastUpTime = nil
	    pressCount = 0
	 end
      end
      lastSwitchState = currSwitchState
   end
end

-- (re)list the shared app values after the RSSI entries
addAppValues = function()
   if not maxRSSITele then return end
   for _, l in ipairs({sensorLalist, sensorLslist, sensorIdlist, sensorPalist,
		       sensorUnlist, sensorDplist}) do
      for i = #l, maxRSSITele + 1, -1 do l[i] = nil end
   end
   for _, name in ipairs(SHARED_APPS) do
      local t = sharedTable(name)
      if t then
	 for i, lab in ipairs(t.label) do
	    table.insert(sensorLalist, "App." .. name .. "." .. lab)
	    table.insert(sensorLslist, name .. "." .. lab)
	    table.insert(sensorIdlist, 0)
	    table.insert(sensorPalist, 0)
	    table.insert(sensorUnlist, t.unit[i])
	    table.insert(sensorDplist, t.dp[i])
	 end
      end
   end
end

-- From the model file's text: each telemetry sensor's display unit
-- (UnitIDX, 0 = native) keyed "ID:Param", and the three receiver IDs.
-- Found with string patterns instead of json.decode: a 56 KB model file
-- decodes to a ~263 KB table, a big peak on a DS-16, and only these few
-- values are needed. It depends on JETI's layout (flat {"Type":"Telem-Dx",
-- ...} entries), as reading the decoded table did; a value not found
-- means native units / the receiver offered in the menu
local function scanModel(text)
   local units, rx = {}, {}
   for _, k in ipairs({"Receiver-ID1", "Receiver-ID2", "Rx-ID900"}) do
      rx[k] = tonumber(string.match(text, '"' .. string.gsub(k, "%-", "%%-") .. '"%s*:%s*(%-?%d+)'))
   end
   for e in string.gmatch(text, '{%s*"Type"%s*:%s*"Telem%-Dx"[^{}]*}') do
      local id = tonumber(string.match(e, '"ID"%s*:%s*(%-?%d+)'))
      local pa = tonumber(string.match(e, '"Param"%s*:%s*(%d+)'))
      local ui = tonumber(string.match(e, '"UnitIDX"%s*:%s*(%d+)'))
      if id and pa and pa > 0 and ui then
	 units[modelUnitKey(id, pa)] = ui
      end
   end
   return units, rx
end

local function init()

   local mf 

   local addSensor
   
   
   emFlag = (select(2,system.getDeviceType()) == 1)

   switch   = system.pLoad("switch")
   t1       = system.pLoad("t1",      300)
   t2       = system.pLoad("t2",      600)   
   teleSe   = system.pLoad("teleSe",   {})
   teleSeId = system.pLoad("teleSeId", {})
   teleSePa = system.pLoad("teleSePa", {})
   teleSeUn = system.pLoad("teleSeUn", {})
   teleSeUd = system.pLoad("teleSeUd", {})   
   teleSeLs = system.pLoad("teleSeLs", {})
   teleSeLa = system.pLoad("teleSeLa", {})
   teleSeDp = system.pLoad("teleSeDp", {})         
   vCtrl    = system.pLoad("vCtrl",    {})

   --print("pLoad: - teleSe")
   --for k,v in ipairs(teleSe) do
   --   print(k,v, teleSeLa[k])
   --end
   
   --[[
   system.pSave("teleSe", teleSe)
   system.pSave("teleSeId", teleSeId)
   system.pSave("teleSePa", teleSePa)
   system.pSave("teleSeUn", teleSeUn)
   system.pSave("teleSeUd", teleSeUd)
   system.pSave("teleSeDp", teleSeDp)
   system.pSave("teleSeLa", teleSeLa)
   system.pSave("teleSeLs", teleSeLs)
   system.pSave("vCtrl", vCtrl)
   --]]
   
   --make sure no nil entries in tables .. will cause problems on save/restore

   for i=1, maxPressCount + 1, 1 do
      if not teleSe[i] then
	 teleSe[i] = 0
      end
      if not teleSeId[i] then
	 teleSeId[i] = 0
      end
      if not teleSePa[i] then
	 teleSePa[i] = 0
      end
      if not teleSeUn[i] then
	 teleSeUn[i] = ""
      end
      if not teleSeUd[i] then
	 teleSeUd[i] = 1
      end      
      if not teleSeLs[i] then
	 teleSeLs[i] = ""
      end
      if not teleSeLa[i] then
	 teleSeLa[i] = ""
      end
      if not teleSeDp[i] then
	 teleSeDp[i] = 0
      end      
      if not vCtrl[i] then
	 vCtrl[i] = 0
      end
   end

   -- Register the controls again. The TX's voice and switch assignments
   -- point at a control's number, so each <Function> press first gets the
   -- number it had last time (the saved vCtrl), then any free one. The
   -- presses are the ones set to <Function> (teleSe), not the non-zero
   -- vCtrl entries: a press whose control failed last time tries again
   
   local kCtrl = {}
   for i = 1, maxPressCount + 1 do
      kCtrl[i] = vCtrl[i]
      vCtrl[i] = 0
   end
   for i = 1, maxPressCount + 1 do
      if teleSe[i] == 2 then tryControl(i, kCtrl[i]) end
   end
   for i = 1, maxPressCount + 1 do
      if teleSe[i] == 2 and vCtrl[i] == 0 then newControl(i) end
   end
         

   
   system.registerForm(1, MENU_APPS, appName, initForm)

   locale = system.getLocale()
   
   if emFlag then
      mf =  "Model/" .. system.getProperty("ModelFile")
   else
      mf = "/Model/" .. system.getProperty("ModelFile")
   end
   
   print("DFM-SWT: Reading ModelFile:", mf)

   -- the display units and receivers from the model file (scanModel). A
   -- file that can't be read leaves native units and every receiver
   -- offered in the menu
   
   local glob = {}
   local ff = io.readall(mf)
   if ff then
      UnIDX, glob = scanModel(ff)
      ff = nil
   else
      print("DFM-SWT: cannot read the model file " .. mf)
   end
   
   readSensors()

   maxTele = #sensorLalist

   -- TEST
   --glob["Receiver-ID1"] = 137
   
   for k,v in ipairs(txTelem) do
      addSensor = false
      if     string.find(v, "rx1") and glob["Receiver-ID1"] ~= 0 then
	 addSensor = true
      elseif string.find(v, "rx2") and glob["Receiver-ID2"] ~= 0 then
	 addSensor = true
      elseif string.find(v, "rxB") and glob["Rx-ID900"]     ~= 0 then
	 addSensor = true
      elseif not string.find(v, "rx") then
	 addSensor = true
      end
      if addSensor then
	 table.insert(sensorLalist, "SYS."..v)
	 table.insert(sensorLslist, v)
	 table.insert(sensorUnlist, txTelemUn[k])
	 table.insert(sensorDplist, txTelemDp[k])
	 table.insert(sensorIdlist, 0)
	 table.insert(sensorPalist, 0)
      end
   end


   for k,v in ipairs(txTRSSI) do
      addSensor = false
      if     string.find(v, "rx1") and glob["Receiver-ID1"] ~= 0 then
	 addSensor = true
      elseif string.find(v, "rx2") and glob["Receiver-ID2"] ~= 0 then
	 addSensor = true
      elseif string.find(v, "rxB") and glob["Rx-ID900"]     ~= 0 then
	 addSensor = true
      elseif not string.find(v, "rx") then
	 addSensor = true
      end
      if addSensor then
	 table.insert(sensorLalist, "RSSI."..v)
	 table.insert(sensorLslist, v)
	 table.insert(sensorUnlist, txTRSSIUn[k])
	 table.insert(sensorDplist, txTRSSIDp[k])
	 table.insert(sensorIdlist, 0)
	 table.insert(sensorPalist, 0)
      end
   end

   maxRSSITele = #sensorLalist

   addAppValues()
end

return {init=init, loop=loop, author="DFM", version=tostring(SWTVersion),
	name=appName}
