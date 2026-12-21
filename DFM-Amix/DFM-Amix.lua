--[[

   DFM-Amix.lua

   Adaptive mixer. Can be used as "autocrow" with one-sided (0-100%)
   input for crow controlled by P4 or a slider, mixing to
   elevator. Can also be used as "autoknife" for knife edge trim with
   two-sided (-100-100%) input for knife edge mix controlled by
   rudder, mixing to elevator and ailerons.

   Copied/forked from DFM-Crow after V 1.5

   DFM-Crow: Adaptive crow trim offset, JETI adaptation of the
   orgininal open TX app done by Mike Shellim at the suggestion of
   Harry Curzon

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
   Version 1.0 - May 09, 2021 persist crow curve by model name, 
                              remove crow controls, purely autocrow
   Version 1.1 - May 12, 2021 add language support
   Version 1.2 - May 18, 2021 improve language support to only read one lang file, add deadCrow
   Version 1.3 - May 19, 2021 add some translated strings that were missed, 
                              remove flight mode ctrl
   Version 1.4 - May 31, 2021 edits to the language jsn files, add de-auto_crow.wav file

   Version 1.5 - Jul 25, 2021 fix bug that prevented use of logical sw/ctrl for crow
                              change speaking of crow points to indiv wav files

   Fork to DFM-Amix

   Version 0.0 - Sep 28,2021 first version .. incorporates one-sided (0-100%) or (-100% to 100%)
                             inputs. Adds second output control and tele screen.

   Version 0.1 - Nov 7, 2021 separated unset (trimCurveU) into Ail and Ele tables, separated
                             enable switches for Ail and Ele

   Version 1.1 - Nov 29,2021 removed mono device detection
   Version 1.2 - Dec 01,2021 started lua control search at control 1 to accommodate DS-16 II
   Version 1.3 - Feb 25,2022 fixed bug .. crash on nil call to math.abs()
   Version 1.4 - Nov 21,2026 DS-14 detected as monochrome (name was misspelled)
   Version 1.5 - Nov 21,2026 auto mix announcement works when the clock starts negative
   Version 1.6 - Dec 21,2026 code review fixes: controls in "C" (0..100%) mode read
                             correctly; a point counts as set only after a real
                             correction there; AME/AMA keep their Lua control numbers
                             when they can, and warn when they move; clearing an
                             Automix on/off switch turns that axis's learning off;
                             a damaged config file no longer stops the app; other
                             languages fall back to English voice files; clearing a
                             control in the menu no longer crashes; menu and
                             window names from the language files; short
                             messages starting "Amix:"; learning speed scaled
                             by time, not by loop() calls (loopRef), loop
                             period on the settings page

   Limitations: 
   
   1) (fixed in 1.6: the automix rate is now scaled by elapsed time,
   so the loops/second no longer change it)

   2) Fixes lua controls at #1 and #2 for monochrome TXs which can only have two controls

   Acknowledgements:

   de.jsn file contributed by Alois Hahn

--]]

local amixVersion = 1.6
local appShort="DFM-Amix"
local appDir = "Apps/"..appShort.."/"

local monoChrome

local crowCtrl

local acvEleCtrl
local acvAilCtrl
local elevCtrl
local ailCtrl
local autoEleCtrl
local autoAilCtrl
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
local jsnVersion = 1.2 -- version of saved data file

local modelFile

local swc
local swaA
local swaE

local reverseCrow
local reverseCrowIndex

local reverseTrim

local announcePoints
local announcePointsIndex

local oneSidedInputIndex
local oneSidedInput

local swcVal
local mixValE, mixValA

local autoCrowSens 
local autoCrowSpacing

local lang
local locale

-- a message box: one short line, about 26 characters on a DS-24, starting
-- with the 4-letter app name (pilots run several apps); the console gets it too
local function appMsg(s)
   print(appShort .. ": " .. s)
   system.messageBox("Amix: " .. s)
end

