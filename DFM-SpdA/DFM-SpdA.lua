--[[
    ---------------------------------------------------------
    SpdAnnouncer makes voice announcement of speed with
    variable intevals when model goes faster or slower
    with continuous ann on final approach (below Vref)
    and stall warning at Vs0

    Originally adapted/derived from RCT's AltA

    ---------------------------------------------------------
    Released under MIT-license by DFM 2018, 2019
    ---------------------------------------------------------

    Version 1.7 - May 14, 2019
      Added "airspeed alive" announcement when above Vref/2 for first time
      Added read of model jsn file to get airspeed cal without using menu
      Announces cal factor if not 100% to infom pilot (note Jeti MSPEED Velicity
      reading seems to require 90% cal factor .. it reads high compared to all
      other pitot systems)

    Version 1.8 - May 29, 2019

       Added max time between callouts as settable paramater

    Version 2.3 - Dec 21, 2026 (code review, see CHANGELOG.md)

       Speed converted by the sensor's own unit on each read; "ft/s";
       warnings re-arm only past a hysteresis band; switches read as
       on above 0.5; model file read protected; sensor menu entry
       found by ID; telemetry window shows "---" without a reading

    Note: For calibration purposes, pitot speed in mph is 45.504 * sqrt(P) where P
    is measured in inches of water

--]]

collectgarbage()

--------------------------------------------------------------------------------

-- Locals for application

local spdSwitch
local contSwitch
local spdSe
local spdSeId
local spdSePa
local maxSpd, VrefSpd, VrefCall, annMaxTime
local Vs0Spd
local spdInter
local unitsIdx
local unitsList={"mph", "km/h", "kt.", "m/s", "ft/s"}
local unitsMult={2.23694, 3.6, 1.94384, 1.0, 3.28084}
local shortAnn, shortAnnIndex

-- factor from each unit a sensor may report to m/s. A sensor reporting
-- any other unit is taken as already in the units chosen in the menu
local toMps = {["m/s"]=1.0, ["km/h"]=1/3.6, ["kmh"]=1/3.6, ["mph"]=1/2.23694,
   ["kt."]=1/1.94384, ["kt"]=1/1.94384, ["ft/s"]=1/3.28084, ["ft./s"]=1/3.28084}

local ovrSpd = false
local aboveVref = false
local aboveVref_ever = false
local stall_warn=false
local airspeedAlive = false
local nextAnnTC = 0
local lastAnnTC -- nil until the first one (the clock can start negative)
local lastAnnSpd = 0
local calSpd -- nil when there is no current reading
local sgTC
local sgTC0
local airspeedCal
local SpdAnnVersion

local sensorLalist = { "..." }
local sensorIdlist = { "..." }
local sensorPalist = { "..." }

local DEBUG = false
--------------------------------------------------------------------------------

-- Read available sensors for user to select, and find the saved one in
-- the list by its ID and param (its position changes when sensors are
-- added or removed)

local function readSensors()
   local sensors = system.getSensors()
   for _, sensor in ipairs(sensors) do
      if (sensor.label ~= "") then
	 table.insert(sensorLalist, sensor.label)
	 table.insert(sensorIdlist, sensor.id)
	 table.insert(sensorPalist, sensor.param)
      end
   end
   spdSe = 1
   if spdSeId ~= 0 then
      for i = 2, #sensorIdlist do
	 if sensorIdlist[i] == spdSeId and sensorPalist[i] == spdSePa then
	    spdSe = i
	    break
	 end
      end
   end
end

----------------------------------------------------------------------

-- Actions when settings changed

local function spdSwitchChanged(value)
   spdSwitch = value
   system.pSave("spdSwitch", spdSwitch)
end

local function contSwitchChanged(value)
   contSwitch = value
   system.pSave("contSwitch", contSwitch)
end

local function spdInterChanged(value)
   spdInter = value
   system.pSave("spdInter", spdInter)
end

