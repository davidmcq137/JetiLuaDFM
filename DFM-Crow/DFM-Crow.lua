--[[

   DFM-Crow.lua

   Adaptive crow trim offset, JETI adaptation of the orgininal open TX
   app done by Mike Shellim at the suggestion of Harry Curzon

   ---------------------------------------------------------
   Released under MIT-license by DFM 2021
   ---------------------------------------------------------
   
   Version 0.1 - Apr  3, 2021 using digital trim
   Version 0.2 - Apr  9, 2021 no use of native digital trim buttons
   Version 0.3 -         2021 digital trim is back!
   Version 0.4 - Apr 14, 2021 autocrow (like autotrim) added
   Version 0.5 - Apr 26, 2021 final tuning of defaults from HC testing
   Version 0.6 - Apr 26, 2021 looks for free lua controls, starting at 5
   Version 0.7 - Apr 27, 2021 limited support for mono display TXs
   Version 0.8 - May 07, 2021 supports mono/limited lua and other TXs
   Version 0.9 - May 08, 2021 unset points track highest point set, not current point
   Version 1.0 - May 09, 2021 persist crow curve by model name, remove crow controls, purely autocrow
   Version 1.1 - May 12, 2021 add language support
   Version 1.2 - May 18, 2021 improve language support to only read one lang file, add deadCrow
   Version 1.3 - May 19, 2021 add some translated strings that were missed, remove flight mode ctrl
   Version 1.4 - May 31, 2021 edits to the language jsn files, add de-auto_crow.wav file

   Version 1.5 - Jul 25, 2021 fix bug that prevented use of logical sw/ctrl for crow
                              change speaking of crow points to indiv wav files
   Version 1.6 - Dec 01, 2021 start lua control search at control 1 to accommodate DS-16 II
   Version 1.7 - Nov 11, 2025 add switch to reset crow curve per Harry suggestion
                              changed announce points default to false
   Version 1.8 - Nov 21, 2026 auto crow announcement works when the clock starts negative
   Version 1.9 - Dec 21, 2026 code review fixes: controls in "C" (0..100%) mode read
                              correctly; a point counts as set only after a real
                              correction there; ACV keeps its Lua control number when
                              it can, and warns when it moves; a damaged config file
                              no longer stops the app; other languages fall back to
                              English voice files; clearing a control in the menu no
                              longer crashes; changing point spacing resets the
                              curve; old manual crow trim code removed; short
                              messages starting "Crow:"; German texts fixed;
                              learning speed scaled by time, not by loop()
                              calls (loopRef), loop period on the settings page

   Limitations: 
   
   1) (fixed in 1.9: the autocrow rate is now scaled by elapsed time,
   so the loops/second no longer change it)

   2) Fixes lua controls at #1 and #2 for monochrome TXs which can only have two controls

   Acknowledgements:

   de.jsn file contributed by Alois Hahn

--]]

local crowVersion= 1.9
local appShort="DFM-Crow"
local appDir = "Apps/"..appShort.."/"

local monoChrome

local crowCtrl
local acvCtrl
local fmCtrl
local elevCtrl
local autoCtrl
local resetCtrl
local autoAnnounce -- nil until the first one (the clock can start negative)
local autoCrowRate

-- Learning speed. Up to Crow 1.8 / Amix 1.5 each loop() call added
-- rate/10 * stick/10, so the speed depended on how often the TX calls
-- loop(), which varies by TX and by how many apps run. Now the step is
-- scaled by the time since the last call: loopRef is the loop period the
-- old per-call steps were tuned at (Harry, DS-24 I, few apps). Measured
-- 2026-12-21 on the settings page ("Loop period" avg/max): DS-24 I about
-- 21/38 ms, DS-24 II 20/28 ms (20/31 with Maps and InsP). dtMax caps one step, so a long call by another app (an image
-- load can take 250 ms) adds no more than 100 ms of learning at once
local loopRef = 20
local dtMax = 100
local lastLoop  -- getTimeCounter() of the last loop() call, nil before the first
local dtLearn   -- ms of learning for this call, 0..dtMax
local loopAvg   -- running average loop period, ms
local loopMax   -- longest loop period since the app menu was last opened
local backToMain -- true while going back to the main page of the menu
local loopShown -- "avg/max ms", taken when the app menu opens (the menus
                -- themselves slow the loop down)