local function setLanguage()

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

   local savedE
   local savedA
   local savedUA
   local savedUE
   
   if crowConfig.trimCurveE and #crowConfig.trimCurveE ~= 0 then
      savedE = true
   else
      savedE = false
      crowConfig.trimCurveE = {}
   end
   
   if crowConfig.trimCurveA and #crowConfig.trimCurveA ~= 0 then
      savedA = true
   else
      savedA = false
      crowConfig.trimCurveA = {}
   end

   if crowConfig.trimCurveUA and #crowConfig.trimCurveUA ~= 0 then
      savedUA = true
   else
      savedUA = false
      crowConfig.trimCurveUA = {}
   end   

   if crowConfig.trimCurveUE and #crowConfig.trimCurveUE ~= 0 then
      savedUE = true
   else
      savedUE = false
      crowConfig.trimCurveUE = {}
   end   
   
   crowConfig.trimCurveX = {}
   if autoCrowSpacing == 1 then -- linear
      for i = 1, crowConfig.tPoints, 1 do
	 if oneSidedInput then
	    crowConfig.trimCurveX[i] = (i-1) * 100 / (crowConfig.tPoints-1)
	 else
	    crowConfig.trimCurveX[i] = (i-5) * 200 / (crowConfig.tPoints-1)
	 end
	 if not savedE then crowConfig.trimCurveE[i] = 0 end
	 if not savedA then crowConfig.trimCurveA[i] = 0 end	 
	 if not savedUE then crowConfig.trimCurveUE[i] = 0 end
	 if not savedUA then crowConfig.trimCurveUA[i] = 0 end	 
      end
   end

   crowConfig.trimCurveUE[crowConfig.centerPoint] = 1
   crowConfig.trimCurveUA[crowConfig.centerPoint] = 1
   
end

-- value is nil when the pilot clears the inputbox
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

local function ailCtrlChanged(value)
   local info = value and system.getSwitchInfo(value)
   ailCtrl = value
   if info and not info.proportional then
      appMsg(lang.pleaseProp)
   end
   system.pSave("ailCtrl", ailCtrl)
end

local function autoAilCtrlChanged(value)
   autoAilCtrl = value
   system.pSave("autoAilCtrl", autoAilCtrl)
end

local function autoEleCtrlChanged(value)
   autoEleCtrl = value
   system.pSave("autoEleCtrl", autoEleCtrl)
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

local function announcePointsChanged(value)
   announcePoints = not value
   form.setValue(announcePointsIndex, announcePoints)
   system.pSave("announcePoints", tostring(announcePoints))
end

local function oneSidedInputChanged(value)
   oneSidedInput = not value
   form.setValue(oneSidedInputIndex, oneSidedInput)
   -- reset the curve if changing input types
   for i=1, #crowConfig.trimCurveX do
      crowConfig.trimCurveE[i]=0
      crowConfig.trimCurveA[i]=0      
      crowConfig.trimCurveUE[i]=0
      crowConfig.trimCurveUA[i]=0      
   end
   if oneSidedInput == true then crowConfig.centerPoint = 1 else crowConfig.centerPoint = 5 end
   initCrow()
end

local function rstCurve()
   for i=1, #crowConfig.trimCurveX do
      crowConfig.trimCurveE[i]=0
      crowConfig.trimCurveA[i]=0
      crowConfig.trimCurveUE[i]=0
      crowConfig.trimCurveUA[i]=0      
   end
   --print("rstCurve: centerPoint=", crowConfig.centerPoint)
   crowConfig.trimCurveUE[crowConfig.centerPoint] = 1
   crowConfig.trimCurveUA[crowConfig.centerPoint] = 1   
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
      form.addLabel({label=lang.mainCtrl, width=220})
      form.addInputbox(crowCtrl, true, crowCtrlChanged)
      
      form.addRow(2)
      form.addLabel({label=lang.oneSided, width=280})
      oneSidedInputIndex = form.addCheckbox(oneSidedInput, oneSidedInputChanged)

      form.addRow(2)
      form.addLabel({label=lang.mainRev, width=280})
      reverseCrowIndex = form.addCheckbox(reverseCrow, reverseCrowChanged, {alignRight=true})
      

      form.addRow(2)
      form.addLabel({label=lang.autoEleOnOff, width=230})
      form.addInputbox(autoEleCtrl, true, autoEleCtrlChanged, {width=90,alignRight=true})      
      
      form.addRow(2)
      form.addLabel({label=lang.autoEleCtrl, width=220})
      form.addInputbox(elevCtrl, true, elevCtrlChanged, {width=100, alignRight=true})

      form.addRow(2)
      form.addLabel({label=lang.autoAilOnOff, width=230})
      form.addInputbox(autoAilCtrl, true, autoAilCtrlChanged, {width=90,alignRight=true})

      form.addRow(2)
      form.addLabel({label=lang.autoAilCtrl, width=220})
      form.addInputbox(ailCtrl, true, ailCtrlChanged, {width=100, alignRight=true})      

      form.addRow(2)
      form.addLink((function() form.reinit(2) end), {label = lang.appSettings .. ">>", width=220})
	 
      form.addRow(1)
      form.addLabel({label= appShort..".lua " .. lang.version .. " " .. amixVersion .." ",
		     font=FONT_MINI, alignRight=true})
      
   elseif sF == 2 then
   
      form.addLink((function() backToMain = true; form.reinit(1) end),
	 {label = lang.backMain,font=FONT_BOLD})
      
      form.addRow(2)
      form.addLabel({label=lang.crowCurveRate, width=220})
      form.addIntbox(autoCrowRate, 10, 1000, 300, 0, 1, autoCrowRateChanged)
      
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