local function VrefSpdChanged(value)
   VrefSpd = value
   system.pSave("VrefSpd", VrefSpd)
end

local function Vs0SpdChanged(value)
   Vs0Spd = value
   system.pSave("Vs0Spd", Vs0Spd)
end

local function VrefCallChanged(value)
   VrefCall = value
   system.pSave("VrefCall", VrefCall)
end

local function annMaxTimeChanged(value)
   annMaxTime = value
   system.pSave("annMaxTime", annMaxTime)
end

local function maxSpdChanged(value)
   maxSpd = value
   system.pSave("maxSpd", maxSpd)
end

local function airCalChanged(value)
   airspeedCal = value
   system.pSave("airspeedCal", value)
end

local function sensorChanged(value)
   spdSe = value
   spdSeId = sensorIdlist[spdSe]
   spdSePa = sensorPalist[spdSe]
   if (spdSeId == "...") then
      spdSeId = 0
      spdSePa = 0
   end
   system.pSave("spdSe", spdSe)
   system.pSave("spdSeId", spdSeId)
   system.pSave("spdSePa", spdSePa)
end

local function unitsIdxChanged(value)
   unitsIdx = value
   system.pSave("unitsIdx", unitsIdx)
end

local function shortAnnClicked(value)
   shortAnn = not value
   form.setValue(shortAnnIndex, shortAnn)
   system.pSave("shortAnn", tostring(shortAnn))
end

--------------------------------------------------------------------------------

-- Draw the main form (Application inteface)

local function initForm()

   form.addRow(2)
   form.addLabel({label="Speed sensor", width=180})
   form.addSelectbox(sensorLalist, spdSe, true, sensorChanged)

   form.addRow(2)
   form.addLabel({label="Enable switch", width=220})
   form.addInputbox(spdSwitch, true, spdSwitchChanged)

   form.addRow(2)
   form.addLabel({label="Continuous ann. switch", width=220})
   form.addInputbox(contSwitch, true, contSwitchChanged)

   form.addRow(2)
   form.addLabel({label="Speed change scale", width=220})
   form.addIntbox(spdInter, 1, 100, 10, 0, 1, spdInterChanged)

   form.addRow(2)
   form.addLabel({label="Reference speed (Vref)", width=220})
   form.addIntbox(VrefSpd, 1, 1000, 60, 0, 1, VrefSpdChanged)

   form.addRow(2)
   form.addLabel({label="Stall speed (Vs0)", width=220})
   form.addIntbox(Vs0Spd, 0, 1000, 45, 0, 1, Vs0SpdChanged)

   form.addRow(2)
   form.addLabel({label="Call < Vref every (s)", width=220})
   form.addIntbox(VrefCall, 1, 10, 2, 0, 1, VrefCallChanged)

   form.addRow(2)
   form.addLabel({label="Call at least every (s)", width=220})
   form.addIntbox(annMaxTime, 10, 40, 40, 0, 1, annMaxTimeChanged)

   form.addRow(2)
   form.addLabel({label="Overspeed warning", width=220})
   form.addIntbox(maxSpd, 0, 10000, 200, 0, 1, maxSpdChanged)

   form.addRow(2)
   form.addLabel({label="Airspeed calibration (%)", width=220})
   form.addIntbox(airspeedCal, 1, 200, 100, 0, 1, airCalChanged)

   form.addRow(2)
   form.addLabel({label="Speed units", width=220})
   form.addSelectbox(unitsList, unitsIdx, false, unitsIdxChanged)

   form.addRow(2)
   form.addLabel({label="Short announcement", width=270})
   shortAnnIndex = form.addCheckbox(shortAnn, shortAnnClicked)

   form.addRow(1)
   form.addLabel({label="DFM-SpdA.lua Version "..SpdAnnVersion.." ", font=FONT_MINI, alignRight=true})
end

--------------------------------------------------------------------------------