local luaControlMax = 0.50

local crowConfig={}
crowConfig.jsnVersion = 1.1 -- version of saved data file

local modelFile

local swc
local swa

local reverseCrow
local reverseCrowIndex

local announcePoints
local announcePointsIndex

local swcVal
local mixVal

local autoCrowSens 
local autoCrowSpacing

local lang
local locale
local lastSwr

-- a message box: one short line, about 26 characters on a DS-24, starting
-- with the 4-letter app name (pilots run several apps); the console gets it too
local function appMsg(s)
   print(appShort .. ": " .. s)
   system.messageBox("Crow: " .. s)
end

local function setLanguage()

   local obj
   local fp
   local transFile

   locale = system.getLocale()
   --locale = "de"

   --print("locale: " .. locale)

   transFile = appDir .. locale .. ".jsn"

   --print("transFile: " .. transFile)
   
   fp = io.readall(transFile)

   if not fp then
      print(appShort .. ": no " .. transFile .. ", using English")
      -- try for English if no locale support; the voice files follow
      locale = "en"
      transFile = appDir .. "en.jsn"
      fp = io.readall(transFile)
      if not fp then
	 error("No English language file")
      end
   end

   lang = json.decode(fp)

end

local function initCrow()

   local savedY
   local savedU
   local ioff
   local x0
   local xP
   
   if crowConfig.trimCurveY and #crowConfig.trimCurveY == crowConfig.tPoints then
      savedY = true
   else
      savedY = false
      crowConfig.trimCurveY = {}
   end
   
   if crowConfig.trimCurveU and #crowConfig.trimCurveU == crowConfig.tPoints then
      savedU = true
   else
      savedU = false
      crowConfig.trimCurveU = {}
   end   

   crowConfig.trimCurveX = {}
   if autoCrowSpacing == 1 then -- linear
      for i = 1, crowConfig.tPoints, 1 do
	 crowConfig.trimCurveX[i] = (i-1) * 100 / (crowConfig.tPoints-1)
	 if not savedY then crowConfig.trimCurveY[i] = 0 end
	 if not savedU then crowConfig.trimCurveU[i] = 0 end
      end
   else -- "logarithmic"
      ioff = 2
      x0 = 100*(1+ioff)*(1+ioff)/( (crowConfig.tPoints+ioff) * (crowConfig.tPoints+ioff) )
      xP = 100 - x0
         for i=1,crowConfig.tPoints,1 do
	    crowConfig.trimCurveX[i] = (100*(i+ioff)*(i+ioff)/((crowConfig.tPoints+ioff) *
					      (crowConfig.tPoints+ioff)) - x0) * 100 / xP
	 if not savedY then crowConfig.trimCurveY[i] = 0 end
	 if not savedU then crowConfig.trimCurveU[i] = 0 end
      end
   end
      
   crowConfig.trimCurveU[1] = 1

end

-- value is nil when the pilot clears the inputbox. A logical switch
-- (not proportional) is allowed for crow, so it is saved after the warning
local function crowCtrlChanged(value)
   local info = value and system.getSwitchInfo(value)
   crowCtrl = value
   if info and not info.proportional then
      appMsg(lang.pleaseProp)
   end
   system.pSave("crowCtrl", crowCtrl)
end

local function elevCtrlChanged(value)
   local info = value and system.getSwitchInfo(value)
   elevCtrl = value
   if info and not info.proportional then
      appMsg(lang.pleaseProp)
   end
   system.pSave("elevCtrl", elevCtrl)