local function playNumber(num)
   if num then
      system.playNumber(math.abs(num),0)
   else
      print("DFM-Amix: playNumber arg nil")
   end
end

local function loop()

   local info
   local mpl, mph
   local tp0, tp1
   local incT
   local swe, swl
   local deadBand = 0.02
   local deadCrow = 0.02
   local highestSetE, highestSetA
   local lowestSetE, lowestSetA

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

   -- read fresh each loop: a control cleared in the menu reads nil, so
   -- clearing an on/off switch turns that axis's learning off
   swc  = ctrlValue(crowCtrl)
   swaA = ctrlValue(autoAilCtrl)
   swaE = ctrlValue(autoEleCtrl)
   swe  = ctrlValue(elevCtrl)
   swl  = ctrlValue(ailCtrl)

   if swc then
      if reverseCrow then swc = -swc end
      if oneSidedInput then
	 swcVal = (swc+1)*50
      else
	 swcVal = 100 * swc
      end
      
      if math.abs(swcVal) < deadCrow*100 then
	 swcVal = 0
      end
      
      crowConfig.trimPoint = crowConfig.centerPoint
      for i = 1 + crowConfig.centerPoint, #crowConfig.trimCurveX-1, 1 do
	 mpl = (crowConfig.trimCurveX[i-1] + crowConfig.trimCurveX[i]) / 2
	 mph = (crowConfig.trimCurveX[i] + crowConfig.trimCurveX[i+1]) / 2
	 if swcVal > mpl and swcVal <= mph then
	    crowConfig.trimPoint = i
	    break
	 end
      end
      if crowConfig.trimPoint == crowConfig.centerPoint and swcVal > mph then
	 crowConfig.trimPoint = #crowConfig.trimCurveX
      end

      if swcVal < 0.0 then
	 crowConfig.trimPoint = crowConfig.centerPoint
	 for i = crowConfig.centerPoint-1, 2, -1 do
	    mpl = (crowConfig.trimCurveX[i-1] + crowConfig.trimCurveX[i]) / 2
	    mph = (crowConfig.trimCurveX[i] + crowConfig.trimCurveX[i+1]) / 2
	    if swcVal > mpl and swcVal <= mph then
	       crowConfig.trimPoint = i
	       break
	    end
	 end
	 if crowConfig.trimPoint == crowConfig.centerPoint and swcVal <= mpl then
	    crowConfig.trimPoint = 1
	 end
      end

      if crowConfig.trimPoint ~= crowConfig.lastTrimPoint then
	 if ((autoEleCtrl and elevCtrl and (swaE == 1))
	       and
	       (crowConfig.trimCurveUE[crowConfig.trimPoint] == 0))
	    or
	    ((autoAilCtrl and ailCtrl and (swaA == 1))
	       and
	       (crowConfig.trimCurveUA[crowConfig.trimPoint] == 0))
	 then
	    if announcePoints and (crowConfig.trimPoint - crowConfig.centerPoint ~= 0) then
	       playNumber(crowConfig.trimPoint-crowConfig.centerPoint)
	    end
	 end
      end
      crowConfig.lastTrimPoint = crowConfig.trimPoint

      -- is auto mode on?
      
      if (autoAilCtrl or autoEleCtrl) and (elevCtrl or ailCtrl) and (swaA == 1 or swaE == 1) and
      (crowConfig.trimPoint ~= crowConfig.centerPoint) then

	 if math.abs(swe or 0) < deadBand then
	    swe = 0
	 end

	 --[[
	 if elevCtrl then -- this is not active .. autoCrowSens is not set by menu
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
	 end
	 --]]
	 
	 if math.abs(swl or 0) < deadBand then
	    swl = 0
	 end
	 
	 --[[
	 if ailCtrl then -- this is not active .. autoCrowSens is not set by menu
	    if swl >= 0 then
	       if autoCrowSens == 2 then
		  swl = math.sqrt(swl)
	       elseif autoCrowSens == 3 then
		  swl = swl * swl
	       end
	    else
	       if autoCrowSens == 2 then
		  swl = -math.sqrt(-swl)
	       elseif autoCrowSens == 3 then
		  swl = swl * swl * -1
	       end
	    end
	 end
	 --]]
	 
	 if elevCtrl and (swaE == 1) then
	    incT = (autoCrowRate / 10) * ((swe or 0) / 10) * dtLearn / loopRef
	    crowConfig.trimCurveE[crowConfig.trimPoint] =
	       crowConfig.trimCurveE[crowConfig.trimPoint] + incT
	    crowConfig.trimCurveE[crowConfig.trimPoint] =
	       math.max(math.min(crowConfig.trimCurveE[crowConfig.trimPoint], 100), -100)
	    -- a point is set only once the pilot has corrected there, not
	    -- just by passing through it with auto on (0.0, not 0: JETI Lua
	    -- compares 0.4 == 0 as true)
	    if incT ~= 0.0 then crowConfig.trimCurveUE[crowConfig.trimPoint] = 1 end
	 end

	 if ailCtrl and (swaA == 1) then
	    incT = (autoCrowRate / 10) * ((swl or 0) / 10) * dtLearn / loopRef
	    crowConfig.trimCurveA[crowConfig.trimPoint] =
	       crowConfig.trimCurveA[crowConfig.trimPoint] + incT
	    crowConfig.trimCurveA[crowConfig.trimPoint] =
	       math.max(math.min(crowConfig.trimCurveA[crowConfig.trimPoint], 100), -100)
	    -- a point is set only once the pilot has corrected there, not
	    -- just by passing through it with auto on (0.0, not 0: JETI Lua
	    -- compares 0.4 == 0 as true)
	    if incT ~= 0.0 then crowConfig.trimCurveUA[crowConfig.trimPoint] = 1 end
	 end

	 if crowConfig.trimPoint > crowConfig.centerPoint then

	    highestSetE = crowConfig.centerPoint
	    for i = crowConfig.centerPoint+1, #crowConfig.trimCurveX, 1 do
	       if crowConfig.trimCurveUE[i] ~= 0 then highestSetE = i end
	    end
	    
	    highestSetA = crowConfig.centerPoint
	    for i = crowConfig.centerPoint+1, #crowConfig.trimCurveX, 1 do
	       if crowConfig.trimCurveUA[i] ~= 0 then highestSetA = i end
	    end

	    for i = crowConfig.trimPoint+1, #crowConfig.trimCurveX, 1 do
	       if crowConfig.trimCurveUE[i] == 0 then
		  crowConfig.trimCurveE[i] = crowConfig.trimCurveE[highestSetE]
	       end
	       if crowConfig.trimCurveUA[i] == 0 then
		  crowConfig.trimCurveA[i] = crowConfig.trimCurveA[highestSetA]		  
	       end	       
	    end
	    
	 else -- in one sided mode none of these loops should iterate at all

	    lowestSetE = crowConfig.centerPoint
	    for i = crowConfig.centerPoint-1, 1, -1 do
	       if crowConfig.trimCurveUE[i] ~= 0 then lowestSetE = i end
	    end
	    
	    lowestSetA = crowConfig.centerPoint
	    for i = crowConfig.centerPoint-1, 1, -1 do
	       if crowConfig.trimCurveUA[i] ~= 0 then lowestSetA = i end
	    end

	    for i = crowConfig.trimPoint-1, 1, -1 do
	       if crowConfig.trimCurveUE[i] == 0 then
		  crowConfig.trimCurveE[i] = crowConfig.trimCurveE[lowestSetE]
	       end
	       if crowConfig.trimCurveUA[i] == 0 then
		  crowConfig.trimCurveA[i] = crowConfig.trimCurveA[lowestSetA]		  
	       end	       
	    end	    
	 end
      end

      if (autoAilCtrl or autoEleCtrl) and (elevCtrl or ailCtrl) and ( (swaA == 1) or (swaE == 1) ) then
	 if not autoAnnounce or system.getTimeCounter() - autoAnnounce > 1500 then
	    system.playFile("/" .. appDir .. locale .. "-auto_mix.wav", AUDIO_QUEUE)
	    autoAnnounce = system.getTimeCounter() + 1500
	 end
      end

      if swcVal < crowConfig.trimCurveX[crowConfig.trimPoint] then
	 mixValE = crowConfig.trimCurveE[crowConfig.trimPoint-1] +
	    (crowConfig.trimCurveE[crowConfig.trimPoint] -
		crowConfig.trimCurveE[crowConfig.trimPoint-1]) *
	    (swcVal - crowConfig.trimCurveX[crowConfig.trimPoint-1]) /
	    (crowConfig.trimCurveX[crowConfig.trimPoint] -
		crowConfig.trimCurveX[crowConfig.trimPoint-1])

	 mixValA = crowConfig.trimCurveA[crowConfig.trimPoint-1] +
	    (crowConfig.trimCurveA[crowConfig.trimPoint] -
		crowConfig.trimCurveA[crowConfig.trimPoint-1]) *
	    (swcVal - crowConfig.trimCurveX[crowConfig.trimPoint-1]) /
	    (crowConfig.trimCurveX[crowConfig.trimPoint] -
		crowConfig.trimCurveX[crowConfig.trimPoint-1])
	 
      else
	 tp1 = math.min(crowConfig.trimPoint+1, #crowConfig.trimCurveX)
	 tp0 = tp1 - 1
	 mixValE = crowConfig.trimCurveE[tp0] +
	    (crowConfig.trimCurveE[tp1] - crowConfig.trimCurveE[tp0]) *
	    (swcVal - crowConfig.trimCurveX[tp0]) /
	    (crowConfig.trimCurveX[tp1] - crowConfig.trimCurveX[tp0])

	 mixValA = crowConfig.trimCurveA[tp0] +
	    (crowConfig.trimCurveA[tp1] - crowConfig.trimCurveA[tp0]) *
	    (swcVal - crowConfig.trimCurveX[tp0]) /
	    (crowConfig.trimCurveX[tp1] - crowConfig.trimCurveX[tp0])
	 
      end

      if acvEleCtrl then
	 system.setControl(acvEleCtrl, luaControlMax * mixValE / 100.0, 50)
      end

      if acvAilCtrl then
	 system.setControl(acvAilCtrl, luaControlMax * mixValA / 100.0, 50)
      end      
   else
      -- no main control (cleared in the menu): no offsets
      mixValE, mixValA = nil, nil
      if acvEleCtrl then system.setControl(acvEleCtrl, 0, 50) end
      if acvAilCtrl then system.setControl(acvAilCtrl, 0, 50) end
   end
end

local function xpix(x)
   if not x then return end
   if oneSidedInput then
      return 4 + (x/100) * 140
   else
      return 4 + (x+100)/200 * 140
   end
   
end

local function ypix(y)
   if not y then return end
   return 35 - (y/4)
end

local function teleWindowE()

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
				ypix(crowConfig.trimCurveE[crowConfig.trimPoint]) - lR/2,
				lR, lR)
	 if crowConfig.trimPoint ~= crowConfig.centerPoint then
	    if crowConfig.trimPoint < #crowConfig.trimCurveX then dx = 6 else dx = 9 end
	    if crowConfig.trimPoint == 1 then dx = 3 end 
	    lcd.drawText(xpix(crowConfig.trimCurveX[crowConfig.trimPoint])-dx,55,
			 string.format("%d", crowConfig.trimCurveE[crowConfig.trimPoint]),
			 FONT_MINI)
	    if autoEleCtrl and elevCtrl and (swaE == 1) then -- ele autotrim is on
	       lcd.setColor(255,0,0)
	       lcd.drawText(40,5, lang.auto, FONT_MINI)
	       lcd.setColor(0,0,0)
	    end
	 end
      end
      if mixValE then
	 lcd.drawRectangle(xpix(swcVal) - sR/2 + 1, ypix(mixValE) - sR/2, sR, sR)
	 lcd.drawText(5,5,string.format("%.1f", mixValE), FONT_MINI)
      end
   end

   lcd.drawLine(4,35,144,35)

   if not oneSidedInput then
      lcd.drawLine(74,55,74,15)
   end
   
   if monoChrome then
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveUE[i] == 1 then
	    lcd.setColor(0,0,255)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 3
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveE[i]), iSize)
	 lcd.setColor(0,0,0)
	 if i < #crowConfig.trimCurveX then
	    lcd.drawLine(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveE[i]),
			 xpix(crowConfig.trimCurveX[i+1]), ypix(crowConfig.trimCurveE[i+1]))
	 end
      end
   else
      ren:reset()
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveUE[i] == 1 then
	    lcd.setColor(0,0,255)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 4
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveE[i]), iSize)
	 lcd.setColor(0,0,0)
	 ren:addPoint(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveE[i]))
      end
      ren:renderPolyline(1)
   end