-- hysteresis band for re-arming the overspeed and stall warnings: 5% of
-- the threshold, at least 2 (in the chosen units), so a noisy speed
-- sitting at the threshold doesn't repeat the warning

local function band(thr)
   return math.max(2, 0.05 * thr)
end

-- a switch or proportional control counts as on above half travel

local function isOn(v)
   return v ~= nil and v > 0.5
end

local function loop()

   local spd
   local deltaSA
   local sensor
   local round_spd
   local sss, uuu
   local factor

   calSpd = nil -- "---" in the telemetry window unless read below

   if (spdSeId ~= 0) then
      sensor = system.getSensorByID(spdSeId, spdSePa)
   else
      return
   end

   if not (sensor and sensor.valid) then return end

   -- convert by the unit the sensor reports now (JETI sensors report
   -- m/s, some third-party sensors can be set to km/h, mph ...)
   factor = toMps[sensor.unit]
   if factor then
      spd = sensor.value * factor * unitsMult[unitsIdx]
   else
      spd = sensor.value
   end
   spd = spd * airspeedCal / 100.

   calSpd = spd

   local enOn = isOn(system.getInputsVal(spdSwitch))
   local contOn = isOn(system.getInputsVal(contSwitch))

   if not (enOn or contOn) then return end

   if (spd <= maxSpd - band(maxSpd)) then ovrSpd = false end

   if (spd > VrefSpd) then
      aboveVref = true
      aboveVref_ever = true
   end

   if (spd > Vs0Spd + band(Vs0Spd)) then -- re-arm it
      stall_warn = false
   end

   if (spd > maxSpd and not ovrSpd) then
      ovrSpd = true
      system.playFile('/Apps/DFM-SpdA/overspeed.wav', AUDIO_IMMEDIATE)
      if DEBUG then print("Overspeed!") end
      system.vibration(true, 3) -- 2x vibrations on right stick
   end

   if (spd <= VrefSpd and aboveVref) then
      aboveVref = false
      if DEBUG then print("At Vref") end
   end

   if ((spd <= Vs0Spd) and (not stall_warn) and aboveVref_ever) then
      stall_warn = true
      system.playFile('/Apps/DFM-SpdA/stall_warning.wav', AUDIO_IMMEDIATE)
      system.vibration(true, 4) -- 4 short pulses on right stick
      if DEBUG then print("Stall warning!") end
   end

   if ( (spd > (VrefSpd / 2)) and (not airspeedAlive) ) then
      airspeedAlive = true
      system.playFile('/Apps/DFM-SpdA/airspeed_alive.wav', AUDIO_IMMEDIATE)
      if DEBUG then print("Airspeed Alive") end
   end

   -- multiplier is scaled by spdInter, over range of 0.5 to 10 (20:1)
   deltaSA = math.min(math.max(math.abs((spd-lastAnnSpd) / spdInter), 0.5), 10)

   nextAnnTC = (lastAnnTC or -math.huge) + math.min(VrefCall * 1000 * 10 / deltaSA, annMaxTime * 1000)

   if (spd <= VrefSpd) or contOn then -- override if below Vref or cont ann is on
      nextAnnTC = (lastAnnTC or -math.huge) + VrefCall * 1000 -- at and below Vref .. ann every VrefCall secs
   end

   sgTC = system.getTimeCounter()
   if not sgTC0 then sgTC0 = sgTC end

   -- added isPlayback() so that we don't create a backlog of
   -- messages if it takes longer than VrefCall time to speak the
   -- speed .. was creating a "bow wave" of pending
   -- announcements. Wait till speaking is done, catch it at the
   -- next call to loop()

   if (not system.isPlayback()) and
      (sgTC > nextAnnTC) and
      ( (spd > VrefSpd / 2) or contOn ) then

      round_spd = math.floor(spd + 0.5)
      lastAnnSpd = round_spd

      lastAnnTC = sgTC -- note the time of this announcement

      sss = string.format("%.0f", round_spd)
      uuu = unitsList[unitsIdx]

      if (shortAnn or not aboveVref or contOn) then
	 system.playNumber(round_spd, 0)
	 if DEBUG then
	    print("(s)speed: ", sss)
	    print("time: ", (sgTC-sgTC0)/1000)
	 end
      else
	 system.playNumber(round_spd, 0, uuu, "Speed")
	 if DEBUG then
	    print("speed: ", sss, uuu)
	    print("time: ", (sgTC-sgTC0)/1000)
	 end
      end
   end