end

local function autoCtrlChanged(value)
   autoCtrl = value
   system.pSave("autoCtrl", autoCtrl)
end

local function resetCtrlChanged(value)
   resetCtrl = value
   system.pSave("resetCtrl", resetCtrl)
end

local function reverseCrowChanged(value)
   reverseCrow = not value
   form.setValue(reverseCrowIndex, reverseCrow)
   system.pSave("reverseCrow", tostring(reverseCrow))
end

local function autoCrowRateChanged(value)
   autoCrowRate = value
   system.pSave("autoCrowRate", autoCrowRate)
end

local function autoCrowSensChanged(value)
   autoCrowSens = value
   system.pSave("autoCrowSens", autoCrowSens)
end

local function autoCrowSpacingChanged(value)
   autoCrowSpacing = value
   system.pSave("autoCrowSpacing", autoCrowSpacing)
   -- the points move, so the trims learned at the old points no longer apply
   crowConfig.trimCurveY = nil
   crowConfig.trimCurveU = nil
   initCrow()
end

local function tPointsChanged(value)
   crowConfig.tPoints = value
   crowConfig.trimCurveY = nil
   crowConfig.trimCurveU = nil
   initCrow()
   --system.pSave("tPoints", tPoints)
   --system.pSave("trimCurveY", trimCurveY)
   --system.pSave("trimCurveU", trimCurveU)	 
end

local function announcePointsChanged(value)
   announcePoints = not value
   form.setValue(announcePointsIndex, announcePoints)
   system.pSave("announcePoints", tostring(announcePoints))
end

local function rstCurve()
   for i=1, #crowConfig.trimCurveX do
      crowConfig.trimCurveY[i]=0
      crowConfig.trimCurveU[i]=0
   end
   crowConfig.trimCurveU[1]=1
end


local function initForm(sF)

   if sF == 1 then

      -- the loop period up to now, for the settings page, taken when the
      -- menu opens (not when coming back from a page); the next opening
      -- shows the longest since this one
      if backToMain then
	 backToMain = false
      else
	 loopShown = string.format("%d/%d ms", math.floor((loopAvg or 0) + 0.5),
				   math.floor(loopMax or 0))
	 loopMax = nil
      end

      form.addRow(2)
      form.addLabel({label=lang.crowControl, width=220})
      form.addInputbox(crowCtrl, true, crowCtrlChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.revCrowControl, width=270})
      reverseCrowIndex = form.addCheckbox(reverseCrow, reverseCrowChanged)

      form.addRow(2)
      form.addLabel({label=lang.autoCrowOnOff, width=220})
      form.addInputbox(autoCtrl, true, autoCtrlChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.autoCrowElev, width=220})
      form.addInputbox(elevCtrl, true, elevCtrlChanged)

      form.addRow(2)
      form.addLabel({label=lang.resetCtrl, width=220})
      form.addInputbox(resetCtrl, true, resetCtrlChanged)

      form.addRow(2)
      form.addLink((function() form.reinit(2) end), {label = lang.crowSettings .. ">>", width=220})
	 
      form.addRow(1)
      form.addLabel({label= appShort..".lua " .. lang.version .. " " .. crowVersion .." ",
		     font=FONT_MINI, alignRight=true})
      
   elseif sF == 2 then
   
      form.addLink((function() backToMain = true; form.reinit(1) end),
	 {label = lang.backMain,font=FONT_BOLD})
      
      form.addRow(2)
      form.addLabel({label=lang.numCrow, width=270})
      form.addIntbox(crowConfig.tPoints, 5, 9, 7, 0, 1, tPointsChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.crowCurvePoint, width=220})
      form.addSelectbox({lang.linear, lang.log}, autoCrowSpacing, false, autoCrowSpacingChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.crowCurveRate, width=220})
      form.addIntbox(autoCrowRate, 10, 1000, 300, 0, 1, autoCrowRateChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.crowExpo, width=220})
      form.addSelectbox({lang.linear, lang.mExpo, lang.pExpo}, autoCrowSens, false, autoCrowSensChanged)   
      
      form.addRow(2)
      form.addLabel({label=lang.unset, width=270})
      announcePointsIndex = form.addCheckbox(announcePoints, announcePointsChanged)

      form.addRow(2)
      form.addLabel({label=lang.loopTime, width=220})
      form.addLabel({label=loopShown or "-", alignRight=true})

      form.addRow(2)
      form.addLink(rstCurve, {label=lang.reset ..">>", width=220})
      
      form.setFocusedRow(1)
      
   else
      form.addLink((function() backToMain = true; form.reinit(1) end),
	 {label = lang.backMain,font=FONT_BOLD})

      
   end