end

local function teleWindowA()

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
				ypix(crowConfig.trimCurveA[crowConfig.trimPoint]) - lR/2,
				lR, lR)
	 if crowConfig.trimPoint ~= crowConfig.centerPoint then
	    if crowConfig.trimPoint < #crowConfig.trimCurveX then dx = 6 else dx = 9 end
	    if crowConfig.trimPoint == 1 then dx = 3 end 
	    lcd.drawText(xpix(crowConfig.trimCurveX[crowConfig.trimPoint])-dx,55,
			 string.format("%d", crowConfig.trimCurveA[crowConfig.trimPoint]),
			 FONT_MINI)
	    if autoAilCtrl and ailCtrl and (swaA == 1) then -- ail autotrim is on
	       lcd.setColor(255,0,0)
	       lcd.drawText(40,5, lang.auto, FONT_MINI)
	       lcd.setColor(0,0,0)
	    end
	 end
      end
      if mixValA then
	 lcd.drawRectangle(xpix(swcVal) - sR/2 + 1, ypix(mixValA) - sR/2, sR, sR)
	 lcd.drawText(5,5,string.format("%.1f", mixValA), FONT_MINI)
      end
   end

   lcd.drawLine(4,35,144,35)

   if not oneSidedInput then
      lcd.drawLine(74,55,74,15)
   end
   
   if monoChrome then
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveUA[i] == 1 then
	    lcd.setColor(0,255,0)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 3
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveA[i]), iSize)
	 lcd.setColor(0,0,0)
	 if i < #crowConfig.trimCurveX then
	    lcd.drawLine(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveA[i]),
			 xpix(crowConfig.trimCurveX[i+1]), ypix(crowConfig.trimCurveA[i+1]))
	 end
      end
   else
      ren:reset()
      for i=1, #crowConfig.trimCurveX, 1 do
	 if crowConfig.trimCurveUA[i] == 1 then
	    lcd.setColor(0,255,0)
	    iSize = 4
	 else
	    lcd.setColor(255,0,0)
	    iSize = 4
	 end
	 lcd.drawCircle(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveA[i]), iSize)
	 lcd.setColor(0,0,0)
	 ren:addPoint(xpix(crowConfig.trimCurveX[i]), ypix(crowConfig.trimCurveA[i]))
      end
      ren:renderPolyline(1)
   end