end
--------------------------------------------------------------------------------

-- telemetry window (small, 150x68 on the TX): speed on the first line,
-- the stall speed below it

local function calAirspeed(w,h)
   local ss
   local u = unitsList[unitsIdx]
   if not calSpd then ss = "---" else ss = string.format("%d", math.floor(calSpd + 0.5)) end
   lcd.drawText(5, 2, ss .. " " .. u, FONT_BIG)
   lcd.drawText(5, 28, "Vs0 " .. Vs0Spd .. " " .. u, FONT_MINI)
end

-- the calibration from Apps/DFM-<model>.jsn ("pitotCal"), if that file
-- exists and has one: it replaces the menu setting at each start

local function readModelCal()
   local fn = "Apps/DFM-"..string.gsub(system.getProperty("Model")..".jsn", " ", "_")
   local fg = io.readall(fn)
   if not fg then return end
   local ok, props = pcall(json.decode, fg)
   if not ok or type(props) ~= "table" then
      system.messageBox("SpdA: bad model file", 3)
      print("DFM-SpdA: cannot decode " .. fn .. ": " .. tostring(props))
      return
   end
   local pc = props.pitotCal
   if type(pc) == "number" and pc >= 1 and pc <= 200 then
      airspeedCal = math.floor(pc + 0.5)
   elseif pc ~= nil then
      print("DFM-SpdA: pitotCal in " .. fn .. " is not 1..200, ignored")
   end
end

local function init()

   spdSwitch   = system.pLoad("spdSwitch")
   contSwitch  = system.pLoad("contSwitch")
   spdInter    = system.pLoad("spdInter", 10)
   VrefSpd     = system.pLoad("VrefSpd", 60)
   Vs0Spd      = system.pLoad("Vs0Spd", 45)
   VrefCall    = system.pLoad("VrefCall", 2)
   annMaxTime  = system.pLoad("annMaxTime", 40)
   maxSpd      = system.pLoad("maxSpd", 200)
   airspeedCal = system.pLoad("airspeedCal", 100)
   spdSeId     = system.pLoad("spdSeId", 0)
   spdSePa     = system.pLoad("spdSePa", 0)
   shortAnn    = system.pLoad("shortAnn", "false")
   unitsIdx    = system.pLoad("unitsIdx", 1)

   shortAnn = (shortAnn == "true") -- convert back to boolean here
   if VrefSpd < 1 then VrefSpd = 1 end -- 0 was allowed before 2.3
   if not unitsList[unitsIdx] then unitsIdx = 1 end

   readModelCal()

   system.registerForm(1, MENU_APPS, "Speed Announcer", initForm)

   system.registerTelemetry(1, "Calibrated Airspeed", 1, calAirspeed)

   DEBUG = (select(2,system.getDeviceType()) == 1)-- true if on emulator

   if airspeedCal ~= 100 then
      system.playFile('/Apps/DFM-SpdA/airspeed_cal_factor.wav', AUDIO_QUEUE)
      system.playNumber(airspeedCal, 0, "%")
   end

   system.playFile('/Apps/DFM-SpdA/stall_speed_warning_at.wav', AUDIO_QUEUE)
   system.playNumber(Vs0Spd, 0, unitsList[unitsIdx])

   readSensors()

end

--------------------------------------------------------------------------------

SpdAnnVersion = "2.3"

collectgarbage()

return {init=init, loop=loop, author="DFM", version=SpdAnnVersion, name="Speed Announcer"}