end

local function playNumber(num)
   local fn
   if num >= 1 and num <= 9 then
      fn = locale .. "-" .. tostring(num) .. ".wav"
      system.playFile("/" .. appDir .. fn, AUDIO_IMMEDIATE)
   end
end

-- Value of an assigned control in -1..1, or nil if none is assigned. A
-- proportional control in "C" mode (two-way off, which the assignment
-- dialog often gives a stick or slider) reads 0..1 from getSwitchInfo, so
-- it is mapped back to -1..1
local function ctrlValue(ctrl)
   local info
   local v
   if not ctrl then return nil end
   info = system.getSwitchInfo(ctrl)
   if not info or not info.value then return nil end
   v = info.value
   if info.proportional and info.mode and string.find(info.mode, "C") then
      v = 2 * v - 1
   end
   return math.max(-1, math.min(1, v))
end

local function loop()

   local mpl, mph
   local tp0, tp1
   local incT
   local swe
   local deadBand = 0.02
   local deadCrow = 0.02
   local highestSet
   local swr
   local notZero

   -- time since the last call, for the learning step and the "Loop
   -- period" row on the settings page
   local now = system.getTimeCounter()
   if lastLoop then
      local dt = now - lastLoop
      if loopAvg then loopAvg = loopAvg + (dt - loopAvg) / 128 else loopAvg = dt end
      if not loopMax or dt > loopMax then loopMax = dt end
      dtLearn = math.max(0, math.min(dt, dtMax))
   else
      dtLearn = loopRef
   end
   lastLoop = now

   swc = ctrlValue(crowCtrl)
   swa = ctrlValue(autoCtrl)
   swe = ctrlValue(elevCtrl)
   swr = ctrlValue(resetCtrl)

   if swa ~= 1 and swr and swr == 1 then -- only reset when autocrow off
      notZero = false
      for i=1, #crowConfig.trimCurveX do
	 if crowConfig.trimCurveY[i] ~= 0.0 then -- 0.0: JETI Lua floors 0.5 == 0
	    notZero = true
	    break
	 end
      end
      -- in case we see the reset for many loops, only do the message once
      -- but reset each time
      if notZero then
	 appMsg(lang.curveReset)
      end
      rstCurve()
   elseif swa == 1 and swr == 1 and lastSwr ~= 1 then
      -- reset is ignored while auto is on: say so, once per flip
      appMsg(lang.resetAuto)
   end
   lastSwr = swr
   
   if swc then
      if reverseCrow then swc = -swc end
      swcVal = (swc+1)*50
      --print(swcVal, deadCrow)
      if swcVal < deadCrow*100 then
	 swcVal = 0
      end
      
      crowConfig.trimPoint = 1
      for i = 2, #crowConfig.trimCurveX-1, 1 do
	 mpl = (crowConfig.trimCurveX[i-1] + crowConfig.trimCurveX[i]) / 2
	 mph = (crowConfig.trimCurveX[i] + crowConfig.trimCurveX[i+1]) / 2
	 if swcVal > mpl and swcVal <= mph then
	    crowConfig.trimPoint = i
	    break
	 end
      end
      if crowConfig.trimPoint == 1 and swcVal > mph then crowConfig.trimPoint = #crowConfig.trimCurveX end

      if crowConfig.trimPoint ~= crowConfig.lastTrimPoint then
	 if crowConfig.trimCurveU[crowConfig.trimPoint] == 0 then
	    if announcePoints and swa and swa == 1 then
	       playNumber(crowConfig.trimPoint-1) -- avoid DS-12 upgrade .. don't use system.playNumber
	    end
	 end
      end
      crowConfig.lastTrimPoint = crowConfig.trimPoint
      
      if autoCtrl and elevCtrl and swa == 1 and crowConfig.trimPoint ~= 1 then -- autotrim is on!

	 swe = swe or 0
	 if math.abs(swe) < deadBand then
	    swe = 0
	 end

	 if swe >= 0 then
	    if autoCrowSens == 2 then
	       swe = math.sqrt(swe)
	    elseif autoCrowSens == 3 then
	       swe = swe * swe
	    end
	 else
	    if autoCrowSens == 2 then
	       swe = -math.sqrt(-swe)
	    elseif autoCrowSens == 3 then
	       swe = swe * swe * -1
	    end
	 end
	 
	 incT = (autoCrowRate / 10) * (swe / 10) * dtLearn / loopRef
	 crowConfig.trimCurveY[crowConfig.trimPoint] = crowConfig.trimCurveY[crowConfig.trimPoint] + incT
	 crowConfig.trimCurveY[crowConfig.trimPoint] =
	    math.max(math.min(crowConfig.trimCurveY[crowConfig.trimPoint], 100), -100)
	 -- a point is set only once the pilot has corrected there, not
	 -- just by passing through it with auto on (0.0, not 0: JETI Lua
	 -- compares 0.4 == 0 as true)
	 if incT ~= 0.0 then
	    crowConfig.trimCurveU[crowConfig.trimPoint] = 1
	 end

	 highestSet = 1
	 for i = 1, #crowConfig.trimCurveX, 1 do
	    if crowConfig.trimCurveU[i] ~= 0 then highestSet = i end
	 end
	 --print("highestSet: " .. highestSet)

	 for i = crowConfig.trimPoint+1, #crowConfig.trimCurveX, 1 do
	    if crowConfig.trimCurveU[i] == 0 then
	       crowConfig.trimCurveY[i] = crowConfig.trimCurveY[highestSet]
	    end
	 end
      end

      if autoCtrl and elevCtrl and swa == 1 then
	 if not autoAnnounce or system.getTimeCounter() - autoAnnounce > 1500 then
	    system.playFile("/" .. appDir .. locale .. "-auto_crow.wav", AUDIO_QUEUE)
	    autoAnnounce = system.getTimeCounter() + 1500
	 end
      end
      
      if swcVal < crowConfig.trimCurveX[crowConfig.trimPoint] then
	 mixVal = crowConfig.trimCurveY[crowConfig.trimPoint-1] +
	    (crowConfig.trimCurveY[crowConfig.trimPoint] -
		crowConfig.trimCurveY[crowConfig.trimPoint-1]) *
	    (swcVal - crowConfig.trimCurveX[crowConfig.trimPoint-1]) /
	    (crowConfig.trimCurveX[crowConfig.trimPoint] -
		crowConfig.trimCurveX[crowConfig.trimPoint-1])
      else
	 tp1 = math.min(crowConfig.trimPoint+1, #crowConfig.trimCurveX)
	 tp0 = tp1 - 1
	 mixVal = crowConfig.trimCurveY[tp0] +
	    (crowConfig.trimCurveY[tp1] - crowConfig.trimCurveY[tp0]) *
	    (swcVal - crowConfig.trimCurveX[tp0]) /
	    (crowConfig.trimCurveX[tp1] - crowConfig.trimCurveX[tp0])
      end
      if acvCtrl then
	 system.setControl(acvCtrl, luaControlMax * mixVal / 100.0, 50)
      end
   else
      -- no crow control (cleared in the menu): no crow, so no offset
      mixVal = nil
      if acvCtrl then
	 system.setControl(acvCtrl, 0, 50)
      end
   end
end

local function xpix(x)
   return 4 + (x/100) * 140
end

local function ypix(y)
   return 35 - (y/4)
end

local function teleWindow()

   local sR = 6
   local lR = 10
   local ren
   local dx
   local iSize
   
   if not monoChrome then
      ren = lcd.renderer()
   end
   
   if swc then
      if crowConfig.trimPoint > 0 then
	 lcd.drawRectangle(xpix(crowConfig.trimCurveX[crowConfig.trimPoint]) - lR/2 + 1,
				ypix(crowConfig.trimCurveY[crowConfig.trimPoint]) - lR/2,
				lR, lR)
	 if crowConfig.trimPoint > 1 then
	    if crowConfig.trimPoint < #crowConfig.trimCurveX then dx = 6 else dx = 9 end
	    lcd.drawText(xpix(crowConfig.trimCurveX[crowConfig.trimPoint])-dx,55,
			 string.format("%d", crowConfig.trimCurveY[crowConfig.trimPoint]), FONT_MINI)
	    if autoCtrl and elevCtrl and swa == 1 then -- autotrim is on!
	       lcd.setColor(255,0,0)
	       lcd.drawText(40,5, lang.auto, FONT_MINI)
	       lcd.setColor(0,0,0)
	    end
	 end
      end
      if mixVal then
	 lcd.drawRectangle(xpix(swcVal) - sR/2 + 1, ypix(mixVal) - sR/2, sR, sR)
	 lcd.drawText(5,5,string.format("%.1f", mixVal), FONT_MINI)
      end
   end
   lcd.drawLine(4,35,144,35)
   if monoChrome then
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveU[i] == 1 then
	    lcd.setColor(0,0,255)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 3
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveY[i]), iSize)
	 lcd.setColor(0,0,0)
	 if i < #crowConfig.trimCurveX then
	    lcd.drawLine(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveY[i]),
			 xpix(crowConfig.trimCurveX[i+1]), ypix(crowConfig.trimCurveY[i+1]))
	 end
      end
   else
      ren:reset()
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveU[i] == 1 then
	    lcd.setColor(0,0,255)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 4
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveY[i]), iSize)
	 lcd.setColor(0,0,0)
	 ren:addPoint(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveY[i]))
      end
      ren:renderPolyline(1)
   end