end

local function destroy()

   local ff

   if acvEleCtrl then system.unregisterControl(acvEleCtrl) end
   if acvAilCtrl then system.unregisterControl(acvAilCtrl) end   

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

end

local function init()

   local devType, emFlag
   local monoDev = {"JETI DC-16", "JETI DS-16", "JETI DC-14", "JETI DS-14"}
   local ff
   local iStart
   local gen2Dev = {"JETI DC-16 II", "JETI DS-16 II", "JETI DC-14 II", "JETI DS-14 II"}
   local ok, cfg
   local lastEle, lastAil
   
   setLanguage()
   
   -- Form autoCrow param file name from model name
   modelFile = appDir .. "C-" .. string.gsub(system.getProperty("Model")..".jsn", " ", "_")
   ff = io.readall(modelFile)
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
   if (not crowConfig.trimCurveX) or (crowConfig.jsnVersion ~= jsnVersion)
   or (crowConfig.tPoints ~= 9) or (crowConfig.centerPoint ~= 1 and crowConfig.centerPoint ~= 5) then
      appMsg(lang.noSave)
      crowConfig = {}
      crowConfig.jsnVersion = jsnVersion
      crowConfig.tPoints = 9
      crowConfig.centerPoint = 5
   end

   oneSidedInput = (crowConfig.centerPoint == 1)
   
   crowCtrl        = system.pLoad("crowCtrl")
   elevCtrl        = system.pLoad("elevCtrl")
   ailCtrl         = system.pLoad("ailCtrl")
   autoEleCtrl     = system.pLoad("autoEleCtrl")
   autoAilCtrl     = system.pLoad("autoAilCtrl")   
   lastEle         = system.pLoad("acvEleCtrl")
   lastAil         = system.pLoad("acvAilCtrl")
   autoCrowRate    = system.pLoad("autoCrowRate", 300)
   autoCrowSens    = system.pLoad("autoCrowSens", 1)
   autoCrowSpacing = system.pLoad("autoCrowSpacing", 1)   
   
   reverseCrow = system.pLoad("reverseCrow", "false")
   reverseCrow = (reverseCrow == "true")

   reverseTrim = system.pLoad("reverseTrim", "false")
   reverseTrim = (reverseTrim == "true")

   announcePoints = system.pLoad("announcePoints", "true")
   announcePoints = (announcePoints == "true")      

   devType, emFlag = system.getDeviceType()

   print(appShort .. ": device type: " .. devType)
   
   --devType = "JETI DS-16"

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
   system.registerTelemetry(1, lang.teleE, 2, teleWindowE) 
   system.registerTelemetry(2, lang.teleA, 2, teleWindowA)   

   -- start searching for free lua controls
   -- fixed for DS-16 to controls 1 and 2

   if monoChrome then
      acvEleCtrl = system.registerControl(1, "Adaptive Mix Value Elevator", "AME")      
      acvAilCtrl = system.registerControl(2, "Adaptive Mix Value Aileron" , "AMA")      
   else
      iStart = 5
      for k,v in ipairs(gen2Dev) do
	 if devType == v then
	    iStart = 1
	    break
	 end
      end
      -- the pilot's mixers use AME and AMA by their Lua control numbers,
      -- so take last session's numbers again if they are still free
      if lastEle then
	 acvEleCtrl = system.registerControl(lastEle, "Adaptive Mix Value Elevator", "AME")
      end
      if lastAil and lastAil ~= acvEleCtrl then
	 acvAilCtrl = system.registerControl(lastAil, "Adaptive Mix Value Aileron" , "AMA")
      end
      local imax = 10
      for i=1,imax,1 do
	 if acvEleCtrl then break end
	 local ii = 1+(iStart+i-2)%10
	 if ii ~= acvAilCtrl and ii ~= lastAil then
	    acvEleCtrl = system.registerControl(ii, "Adaptive Mix Value Elevator", "AME")
	 end
      end
      for i=1,imax,1 do
	 if acvAilCtrl then break end
	 local ii = 1+(iStart+i-2)%10
	 if  ii ~= acvEleCtrl then
	    acvAilCtrl = system.registerControl(ii, "Adaptive Mix Value Aileron" , "AMA")
	 end
      end
      -- another app has a number: that mixer now reads the other app
      if acvEleCtrl and lastEle and lastEle ~= acvEleCtrl then
	 appMsg("AME " .. lang.nowLua .. " " .. acvEleCtrl)
	 print(appShort .. ": AME was Lua " .. lastEle .. ", now Lua " .. acvEleCtrl ..
		  ": check the elevator mixer")
      elseif acvAilCtrl and lastAil and lastAil ~= acvAilCtrl then
	 appMsg("AMA " .. lang.nowLua .. " " .. acvAilCtrl)
      end
      if acvAilCtrl and lastAil and lastAil ~= acvAilCtrl then
	 print(appShort .. ": AMA was Lua " .. lastAil .. ", now Lua " .. acvAilCtrl ..
		  ": check the aileron mixer")
      end
      if acvEleCtrl then system.pSave("acvEleCtrl", acvEleCtrl) end
      if acvAilCtrl then system.pSave("acvAilCtrl", acvAilCtrl) end
   end
   
   if acvEleCtrl then
      print(appShort .. ": AME registered to control " .. acvEleCtrl)
      system.setControl(acvEleCtrl,0,0)      
   else
      print(appShort .. ": Could not register AME control")      
   end

   if acvAilCtrl then
      print(appShort .. ": AMA registered to control " .. acvAilCtrl)
      system.setControl(acvAilCtrl,0,0)      
   else
      print(appShort .. ": Could not register AMA control")      
   end

   if not acvEleCtrl or not acvAilCtrl then
      appMsg(lang.cannotReg)
   end

   print(appShort .. ": gc count " .. collectgarbage("count"))

end

return {init=init, loop=loop, author="DFM/HC", version=tostring(amixVersion),
	name="Adaptive Mixer", destroy=destroy}