end

local function destroy()

   local ff

   if acvCtrl then system.unregisterControl(acvCtrl) end
   --if  fmCtrl then system.unregisterControl(fmCtrl)  end   

   -- probably should check if never changed crow config and then not write
   
   ff = io.open(modelFile, "w") 
   if not ff then
      appMsg(lang.cannotOpen)
      return
   end
   if not io.write(ff,json.encode(crowConfig)) then
      io.close(ff)
      appMsg(lang.cannotWrite)
      return
   end
   io.close(ff)

   --system.pSave("timCurveY", trimCurveY)
   --system.pSave("timCurveU", trimCurveU)

end

local function init()

   local devType, emFlag
   local monoDev = {"JETI DC-16", "JETI DS-16", "JETI DC-14", "JETI DS-14"}
   local gen2Dev = {"JETI DC-16 II", "JETI DS-16 II", "JETI DC-14 II", "JETI DS-14 II"}
   local ff
   local iStart
   local ok, cfg
   local lastCtrl
   
   setLanguage()
   
   -- Form autoCrow param file name from model name
   modelFile = appDir .. "C-" .. string.gsub(system.getProperty("Model")..".jsn", " ", "_")
   --print("modelFile: " .. modelFile)
   ff = io.readall(modelFile)
   --print("ff: ", ff)

   -- the app writes this file itself, but a write that failed part way
   -- (power off) can leave it empty or cut short: start a new curve then
   -- rather than stop with a Lua error
   if ff then
      ok, cfg = pcall(json.decode, ff)
      if ok and type(cfg) == "table" then
	 crowConfig = cfg
      else
	 print(appShort .. ": cannot read " .. modelFile .. ", starting a new curve")
      end
   end

   if not crowConfig.trimCurveX or type(crowConfig.tPoints) ~= "number"
   or crowConfig.tPoints < 5 or crowConfig.tPoints > 9 then
      crowConfig = {jsnVersion = 1.1}
      crowConfig.tPoints = 7
      appMsg(lang.noSave)
   end

   crowCtrl        = system.pLoad("crowCtrl")
   elevCtrl        = system.pLoad("elevCtrl")
   autoCtrl        = system.pLoad("autoCtrl")
   resetCtrl       = system.pLoad("resetCtrl")
   lastCtrl        = system.pLoad("acvCtrl")
   autoCrowRate    = system.pLoad("autoCrowRate", 300)
   autoCrowSens    = system.pLoad("autoCrowSens", 1)
   autoCrowSpacing = system.pLoad("autoCrowSpacing", 1)   
   
   reverseCrow = system.pLoad("reverseCrow", "false")
   reverseCrow = (reverseCrow == "true")

   announcePoints = system.pLoad("announcePoints", "false")
   announcePoints = (announcePoints == "true")      

   devType, emFlag = system.getDeviceType()

   --devType = "JETI DS-16"

   print("devType: " .. devType)
   
   monoChrome = false
   
   for _,v in ipairs(monoDev) do
      if devType == v then
	 monoChrome = true
	 break
      end
   end

   if monoChrome then
      print(appShort .. ": Monochrome device " .. devType .. " detected")
   end

   initCrow()

   system.registerForm(1, MENU_APPS, lang.formTitle, initForm)
   system.registerTelemetry(1,  lang.teleTitle, 2, teleWindow)

   -- start searching for free lua controls
   -- fixed for DS-16 to controls 1 and 2

   if monoChrome then
      acvCtrl = system.registerControl(1, "Adaptive Crow Value", "ACV")      
      --fmCtrl  = system.registerControl(2, "Crow Flight Mode", "CFM")
   else
      iStart = 5
      for k,v in ipairs(gen2Dev) do
	 if devType == v then
	    iStart = 1
	    break
	 end
      end
      -- the pilot's elevator mixer uses ACV by its Lua control number,
      -- so take last session's number again if it is still free
      if lastCtrl then
	 acvCtrl = system.registerControl(lastCtrl, "Adaptive Crow Value", "ACV")
      end
      if not acvCtrl then
	 for i=1,10,1 do
	    acvCtrl = system.registerControl( 1+ (iStart+i-2)%10, "Adaptive Crow Value", "ACV")
	    if acvCtrl then break end
	 end
      end
   end
   
   if acvCtrl then
      print(appShort .. ": ACV registered to control " .. acvCtrl)
      system.setControl(acvCtrl,0,0)
      if not monoChrome then
	 if lastCtrl and lastCtrl ~= acvCtrl then
	    -- another app has its number: the mixer now reads that app
	    appMsg("ACV " .. lang.nowLua .. " " .. acvCtrl)
	    print(appShort .. ": ACV was Lua " .. lastCtrl .. ", now Lua " .. acvCtrl ..
		     ": check the elevator mixer")
	 end
	 system.pSave("acvCtrl", acvCtrl)
      end
   else
      print(appShort .. ": Could not register ACV control")      
   end

   if not acvCtrl then -- or not fmCtrl then
      appMsg(lang.cannotReg)
   end


   print(appShort .. ": gc count " .. collectgarbage("count"))

   
end

return {init=init, loop=loop, author="DFM/HC", version=tostring(crowVersion),
	name="Adaptive Crow Mixer", destroy=destroy}
