--[[

   -----------------------------------------------------------------------------------------
   DFM-Rscu "rescue/return to home" .. Conceived by Harry Curzon, coded by DFM. Initially 
   copied from DFM-HUD.lua as starting point

   Requires transmitter firmware 5.0 or higher
    
   Developed on DS-24, only tested on DS-24

   -----------------------------------------------------------------------------------------
   DFM-Rscu.lua released under MIT license by DFM 2026
   -----------------------------------------------------------------------------------------

--]]

--luacheck: globals declareGlobal
--luacheck: globals dumpGlobalVars
--luacheck: globals DFM_Rscu_CircleCenter
--luacheck: globals DFM_Rscu_CircleInner
--luacheck: globals DFM_Rscu_CircleOuter

local appName = "DFM-Rscu"
-- bump the suffix (month, day, letter) for each build sent to a tester
local appVersion = "0.6.1223a"

-- message boxes: the app's short name first, since several apps may be
-- running; one centred line, clipped at both ends when too long, so keep
-- the whole text to 26 characters (fits a DS-24), details to print()
local function appMsg(s, t) system.messageBox("Rscu: " .. s, t) end

-- The DS-24 II firmware swaps red and blue when a renderer draws into an
-- image (found with DFM-Maps, Harry 2026-11-21: yellow came out cyan); the
-- emulator draws it right. A real TX has no debug library and the emulator
-- has one, so the ribbon colour is swapped on a real TX only
local swapRB = (debug == nil)
local function setRibbonColor(r, g, b)
   if swapRB then lcd.setColor(b, g, r) else lcd.setColor(r, g, b) end
end
local pathApp = "Apps/"..appName.."/"
local RTH = {}
local buttonText =  {{"-","+","","","Erase"},{"Pt A","Pt B","","",""}}
local buttonSet = 1
local config = {}
local flyingOutbound
local calibrating
--local armed = false
--local everEnabled = false
local lastSec
local announceTime
local lastSwO_on = false
local lastSwC_on = false
local annSeq = 1
local CMULT = 1.33 --circleMax = CMULT * circleMin
local iPindex = 1
local iPMAX
local ixP = {}
local iyP = {}
local Screen = {}
local xmin = {}
local xmax = {}
local ymin = {}
local ymax = {}
local initHalfWid = 500
--local BDALat, BDALng, BDBLat, BDBLng, BDA, BDB, BDZ
local fieldRotation
local pointA
local pointB
local pointZ
local distAB
local greenCircle, redCircle
local pointsToRender = 0
local Fields
local savedRow = 1
local activeSf

local steerMode = {petals=1,racetrack=2,leftright=3}
local turnMode = {left=1,right=2,random=3}
local magVal = {1, 1.4, 2, 2.8, 4}
local magIdx

local rescueOnTime
local rescueOnDelay
local holdTurn
local eleDelay
local ailDelay
local flyingToA
local holdTele
local holdTeleTime
local const = {}
const.ailControl = 3
const.eleControl = 4


--[[
local testLatControl
local testLatTime
local testLatOut
local testLatMin
local testLatMax
local testLatRun
--]]

RTH.sensorLalist = {"..."}
RTH.sensorLslist = {"..."}
RTH.sensorIdlist = {0}
RTH.sensorPalist = {0}
RTH.sensorUnlist = {"-"}
RTH.sensorDplist = {0}
RTH.sensorTylist = {0}

RTH.gpsLalist = {"..."}
RTH.gpsLslist = {"..."}
RTH.gpsIdlist = {0}
RTH.gpsPalist = {0}

RTH.settings = {}
RTH.timers = {}
RTH.switchInfo = {}
RTH.var = {}

RTH.convertStr = {"None", "m to ft", "m/s to mph", "m/s to km/h", "°C to °F", "/1000"}
RTH.convertVal = {{1,0}, {3.28084,0}, {2.23694,0} , {3.6,0}, {1.8,32}, {.001,0}}
RTH.convertUnits = {"-", "ft", "mph", "km/h", "°F", "-"}
local rollVal, pitchVal = 0,0
local ixL = {}
local iyL = {}
local xLast
local yLast
local logret
local logEC = 0
local logAC = 0

local renShape
--local ren = lcd.renderer()

--local barShape = {
--   {-40,-2},
--   {-40,2},
--   {40, 2},
--   {40, -2}
--}


--[[
local homeShape = {
 { 0, -15},
 {-12, 12},
 { 0, 6},
 { 12, 12}
}
--]]

local emflag
local spND
local ppA

local function prefix()
   local pf
   if (emflag == 1) then pf = "" else pf = "/" end
   return pf
end

local function rotateXY(xx, yy, rotation)
   local sinShape, cosShape
   sinShape = math.sin(rotation)
   cosShape = math.cos(rotation)
   return (xx * cosShape - yy * sinShape), (xx * sinShape + yy * cosShape)
end

local function scanGPSFiles(cp, F)
   
   if not cp then -- just scan and return table of fields
      local FF = {}
      local file, fn, ext, ff
      local path = prefix() .. pathApp.."Fields"
      if dir(path) then
	 --print("dir(path) true for")
	 for name, _, _ in dir(path) do
	    _, fn, ext = string.match(name, "(.-)([^/]-)%.([^/]+)$")
	    --print("name, dd, fn, ext", name, dd, fn, ext)
	    if fn and ext then
	       if string.lower(ext) == "gps" then
		  ff = path .. "/" .. fn .. "." .. ext
		  file = io.readall(ff)
		  if not file then
		     print(appName..": gps file error ".. ff)
		  else
		     local ok,dc = pcall(json.decode, file)
		     if ok and type(dc) == "table" and dc.zeroPos and dc.pointA and dc.pointB  then
			table.insert(FF, dc)
		     else
			print(appName.." : bad gps file " .. ff)
		     end
		  end
	       end
	    end
	 end
      else
	 print(appName..": Bad path to dir - "..path)      
      end
      return FF
   else -- look for a match to gps point cp
      local matchDist = 500 -- meters
      local retZ, retA, retB
      for _,v in pairs(F) do
	 local tp = gps.newPoint(v.zeroPos[1], v.zeroPos[2])
	 local gd = gps.getDistance(cp, tp)
	 if gd < matchDist then
	    retZ = gps.newPoint(v.zeroPos[1], v.zeroPos[2])
	    retA = gps.newPoint(v.pointA[1], v.pointA[2])
	    retB = gps.newPoint(v.pointB[1], v.pointB[2])
	 end
      end
      return retZ, retA, retB
   end
end

--Sample file name: R41339N74431W
--Sample json:
--{
--"pointA":[41.33979,-74.43162],
--"pointB":[41.33947,-74.43153],
--"zeroPos":[41.33979,-74.43162]
--}

--[[ -- handled by scan function
local function readGPSFile(fn)
   print("read", fn)
   local jtext = io.readall(fn)
   print("jtext", jtext)
   local dat = json.decode(jtext)
   local field0 = gps.newPoint(dat.zeroPos[1], dat.zeroPos[2])
   local ptA = gps.newPoint(dat.pointA[1], dat.pointA[2])
   local ptB = gps.newPoint(dat.pointB[1], dat.pointB[2])
   print("zero", gps.getString(field0))
   print("A", gps.getString(ptA))
   print("B", gps.getString(ptB))
   return field0, ptA, ptB
end
--]]

local function writeGPSFile(field0, ptA, ptB)
   if not field0 or not ptA or not ptB then return end
   local lat,lng = gps.getValue(field0)
   local ns, ew
   if lat >= 0 then ns = "N" else ns = "S" end
   if lng >= 0 then ew = "E" else ew = "W" end
   local lats = string.format("%04d"..ns, math.floor(math.abs(lat)*1000))
   local lngs = string.format("%04d"..ew, math.floor(math.abs(lng)*1000))
   local fn = "R"..lats..lngs..".gps"
   local dat = {}
   dat.zeroPos = {lat, lng}
   lat,lng = gps.getValue(ptA)
   dat.pointA = {lat, lng}
   lat, lng = gps.getValue(ptB)
   dat.pointB = {lat, lng}
   local jtext = json.encode(dat)
   local ffn = prefix()..pathApp.."Fields/"..fn
   local f = io.open(ffn, "w")
   if not f then return nil end
   io.write(f, jtext, "\n")
   io.close(f)
   return ffn
end

local function clearRibbon(mi)
   if not mi then
      ixP, iyP, iPindex = {}, {}, 1          -- dot trail (non-renderer screens)
      ixL, iyL = {}, {}                      -- last ribbon point per zoom level
      xLast, yLast = nil, nil
      pointsToRender = 0
   end
   if RTH.renderer and config.fullScreenTele ~= 0 then
      if not mi then --no arg passed .. reset them all here, then do lazy repop
	 RTH.ribbon = {} --woof!
	 RTH.renderer = {}
	 collectgarbage()
	 holdTele = #magVal -- holdTele display till all ribbons and images created in loop()
	 holdTeleTime = system.getTimeCounter() + 1000 -- 1 sec ahead
      else
	 if mi >= 1 and mi <= #magVal then
	    RTH.ribbon[mi] = lcd.createImage(Screen.width, Screen.height)
	    if RTH.ribbon[mi] then RTH.renderer[mi] = lcd.renderer(RTH.ribbon[mi]) end
	 end
      end
   end
end

local function setGPSField(zP, ptA, ptB)
   if not zP or not ptA or not ptB then return end
   
   fieldRotation = math.rad(gps.getBearing(ptA, ptB) - 90)
         
   appMsg(string.format("field rotation %d°", math.deg(fieldRotation)))
   -- 60m is distance behind pilot to bottom of screen
   local ptZ = gps.getDestination(ptA, 60, gps.getBearing(ptA, ptB) + 90)
   
   local bb = gps.getBearing(zP, ptZ)
   local dd = gps.getDistance(zP, ptZ)
   local xBottom = dd * math.sin(math.rad(bb))
   local yBottom = dd * math.cos(math.rad(bb))

   xBottom, yBottom = rotateXY(xBottom, yBottom, fieldRotation)

   --print("xBottom, yBottom", xBottom, yBottom)
   
   for i,_ in ipairs(magVal) do
      xmin[i] = xBottom - magVal[i] * initHalfWid
      xmax[i] = xBottom + magVal[i] * initHalfWid
      ymin[i] = yBottom - 80
      ymax[i] = yBottom - 80 + 2 * Screen.height / Screen.width * magVal[i] * initHalfWid
   end

   clearRibbon()
   
   --save this location to a file for next time. filename encodes position not using
   --too many digits of lat and lng ..so should not create too many copies

   pointA = ptA
   pointB = ptB
   pointZ = ptZ
   writeGPSFile(zP, ptA, ptB)
   
end

local function setMag(idx)
   if idx < 1 or idx > #magVal then return end
   ixP = {}
   iyP = {}
   iPindex = 1
end


local function inv(t)
   local rt = {}
   if not t then return rt end
   for k,v in pairs(t) do
      rt[v] = k
   end
   return rt
end

local function drawX(xxp, yyp, d)
   lcd.drawLine(xxp - d, yyp + d, xxp + d, yyp - d)
   lcd.drawLine(xxp - d, yyp - d, xxp + d, yyp + d)
end

local function playNumberCompass(val)
   local ns = string.format("%03d", math.floor(val))
   for digit in string.gmatch(ns, "%d") do
      system.playNumber(tonumber(digit), 0)
   end
end

local function playNumberInt(val)
   system.playNumber(math.floor(val + 0.5), 0)
end


local function mixOut(mix, val)
   if not mix or not val then return 0 end
   local np = #mix.points
   local mg = mix.gain / 100
   if val <= mix.points[1].x / 100 then
      return mg * mix.points[1].y / 100 
   end
   
   if val >= mix.points[np].x / 100 then
      return mg * mix.points[np].y / 100
   end
   
   for i=2,np,1 do
      if val <= mix.points[i].x / 100 then
	 return mg * (mix.points[i-1].y + (mix.points[i].y - mix.points[i-1].y) *
			    (val * 100 - mix.points[i-1].x) / (mix.points[i].x - mix.points[i-1].x)) / 100
      end
   end
   
   return 0 -- should not happen
end

local function xytopixel(x, y, imag)
   local i = magIdx
   if imag then i = imag end
   --if imag then print("imag", imag) end
   local w, h = Screen.width, Screen.height --320, 160
   local ix = w * (x - xmin[i]) / (xmax[i] - xmin[i])
   local iy = h - h * (y - ymin[i]) / (ymax[i] - ymin[i])
   return ix,iy
end

--[[
local function drawTextCenter(x, y, strIn, font)
   local str
   if not strIn then str = "---" else str = strIn end
   local w = lcd.getTextWidth(font, str)
   local h = lcd.getTextHeight(font, str)
   lcd.drawText(x - w/2, y - h/2, str, font)
end

local function ms(ival)
   local val
   if not ival then val = 0 else val = ival / 1000 end
   local sign
   if val > 0 then sign = "+" elseif val < 0 then sign = "-" else sign = " " end
   local aval = math.abs(val)
   local mins = aval // 60
   local secs = math.floor(aval - mins * 60)
   return mins, secs, sign
end
--]]

local function readSensors(tt)
   local sensorLbl = "***"
   local l1, l2, l3
   local GPStype = 9

   tt.sensorLalist = {"..."}
   tt.sensorLslist = {"..."}
   tt.sensorIdlist = {0}
   tt.sensorPalist = {0}
   tt.sensorUnlist = {"-"}
   tt.sensorDplist = {0}
   tt.sensorTylist = {0}
   
   tt.gpsLalist = {"..."}
   tt.gpsLslist = {"..."}
   tt.gpsIdlist = {0}
   tt.gpsPalist = {0}
   
   
   local sn = {lat = "Latitude", lng = "Longitude", hdg = "Heading", alt = "Altitude",
	       roll = "Roll", pitch = "Pitch", yaw = "Yaw"}

   local sensors = system.getSensors()
   for _, sensor in ipairs(sensors) do
      if (sensor.label ~= "") then
	 if sensor.param == 0 then sensorLbl = sensor.label else
	    l1 = string.gsub(sensorLbl, "%W", "")
	    l2 = string.gsub(sensor.label, "%W", "")
	    l3 = string.gsub(sensor.unit, "%W", "")
	    if emflag == 1 then
	       for k,v in pairs(sn) do
		  if l2 == v then
		     tt.settings[k.."Id"] = sensor.id
		     tt.settings[k.."Pa"] = sensor.param
		  end
	       end
	    end
	    if sensor.type ~= GPStype then
	       table.insert(tt.sensorLalist, l1 .. "_" .. l2 .. " [" .. l3 .. "]")
	       table.insert(tt.sensorLslist, sensor.label)	    
	       table.insert(tt.sensorIdlist, sensor.id)
	       table.insert(tt.sensorPalist, sensor.param)
	       table.insert(tt.sensorUnlist, sensor.unit)
	       table.insert(tt.sensorDplist, sensor.decimals)
	       table.insert(tt.sensorTylist, sensor.type)
	    else
	       table.insert(tt.gpsLalist, l1 .. "_" .. l2 .. " [" .. l3 .. "]")
	       table.insert(tt.gpsLslist, sensor.label)	    
	       table.insert(tt.gpsIdlist, sensor.id)
	       table.insert(tt.gpsPalist, sensor.param)
	    end
	 end
      end
   end
end

--[[
local function encdp(dp, val)
   if dp == 2 then
      return string.format("%.2f", val)
   elseif dp == 1 then
      return string.format("%.1f", val)
   else
      return string.format("%.0f", val)
   end
end
--]]

local nsHoldVal
local nsHoldTime
local turnTime

-- The heading computed from GPS points (when no heading sensor is used).
-- EX GPS positions come in 0.001-minute steps (about 1.9 m N-S, 1.4 m E-W
-- here), so two points only a few metres apart give a coarse heading.
-- mode 0: the bearing between points MINHDGDIST (3 m) apart, as before
-- mode 1: every HDGSAMPLEMS, the bearing from the newest earlier point at
--         least dist metres back (a sliding baseline)
-- mode 2: every HDGSAMPLEMS, a least-squares fit of x(t), y(t) over the
--         points back to the first one at least dist metres away
-- Neither looks back more than maxMs: if no point that old is dist away
-- (slow, or turning tightly) the oldest one in maxMs is used if it is at
-- least MINHDGDIST (3 m) away, else the heading is kept. So the baseline
-- is dist metres, or what the model flies in maxMs if that is less.
-- Points are kept as x, y metres from the first one, for HDGKEEPMS at most
-- vref (m/s, 0 = off): below this ground speed the steering is scaled
-- down by groundspeed / vref (not below 0.15). Into a strong wind the
-- course over ground turns airspeed / groundspeed times faster than the
-- nose, so the steering loop's gain goes up by that much; vref near the
-- model's airspeed cancels it. The ground speed is from the same points
-- (over the last 2 s)
local hdgCfg = {mode = 0, dist = 10, maxMs = 3000, vref = 0}

-- Steering (menu "Steering"): 1 = bank angle (from 0.6.1126a), 2 = the
-- Amix/Emix curves as before, with the cruise speed scaling above.
-- The Assist receiver holds a bank angle proportional to the aileron
-- (about 23 deg at full aileron on Harry's Cularis, 2026-11-26 logs), and
-- the course over ground turns at g * tan(bank) / groundspeed whatever the
-- wind. So for a course error err the bank law asks for the bank that
-- turns the course at err / STEERTAU per second:
--    tan(bank) = groundspeed * rad(err) / (STEERTAU * g)
-- Into the wind (low groundspeed) that is a gentle bank, downwind a steep
-- one. The Amix curve gave full aileron for any error over 36 deg, and
-- with about 2 s from aileron to bank and the GPS course about 0.6 s late
-- the course swung +-70 deg into the wind. maxBank (menu "Bank at full
-- aileron") is the Assist's bank at full aileron. The elevator is
-- linear in the aileron: maxElevGain (calibrated at full bank) times
-- |aileron| (0.6.1204a). 1126a used the load factor,
-- (1/cos(bank) - 1) / (1/cos(maxBank) - 1), but that gives only about a
-- quarter of the gain at half aileron, and Harry's 2026-12-04 flight lost
-- most of its height on those partial-bank legs (58 m on one leg)
local steerCfg = {law = 1, maxBank = 23, yawDamp = 0.5}
local STEERTAU = 4       -- s
local STEERMINVG = 3     -- m/s, the groundspeed used when slower or unknown

-- Yaw damping (0.6.1205a, menu "Yaw damping"). Harry's 2026-12-05 logs:
-- into the wind his Cularis's nose (the Assist's Yaw) starts turning 2-2.5
-- s after the bank, then keeps turning after the bank comes off, so the
-- course weaved +-40-77 deg. The bank law alone can't see a turn that is
-- already under way. So the bank is reduced by yawDamp degrees for each
-- deg/s the nose is turning (from the Assist's Yaw telemetry, which every
-- Assist receiver in 2D mode sends). In the SensorE model of his logs
-- (DFM-Rscu/yaw) 1.0 holds course within 3 deg where 1204a weaved +-73,
-- and stays good with turn lags of 0.6-2 s, 50% faster or slower turns and
-- Yaw or GPS 1.5 s late. 0 = off, as 1204a. No Yaw sensor = no damping.
-- From 0.6.1213a the default is 0.5, the most is 1.0, and the damping may
-- ask for at most YAWMAXBANK degrees of bank. Harry's 2026-12-13 logs: the
-- nose turns at about g * tan(bank) / airspeed, only 0.6 s after the bank,
-- so the slower he flies the stronger the damping acts. With 1.0 at 7-8
-- m/s the model rolled +-40 deg every 2 s; with 0.5 (and with 1.0 at
-- 12-13 m/s) it did not. SensorE model: DFM-Rscu/yaw-slow
local yawRate              -- deg/s, nil when unknown
local yawHist = {}         -- {t, v} samples of the Yaw sensor
local YAWSAMPLEMS = 100
local YAWRATEMS = 400      -- the rate is measured over at least this
local YAWDAMPMAX = 10      -- most the menu allows, in tenths
local YAWMAXBANK = 10      -- deg, the most bank the damping may ask for

local function yawUpdate(v, now)
   local h = yawHist
   if not v then
      yawHist = {}; yawRate = nil
      return
   end
   if h[#h] and now - h[#h].t < YAWSAMPLEMS then return end
   h[#h + 1] = {t = now, v = v}
   while #h > 2 and now - h[2].t >= YAWRATEMS do table.remove(h, 1) end
   local o = h[1]
   if #h > 1 and now - o.t >= YAWRATEMS and now - o.t < 4 * YAWRATEMS then
      yawRate = ((v - o.v + 180) % 360 - 180) * 1000 / (now - o.t)
   else
      yawRate = nil
   end
end

-- the bank law (see steerCfg): aileron -1..1 for a course error of
-- steer degrees at groundspeed vg m/s, less the yaw damping
local function bankAileron(steer, vg)
   vg = math.max(vg or 0, STEERMINVG)
   local bank = math.deg(math.atan(vg * math.rad(steer) / (STEERTAU * 9.81)))
   if yawRate then
      local damp = steerCfg.yawDamp * yawRate
      bank = bank - math.max(-YAWMAXBANK, math.min(YAWMAXBANK, damp))
   end
   return math.max(-1, math.min(1, bank / steerCfg.maxBank))
end

-- the up elevator for that aileron: the calibrated gain at full bank,
-- linear in the aileron
local function bankElevator(ail)
   return -RTH.settings.maxElevGain / 100 * math.abs(ail)
end
local hdgHist = {}
local HDGSAMPLEMS = 200
local HDGKEEPMS = 10000

local function histHeading(curPos, now)
   local h = hdgHist
   if not h.origin then h.origin = curPos end
   if h.lastT and now - h.lastT < HDGSAMPLEMS then return nil end
   h.lastT = now
   local d = gps.getDistance(h.origin, curPos)
   local b = math.rad(gps.getBearing(h.origin, curPos))
   local x, y = d * math.sin(b), d * math.cos(b)
   h[#h + 1] = {x = x, y = y, t = now}
   while #h > 1 and now - h[1].t > HDGKEEPMS do table.remove(h, 1) end
   -- ground speed over about 2 s
   for i = 1, #h - 1 do
      if now - h[i].t <= 2000 then
	 local dt = (now - h[i].t) / 1000
	 if dt >= 1 then
	    h.speed = math.sqrt((x - h[i].x)^2 + (y - h[i].y)^2) / dt
	 end
	 break
      end
   end
   if hdgCfg.mode == 0 then return nil end
   -- the newest point at least dist metres back, within maxMs
   local k, oldest
   for i = #h - 1, 1, -1 do
      if now - h[i].t > hdgCfg.maxMs then break end
      oldest = i
      local dx, dy = x - h[i].x, y - h[i].y
      if dx * dx + dy * dy >= hdgCfg.dist * hdgCfg.dist then k = i; break end
   end
   if not k and oldest then
      local dx, dy = x - h[oldest].x, y - h[oldest].y
      if dx * dx + dy * dy >= 9 then k = oldest end
   end
   if not k then return nil end
   if hdgCfg.mode == 1 then
      return math.deg(math.atan(x - h[k].x, y - h[k].y)) % 360
   end
   -- least squares: slopes of x and y against t (seconds from now)
   local n, st, sx, sy, stt, stx, sty = 0, 0, 0, 0, 0, 0, 0
   for i = k, #h do
      local t = (h[i].t - now) / 1000
      local px, py = h[i].x - x, h[i].y - y
      n = n + 1
      st, sx, sy = st + t, sx + px, sy + py
      stt, stx, sty = stt + t * t, stx + t * px, sty + t * py
   end
   local den = n * stt - st * st
   if n < 3 or den <= 0 then return nil end
   local vx, vy = (n * stx - st * sx) / den, (n * sty - st * sy) / den
   return math.deg(math.atan(vx, vy)) % 360
end

local function loopP()
   local now
   local sensor
   local MINHDGDIST = 3
   local MINGPSREADS= 50
   local MINANNDIST = 5
   local SwO, SwC
   local altnow
   
   now = system.getTimeCounter()
   if not lastSec then lastSec = now end
   if not announceTime then announceTime = now end

   --if emflag ~= 0 and system.getTimeCounter() < 0 then
   --   print("system.getTimeCounter() wrapped. Restart emulator", system.getTimeCounter())
   --end

   sensor = system.getSensorByID(RTH.settings.altId, RTH.settings.altPa)
   if sensor and sensor.valid then
      --tele should only report in m but some devices can do other units .. be defensive
      if sensor.unit == "ft" or sensor.unit == "ft." then
	 altnow = sensor.value * 0.3048
      else
	 altnow = sensor.value
      end
      if not RTH.var.startTakeoffAlt then
	 if emflag ~= 0 then
	    RTH.var.startTakeoffAlt = 0
	 else
	    RTH.var.startTakeoffAlt = altnow
	 end
      end
      --print(emflag, altnow, RTH.var.startTakeoffAlt)
      RTH.altitude = altnow - RTH.var.startTakeoffAlt
   end

   --[[
   
   -- using alt to read voltmeter from Assist RX digi out .. reads 0 ot 3.3v
   --print("altnow, testLatOut", altnow, testLatOut)
   local dt
   if altnow then
      if altnow > 0.5 and testLatOut > 0 then
	 testLatOut = -1
	 system.setControl(testLatControl, testLatOut, 0)
	 dt = now - testLatTime
	 print("match > 1.5", dt, testLatMin, testLatMax, testLatRun)
	 testLatTime = now
	 if not testLatMin then testLatMin = dt testLatMax = dt testLatRun = dt end
	 if dt < testLatMin then testLatMin = dt end
	 if dt > testLatMax then testLatMax = dt end
	 testLatRun = testLatRun + (dt - testLatRun)/100
      elseif altnow < 0.5 and testLatOut < 0 then
	 testLatOut = 1
	 system.setControl(testLatControl, testLatOut, 0)
	 dt = now - testLatTime
	 if not testLatMin then testLatMin = dt testLatMax = dt testLatRun = dt end
	 print("match < 1.5", dt)
	 testLatTime = now
	 if dt < testLatMin then testLatMin = dt end
	 if dt > testLatMax then testLatMax = dt end
	 testLatRun = testLatRun + (dt - testLatRun)/100 
      end
   end
   

   --]]
   
   -- read heading here if GPS sensor has one
   local hdg
   
   sensor = system.getSensorByID(RTH.settings.hdgId, RTH.settings.hdgPa)
   if sensor and sensor.valid then
      hdg = sensor.value
   end

   rollVal = 0
   sensor = system.getSensorByID(RTH.settings.rollId, RTH.settings.rollPa)
   if sensor and sensor.valid then
     rollVal = sensor.value
   end
   
   pitchVal = 0
   sensor = system.getSensorByID(RTH.settings.pitchId, RTH.settings.pitchPa)
   if sensor and sensor.valid then
     pitchVal = sensor.value
   end

   sensor = system.getSensorByID(RTH.settings.yawId, RTH.settings.yawPa)
   yawUpdate(sensor and sensor.valid and sensor.value or nil, now)

   local gs = RTH.settings
   local compHdg
   local oldCurPos = RTH.curPos
   if gs.latId ~= 0 and gs.latPa ~= 0 and gs.lngId ~= 0 and gs.lngPa ~= 0 then
      RTH.curPos = gps.getPosition(gs.latId, gs.latPa, gs.lngPa)
      -- in case getPosition does not return nil if sensor lost, go direct:
      local sg = system.getSensorValueByID(gs.latId, gs.latPa)
      if not sg or not sg.valid then RTH.curPos = nil end
      if RTH.curPos then
	 local hh = histHeading(RTH.curPos, now)
	 if hdgCfg.mode ~= 0 then
	    compHdg = hh
	 else
	    if not RTH.lastPos then RTH.lastPos = RTH.curPos end
	    if gps.getDistance(RTH.curPos, RTH.lastPos) > MINHDGDIST then 
	       compHdg = gps.getBearing(RTH.lastPos, RTH.curPos)
	       --print(gps.getDistance(RTH.curPos, RTH.lastPos), compHdg)
	       RTH.lastPos = RTH.curPos
	    end
	 end
      else
	 if oldCurPos and not RTH.curPos then
	    system.stopPlayback(AUDIO_IMMEDIATE)
	    appMsg("GPS signal lost")
	    system.playFile(ppA.."GPSsignallost.wav", AUDIO_IMMEDIATE)
	 end
	 RTH.lastPos = nil
	 hdgHist = {}
	 compHdg = nil
	 RTH.gpsHeading = nil
      end
      local lt, lg = 0, 0
      if RTH.curPos then lt, lg = gps.getValue(RTH.curPos) end
      if RTH.curPos and lt ~= 0 and lg ~= 0 and not RTH.zeroPos then
	 RTH.gpsReads = RTH.gpsReads + 1
      end
      if RTH.gpsReads > MINGPSREADS and not RTH.zeroPos then
	 appMsg("GPS, Alt zero set")
	 --print("DFM-Rscu: GPS and Alt zero set")
	 RTH.zeroPos = RTH.curPos
	 RTH.initPos = RTH.curPos
	 local pz, pa, pb = scanGPSFiles(RTH.zeroPos, Fields)
	 --print("scanGPS ret", pz, pa, pb)
	 if pz and pa and pb then setGPSField(pz, pa, pb) end
	 if altnow then
	    if emflag ~= 0 then
	       RTH.var.startTakeoffAlt = 0
	    else
	       RTH.var.startTakeoffAlt = altnow
	    end
	 end
	 if DFM_Rscu_CircleCenter then
	    DFM_Rscu_CircleCenter = RTH.zeroPos
	    DFM_Rscu_CircleInner = RTH.settings.circleMin
	    DFM_Rscu_CircleOuter = RTH.settings.circleMin * CMULT
	 end
      end
      if RTH.curPos and RTH.zeroPos then
	 RTH.gpsBearingFrom = gps.getBearing(RTH.curPos, RTH.zeroPos)
	 RTH.gpsBearingTo = gps.getBearing(RTH.zeroPos, RTH.curPos)
	 RTH.gpsDistance = gps.getDistance(RTH.curPos, RTH.zeroPos)
	 if hdg then
	    RTH.gpsHeading = hdg
	 else
	    if compHdg then
	       RTH.gpsHeading = compHdg
	    end
	 end
      else
	 RTH.gpsBearingFrom = nil
	 RTH.gpsBearingTo = nil
	 RTH.gpsDistance = nil
      end
   end

   -- read the switch for mixer calibration
   -- getInputsVal returns the switch as evaluated by the TX (honors active position,
   -- inversion etc.) .. getSwitchInfo().value is the raw control position
   if RTH.settings.calSw then
      SwC = system.getInputsVal(RTH.settings.calSw) or -1
   else
      SwC = -1
   end

   local SwC_on = SwC > 0.5
   
   if SwC_on and not lastSwC_on then 
      --system.stopPlayback()
      if RTH.settings.elevInput then
	 appMsg("mixer cal active")
	 system.playFile(ppA .. "mixercalactive.wav", AUDIO_IMMEDIATE)
	 calibrating = true
      else
	 appMsg("no elevator input")
      end
      
   end

   if lastSwC_on and not SwC_on and calibrating == true and RTH.settings.elevInput then -- just turned off
      calibrating = false
      --system.stopPlayback()
      appMsg("mixer cal captured")
      system.playFile(ppA .. "mixercaldone.wav", AUDIO_IMMEDIATE)
      local si = system.getSwitchInfo(RTH.settings.elevInput)
      --print("si", si.label, si.value, si.proportional, si.assigned, si.mode)
      if si and si.proportional and si.assigned then
	 RTH.settings.maxElevGain = -100 * ( si.value)
	 system.pSave("maxElevGain", math.floor(RTH.settings.maxElevGain + 0.5))
	 system.playNumber(RTH.settings.maxElevGain, 0, "%")
      end
   end

   lastSwC_on = SwC_on

   -- read the switch for RTH steering on/off
   if RTH.settings.onoffSw then
      SwO = system.getInputsVal(RTH.settings.onoffSw) or -1
   else
      SwO = -1
   end

   local SwO_on = SwO > 0.5
   
   if SwO_on and not lastSwO_on then
      --system.stopPlayback()
      local parmOK = true
      if not config.Amix or not config.Emix then
	 appMsg("missing parameters")
	 parmOK = false
      end
      
      if RTH.gpsDistance and RTH.gpsDistance > RTH.settings.circleMin * CMULT and parmOK then
	 system.playFile(ppA .. "rthenabled.wav", AUDIO_IMMEDIATE)
	 --system.messageBox(appName..": Rescue enabled")
	 system.playBeep(0, 600, 200)
	 flyingOutbound = false
	 flyingToA = true
	 annSeq = 1
	 announceTime = now
	 --turnTime = now -- not working as intended due to turnon delay .. think more!
	 --set aim point on the bearing to the current a/c position, and twice the circleMax dist
	 --print("setting aimPosOutbound")
	 RTH.aimPosOutbound = gps.getDestination(RTH.zeroPos,
						 RTH.settings.circleMin * CMULT * 2,
						 RTH.gpsBearingTo)

	 RTH.aimPos0 = gps.getDestination(RTH.zeroPos,
						 RTH.settings.circleMin * CMULT,
						 RTH.gpsBearingTo)

	 RTH.aimPosA = gps.getDestination(RTH.aimPos0, RTH.settings.circleMin * CMULT,
					  RTH.gpsBearingTo + 90)
	 RTH.aimPosB = gps.getDestination(RTH.aimPos0, RTH.settings.circleMin * CMULT,
					  RTH.gpsBearingTo - 90)					  
	 RTH.settings.onoff = SwO
	 rescueOnTime = now
      else
	 system.playFile(ppA .. "rthnotenabled.wav", AUDIO_IMMEDIATE)
	 --system.messageBox(appName ..": Rescue NOT enabled. Too close")
	 system.playBeep(4, 600, 200)
      end
   end

   if lastSwO_on and not SwO_on then
      system.playFile(ppA .. "rescuemodeoff.wav", AUDIO_IMMEDIATE)
      --system.messageBox(appName..": Rescue off")
      system.playBeep(3, 600, 200)
      flyingOutbound = false
      flyingToA = true
      RTH.settings.onoff = SwO
   end
   
   lastSwO_on = SwO_on

   -- if enabled, compute and set steering and elev controls
   -- and make announcements

   RTH.settings.steer = 0
   RTH.settings.elev = 0
   local validmix = false

   --local s1,s2,s3

   if calibrating then
      if RTH.settings.steerCtrl and RTH.settings.elevCtrl and config.Amix and config.Emix then
	 system.setControl(RTH.settings.steerCtrl, mixOut(config.Amix,-1), 1000, 1)
	 system.setControl(RTH.settings.elevCtrl, mixOut(config.Emix,0), 1000, 1)
	 validmix = true
      end
   end

   if not rescueOnTime then rescueOnTime = now end --just in case
   
   if (RTH.settings.onoff > 0) and
      (now > (rescueOnTime + 1000*rescueOnDelay)) and
      (not calibrating) then

      --[[
      if RTH.gpsHeading and RTH.gpsBearingFrom and RTH.gpsBearingTo then
	 s1 = (-RTH.gpsHeading + RTH.gpsBearingFrom + 180) % 360 - 180      
	 s2 = (-RTH.gpsHeading + RTH.gpsBearingTo + 180) % 360 - 180
	 s3 = (RTH.gpsHeading  - RTH.gpsBearingFrom + 180) % 360 - 180
	 print(s1,s2,s3)
      end
      --]]

      local holdZero = 1
      
      if RTH.settings.steerCtrl and RTH.settings.steer then

	 if RTH.gpsDistance then

	    if (RTH.settings.circStrat ~= steerMode.leftright) then
	       if RTH.gpsDistance >= RTH.settings.circleMin * CMULT then
		  if flyingOutbound then
		     --system.stopPlayback()
		     system.playFile(ppA .. "turninginbound.wav", AUDIO_IMMEDIATE)
		     system.playBeep(2, 600, 200)
		     --system.messageBox(appName..": Turning inbound")
		     announceTime = now + 2500 -- short delay then announce dist etc
		     turnTime = now		  
		     --annSeq = 1
		  end
		  flyingOutbound = false
	       end
	       
	       if (RTH.gpsDistance < RTH.settings.circleMin) then -- or flyingOutbound == true then
		  if flyingOutbound == false then
		     --system.stopPlayback()
		     system.playFile(ppA .. "turningoutbound.wav", AUDIO_IMMEDIATE)
		     system.playBeep(1, 600, 200)
		     --system.messageBox(appName ..": Turning outbound")
		     announceTime = now + 2500 -- short delay then announce dist etc
		     turnTime = now
		     --holdZero = 0.1
		     --turnTime = now - 1; nsHoldTime = 0 -- no delay on turn outbound
		  end
		  flyingOutbound = true
	       end
	       
	       if RTH.gpsHeading and RTH.gpsBearingFrom and RTH.gpsBearingTo then
		  if not flyingOutbound then
		     RTH.settings.steer = (-RTH.gpsHeading + RTH.gpsBearingFrom + 180) % 360 - 180
		  else
		     if RTH.settings.circStrat == steerMode.petals then
			RTH.settings.steer = (-RTH.gpsHeading + RTH.gpsBearingTo + 180) % 360 - 180
		     else
			RTH.gpsBearingOutbound = gps.getBearing(RTH.curPos, RTH.aimPosOutbound)
			RTH.settings.steer = (-RTH.gpsHeading + RTH.gpsBearingOutbound + 180) % 360 - 180
		     end
		  end
	       end
	    else -- left/right mode
	       if flyingToA then
		  if gps.getDistance(RTH.curPos, RTH.aimPosA) < RTH.settings.circleMin * 0.4 then
		     --system.stopPlayback()
		     system.playFile(ppA .. "turningaround.wav", AUDIO_IMMEDIATE)
		     system.playBeep(2, 600, 200)
		     --system.messageBox(appName..": Turning around")
		     announceTime = now + 2500 -- short delay then announce dist etc
		     --turnTime = now - 1; nsHoldTime = 0 -- no delay on turn
		     turnTime = now		  
		     flyingToA = false
		  end
	       else -- flying to B
		  if gps.getDistance(RTH.curPos, RTH.aimPosB) < RTH.settings.circleMin * 0.4 then
		     --system.stopPlayback()
		     system.playFile(ppA .. "turningaround.wav", AUDIO_IMMEDIATE)
		     system.playBeep(2, 600, 200)
		     --system.messageBox(appName..": Turning around")
		     announceTime = now + 2500 -- short delay then announce dist etc
		     --turnTime = now - 1; nsHoldTime = 0 -- no delay on turn
		     turnTime = now		  
		     flyingToA = true
		  end
	       end

	       if RTH.gpsHeading and RTH.gpsBearingFrom and RTH.gpsBearingTo then
		  if flyingToA then
		     RTH.gpsBearingToA = gps.getBearing(RTH.curPos, RTH.aimPosA)
		     RTH.settings.steer = (-RTH.gpsHeading + RTH.gpsBearingToA + 180) % 360 - 180
		  else
		     RTH.gpsBearingToB = gps.getBearing(RTH.curPos, RTH.aimPosB)
		     RTH.settings.steer = (-RTH.gpsHeading + RTH.gpsBearingToB + 180) % 360 - 180
		  end
	       end
	    end

	    local ns = RTH.settings.steer / 180 -- normalized to [-1..1]

	    -- less steering at low ground speed (see hdgCfg), curve law only
	    if steerCfg.law == 2 and hdgCfg.vref > 0 and hdgHist.speed and hdgHist.speed < hdgCfg.vref then
	       ns = ns * math.max(0.15, hdgHist.speed / hdgCfg.vref)
	    end

	    --hold initial hard turn after turning in or out for 5 secs
	    --so turn does not flipflop

	    if not nsHoldTime then nsHoldTime = 0 end
	    
	    if (RTH.settings.turnDir ~= turnMode.random) and ((turnTime or 0) == now) then
	       if RTH.settings.turnDir == turnMode.left then
		  nsHoldVal = -1 --was ns (could be random) .. left
		  --print("hold -1")
	       else
		  nsHoldVal = 1 -- right
		  --print("hold 1")
	       end
	       nsHoldTime = now + holdZero * holdTurn * 1000
	       --print("set hold", now, now + holdTurn, now < nsHoldTime)
	    end

	    if RTH.settings.turnDir == turnMode.random then nsHoldTime = 0 end
	    
	    if (nsHoldTime ~= 0) and (now <= nsHoldTime) then
	       --print("holding", ns, nsHoldVal, now, nsHoldTime)
	       ns = nsHoldVal
	       RTH.settings.steer = ns * 180
	    else
	       nsHoldTime = 0
	    end
	    if holdZero ~= 1 then print("ns " .. ns) end
	    --print(ns, now, nsHoldTime)
	    if steerCfg.law == 1 and RTH.settings.steerCtrl and RTH.settings.elevCtrl then
	       local ail
	       if nsHoldTime ~= 0 then
		  ail = ns -- the turn hold: full aileron
	       else
		  ail = bankAileron(RTH.settings.steer, hdgHist.speed)
	       end
	       logAC = ail
	       logEC = bankElevator(ail)
	       system.setControl(RTH.settings.steerCtrl, logAC, ailDelay, 1)
	       system.setControl(RTH.settings.elevCtrl, logEC, eleDelay, 1)
	       validmix = true
	    elseif RTH.settings.steerCtrl and RTH.settings.elevCtrl and config.Amix and config.Emix then
	       logEC = RTH.settings.maxElevGain / 100 * mixOut(config.Emix,ns)
	       logAC = mixOut(config.Amix, ns)
	       --print("A,E", mixOut(config.Amix, ns), mixOut(config.Emix, ns)) 
	       system.setControl(RTH.settings.steerCtrl, mixOut(config.Amix,ns), ailDelay, 1)
	       system.setControl(RTH.settings.elevCtrl,
				 RTH.settings.maxElevGain / 100 * mixOut(config.Emix,ns), eleDelay, 1)
	       validmix = true
	    end
	 end

	 --print(now, announceTime, now - announceTime)
	 --RTH.gpsBearingTo - math.deg(fieldRotation)
	 if now > announceTime  then
	    if RTH.gpsDistance and RTH.gpsDistance > MINANNDIST then 
	       if annSeq == 1 then
		  if RTH.gpsBearingTo then
		     system.playFile(ppA .. "bearing.wav", AUDIO_QUEUE)
		     --playNumberInt(RTH.gpsBearingTo)
		     playNumberCompass(((RTH.gpsBearingTo - math.deg(fieldRotation)+360)%360))
		     if math.abs(fieldRotation) < math.rad(0.5) then
			system.playFile(ppA .. "degreestrue.wav", AUDIO_QUEUE)
		     else
			system.playFile(ppA .. "degrees.wav", AUDIO_QUEUE)
		     end
		  end
	       elseif annSeq == 2 then
		  if RTH.gpsDistance then
		     if RTH.settings.distUnits == 1 then --m
			system.playFile(ppA .. "distance.wav", AUDIO_QUEUE)
			playNumberInt(RTH.gpsDistance)
			system.playFile(ppA .. "meters.wav", AUDIO_QUEUE)
		     else
			system.playFile(ppA .. "distance.wav", AUDIO_QUEUE)
			playNumberInt(RTH.gpsDistance * 3.2808)
			system.playFile(ppA .. "feet.wav", AUDIO_QUEUE)
		     end
		  end
	       elseif annSeq == 3 then
		  if RTH.altitude then
		     if RTH.settings.distUnits == 1 then --m
			system.playFile(ppA .. "altitude.wav", AUDIO_QUEUE)
			playNumberInt(RTH.altitude)
			system.playFile(ppA .. "meters.wav", AUDIO_QUEUE)
		     else
			system.playFile(ppA .. "altitude.wav", AUDIO_QUEUE)
			playNumberInt(RTH.altitude * 3.2808)
			system.playFile(ppA .. "feet.wav", AUDIO_QUEUE)
		     end
		  end
	       end
	       announceTime = now + config.annDelay
	       annSeq = annSeq + 1
	       if annSeq > config.annMax then  -- allow empty slots to space anns
		  annSeq = 1
		  system.stopPlayback(AUDIO_IMMEDIATE) -- empty queue in case backed up messages
	       end
	    --else
	       --system.playFile(ppA .. "flyingoutbound.wav", AUDIO_QUEUE)
	       --announceTime = now + config.annDelay * config.annMax
	    end
	 end
      end
   end
   --if for any reason mix was not done, set mix control to 0
   if not validmix then
      if RTH.settings.steerCtrl then system.setControl(RTH.settings.steerCtrl, 0, 0) end
      if RTH.settings.elevCtrl then system.setControl(RTH.settings.elevCtrl, 0, 0) end
      logEC = 0
      logAC = 0
   end

   ---[[
   if RTH.gpsBearingTo and RTH.gpsDistance then

      local x, y, ix, iy
      
      x = RTH.gpsDistance * math.sin(math.rad(RTH.gpsBearingTo))
      y = RTH.gpsDistance * math.cos(math.rad(RTH.gpsBearingTo))
      x, y = rotateXY(x, y, fieldRotation)
      ix, iy = xytopixel(x, y)

      local distXY
      if xLast then
	 distXY = math.sqrt((x-xLast)^2 + (y-yLast)^2)
	 --print("distXY", distXY)
      end

      local newpoint = false
      local dS
      if RTH.renderer then dS = 5 else dS = 20 end
      
      if (not distXY) or (distXY > dS) then -- distXY in meters
	 newpoint =  true
	 ixP[iPindex] = ix
	 iyP[iPindex] = iy
	 if iPindex < iPMAX then
	    iPindex = iPindex + 1
	 else
	    iPindex = 1
	 end
      end

      -- do lazy repop of ribbons and images after clear
      -- no saving of points until done
      
      if holdTele > 0 then
	 if now > holdTeleTime then
	    clearRibbon(#magVal - holdTele + 1)
	    holdTele = holdTele - 1
	    if holdTele > 0 then holdTeleTime = now + 1000 end
	 end
      else
	 local ptr = pointsToRender
	 if RTH.renderer and config.fullScreenTele ~= 0 then
	    if newpoint and pointsToRender < 100 then
	       for i,_ in ipairs(magVal) do
		  local RR = RTH.renderer[i]
		  if pointsToRender == 0 and RR then RR:reset() end
		  ix, iy = xytopixel(x, y, i)
		  if ixL[i] then
		     if pointsToRender == 0 and RR then
			RR:addPoint(ixL[i], iyL[i])
		     end
		     if RR then RR:addPoint(ix, iy) end
		     --RR:renderPolyline(2) -- only in tele function
		  end
		  ixL[i] = ix
		  iyL[i] = iy
	       end
	       pointsToRender = pointsToRender + 1
	       --xLast = x
	       --yLast = y
	       --if pointsToRender > 2 then print("pointsToRender", pointsToRender) end
	    end
	    if pointsToRender == 100 and ptr == 99 then
	       appMsg("path pts dropped")
	    end
	    if pointsToRender >= 100 then
	       for i,_ in ipairs(magVal) do
		  ixL[i] = nil
		  xLast = nil
	       end
	    end
	 end
	 if newpoint then
	    xLast = x
	    yLast = y
	 end
      end
   end
   
   --]]


end

local errCnt = 0
local function loop()
   local s,e = pcall(loopP)
   if not s then
      if RTH.settings.steerCtrl then system.setControl(RTH.settings.steerCtrl, 0, 0) end
      if RTH.settings.elevCtrl then system.setControl(RTH.settings.elevCtrl, 0, 0) end
      errCnt = errCnt + 1
      if errCnt < 5 then 
	 print(appName..": Loop error - "..e)
      end
   end
end


local function keyPress() --(key)
   --if activeSf ~= 2 then return end
   --form.preventDefault()
   ---if key == KEY_ESC or key == KEY_5 then
   --  if RTH.settings.steerCtrl then system.setControl(RTH.settings.steerCtrl, 0, 0) end
   -- if RTH.settings.elevCtrl then system.setControl(RTH.settings.elevCtrl, 0, 0) end      
   --end
end

local function keyPressGPS(key)
   if key == KEY_ENTER and system.setTelemetryButton then
      if buttonSet == 1 then buttonSet = 2 elseif buttonSet == 2 then buttonSet = 1 end
      for b=1,5,1 do
	 system.setTelemetryButton(1, b, buttonText[buttonSet][b], 1)
      end
      return
   end
   
   if buttonSet == 1 then      
      if key == KEY_1 then
	 magIdx = magIdx + 1
	 if magIdx > #magVal then magIdx = #magVal end
	 setMag(magIdx)
      elseif key == KEY_2 then
	 magIdx = magIdx - 1
	 if magIdx < 1 then magIdx = 1 end
	 setMag(magIdx)
      --elseif key == KEY_3 then
	 --RTH.settings.circStrat = RTH.settings.circStrat + 1
	 --if RTH.settings.circStrat > #inv(steerMode) then RTH.settings.circStrat = 1 end
	 --system.pSave("RTHcircStrat", RTH.settings.circStrat)
      --elseif key == KEY_4 then
	 --RTH.settings.turnDir = RTH.settings.turnDir + 1
	 --if RTH.settings.turnDir > #inv(turnMode) then RTH.settings.turnDir = 1 end
	 --system.pSave("RTHturnDir", RTH.settings.turnDir)
      elseif key == KEY_5 then -- Erase ribbon
	 clearRibbon()
	 --print("Erase ribbon")
	 --RTH.ribbon[magIdx] = lcd.createImage(Screen.width, Screen.height)
	 --RTH.renderer[magIdx] = lcd.renderer(RTH.ribbon[magIdx])
      end
   else
      if key == KEY_1 then -- Pt A
	 if emflag == 1 then
	    print("Emulator: BDS Pt A")
	    local BDALat = 41.339794
	    local BDALng = -74.431617
	    pointA = gps.newPoint(BDALat, BDALng)
	 else
	    if not RTH.curPos then
	       appMsg("no GPS position")
	       return
	    end
	    pointA = RTH.curPos
	 end
	 -- reset any prior rotation and offset .. back to initial state but curPos as origin
	 pointB = nil
	 pointZ = nil
	 RTH.zeroPos = pointA
	 if DFM_Rscu_CircleCenter then
	    DFM_Rscu_CircleCenter = RTH.zeroPos
	 end
	 fieldRotation = 0
	 for i,_ in ipairs(magVal) do
	    xmin[i] = - magVal[i] * initHalfWid
	    xmax[i] = magVal[i] * initHalfWid
	    ymin[i] = -Screen.height / Screen.width * magVal[i] * initHalfWid
	    ymax[i] = Screen.height / Screen.width * magVal[i] * initHalfWid
	 end

	 clearRibbon()
	 
      elseif key == KEY_2 then -- Pt B
	 if emflag == 1 then
	    print("Emulator: BDS Pt B")
	    local BDBLat = 41.339474
	    local BDBLng = -74.431536
	    pointB = gps.newPoint(BDBLat, BDBLng)
	 else
	    if not pointA then
	       appMsg("enter Pt A first")
	       return
	    end
	    if not RTH.curPos then
	       appMsg("no GPS position")
	       return
	    end
	    distAB = gps.getDistance(pointA, RTH.curPos)
	    -- assume 5 m along rwy is enough to get a good rotation angle
	    if distAB < 5 then
	       appMsg("too close for Pt B")
	       return
	    end
	    pointB = RTH.curPos
	    RTH.zeroPos = pointA
	    if DFM_Rscu_CircleCenter then
	       DFM_Rscu_CircleCenter = RTH.zeroPos
	    end
	 end
	 
	 if not RTH.curPos then
	    appMsg("no GPS data")
	    return
	 end

	 if not pointA then
	    appMsg("enter Pt A first")
	    return
	 end

	 setGPSField(RTH.zeroPos, pointA, pointB)
	 
      end -- end pointB
   end
end

local function initForm(subform)

   
   activeSf = subform

   local function onoffChanged(value)
      RTH.settings.onoffSw = value
      system.pSave("RTHonoffSw", RTH.settings.onoffSw)
   end

   local function calChanged(value)
      RTH.settings.calSw = value
      system.pSave("RTHcalSw", RTH.settings.calSw)
   end

   local function ecChanged(value)
      local si = system.getSwitchInfo(value)
      --print("si", si.label, si.value, si.proportional, si.assigned, si.mode)
      -- must be plain proportional ("P"): calibration reads getSwitchInfo().value,
      -- which is the evaluated value, so "PC" (0..100%) would scale it and
      -- "PI" (inverted) would flip its sign
      if not si or not si.proportional then
	 appMsg("elevator must be P")
	 RTH.settings.elevInput = nil
	 system.pSave("elevInput", nil)
	 form.reinit(1)
      elseif si.mode and si.mode ~= "P" then
	 appMsg("elev P, not " .. si.mode)
	 RTH.settings.elevInput = nil
	 system.pSave("elevInput", nil)
	 form.reinit(1)
      else
	 RTH.settings.elevInput = value
	 system.pSave("elevInput", value)
      end
   end

   local function egChanged(value)
      RTH.settings.maxElevGain = value
      system.pSave("maxElevGain", value)
   end
   
   if subform == 1 then
      -- the full version: the TX's app list only shows its first 7 characters
      form.setTitle(appName .. " " .. appVersion)

      form.addRow(1)
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       form.reinit(10) end), {label="App Settings", font=FONT_NORMAL})
      ---[[
      form.addRow(1)
      form.addLink((function()
	       savedRow = form.getFocusedRow()
	       form.reinit(11) end), {label="Rescue Settings", font=FONT_NORMAL})
      --]]
      form.addRow(1)
      form.addLink((function()
	       readSensors(RTH)
	       savedRow = form.getFocusedRow()
	       form.reinit(12) end), {label="Telemetry Sensors", font=FONT_NORMAL})
      
      form.addRow(1)
      form.addLink((function()
	       savedRow = form.getFocusedRow()	       
	       form.reinit(13) end), {label="Field Settings", font=FONT_NORMAL})

      if savedRow then
	 --print("setting FocusedRow", savedRow)
	 form.setFocusedRow(savedRow)
      end

   elseif subform == 10 then

      form.addRow(2)
      form.addLabel({label="Rescue mode switch", width=155, font=FONT_NORMAL})
      form.addInputbox(RTH.settings.onoffSw, false, onoffChanged, {alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Mixer calibration switch", width=175, font=FONT_NORMAL})
      form.addInputbox(RTH.settings.calSw, false, calChanged,
		       {width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Elevator control", width=180, font=FONT_NORMAL})   
      form.addInputbox(RTH.settings.elevInput, true, ecChanged,
		       {width=155, font=FONT_NORMAL, alignRight=false})
      
      
      form.addRow(2)
      form.addLabel({label="Elevator mix percentage", font=FONT_NORMAL})   
      form.addIntbox(RTH.settings.maxElevGain, -100, 100, 0, 0, 1, egChanged,
		     {width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Distance units", font=FONT_NORMAL})
      form.addSelectbox({"m", "ft"}, RTH.settings.distUnits, true,
	 (function(i)
	       RTH.settings.distUnits = i
	       system.pSave("RTHdistUnits", RTH.settings.distUnits)
	       return end),
	 {width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(1)
      form.addLink((function()
	       form.reinit(1) end), {label="<<<Back to main menu", font=FONT_NORMAL})
      

   elseif subform == 11 then

      --[[
      form.addRow(2)
      form.addLabel({label="Circling behavior", font=FONT_NORMAL})
      form.addSelectbox(inv(steerMode),
			RTH.settings.circStrat, true,
			(function(i)
			      RTH.settings.circStrat = i
			      system.pSave("RTHcircStrat", RTH.settings.circStrat)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      --]]
      form.addRow(2)
      form.addLabel({label="Preferred turn", font=FONT_NORMAL, width=155})
      form.addSelectbox(inv(turnMode),
			RTH.settings.turnDir, true,
			(function(i)
			      RTH.settings.turnDir = i
			      system.pSave("RTHturnDir", RTH.settings.turnDir)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})

      --[[
      form.addRow(2)
      form.addLabel({label="Rescue On Delay (s)", font=FONT_NORMAL})
      form.addIntbox(rescueOnDelay, 0, 10, 3, 0, 1,
		     (function(x)
			   rescueOnDelay = x
			   system.pSave("rescueOnDelay", x)
			   return end),
		     {width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Init turn hold time (s)", font=FONT_NORMAL})
      form.addIntbox(holdTurn, 0, 10, 3, 0, 1,
		     (function(x)
			   holdTurn = x
			   system.pSave("holdTurn", x)
			   return end),
		     {width=155, font=FONT_NORMAL, alignRight=false})

      --]]
      
      -- steering law (see steerCfg); the cruise speed below only applies
      -- to the curves
      form.addRow(2)
      form.addLabel({label="Steering", font=FONT_NORMAL, width=155})
      form.addSelectbox({"Bank angle", "Curves"}, steerCfg.law, true,
			(function(i)
			      steerCfg.law = i == 2 and 2 or 1
			      system.pSave("steerLaw", steerCfg.law)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})

      form.addRow(2)
      form.addLabel({label="Bank at full ail (deg)", font=FONT_NORMAL, width=180})
      form.addIntbox(steerCfg.maxBank, 5, 60, 23, 0, 1,
		     (function(x)
			   steerCfg.maxBank = x
			   system.pSave("maxBank", x)
			   return end),
		     {width=135, font=FONT_NORMAL, alignRight=false})

      -- degrees of bank per deg/s of nose turn rate, in tenths (10 = 1.0)
      form.addRow(2)
      form.addLabel({label="Yaw damping", font=FONT_NORMAL, width=180})
      form.addIntbox(math.floor(steerCfg.yawDamp * 10 + 0.5), 0, YAWDAMPMAX, 5, 1, 1,
		     (function(x)
			   steerCfg.yawDamp = x / 10
			   system.pSave("yawDamp", x)
			   return end),
		     {width=135, font=FONT_NORMAL, alignRight=false})

      form.addRow(2)
      form.addLabel({label="Heading from GPS", font=FONT_NORMAL, width=155})
      form.addSelectbox({"Points 3 m", "Fit 6 m"}, hdgCfg.mode == 2 and 2 or 1, true,
			(function(i)
			      hdgCfg.mode = i == 2 and 2 or 0
			      system.pSave("hdgMethod", i)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})

      -- cruise speed: kept in km/h, shown in mph with distance units ft;
      -- 0 = off (full steering at any ground speed)
      local mph = RTH.settings.distUnits == 2
      local kmh = math.floor(hdgCfg.vref * 3.6 + 0.5)
      form.addRow(2)
      form.addLabel({label = mph and "Cruise speed (mph)" or "Cruise speed (km/h)",
		     font=FONT_NORMAL, width=180})
      form.addIntbox(mph and math.floor(kmh / 1.609344 + 0.5) or kmh, 0, 500, 0, 0, 1,
		     (function(x)
			   local k = mph and math.floor(x * 1.609344 + 0.5) or x
			   hdgCfg.vref = k / 3.6
			   system.pSave("cruiseKmh", k)
			   return end),
		     {width=135, font=FONT_NORMAL, alignRight=false})

      form.addRow(2)
      form.addLabel({label="Elev ctl delay/avg (ms)", font=FONT_NORMAL})
      form.addIntbox(eleDelay, 0, 20000, 2, 0, 1,
		     (function(x)
			   eleDelay = x
			   system.pSave("eleDelay", x)
			   return end),
		     {width=155, font=FONT_NORMAL, alignRight=false})

      form.addRow(2)
      form.addLabel({label="Ail ctl delay/avg (ms)", font=FONT_NORMAL})
      form.addIntbox(ailDelay, 0, 20000, 2, 0, 1,
		     (function(x)
			   ailDelay = x
			   system.pSave("ailDelay", x)
			   return end),
		     {width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(1)
      form.addLink((function()
	       form.reinit(1) end), {label="<<<Back to main menu", font=FONT_NORMAL})
      
   elseif subform == 12 then

      local latsel = 0
      local lngsel = 0
      for k = 1, #RTH.gpsLalist do
	 if (RTH.gpsIdlist[k] == RTH.settings.latId) and
	    (RTH.gpsPalist[k] == RTH.settings.latPa) then
	    latsel = k
	 end
	 if (RTH.gpsIdlist[k] == RTH.settings.lngId) and
	    (RTH.gpsPalist[k] == RTH.settings.lngPa) then
	    lngsel = k
	 end	 
      end

      local hdgsel = 0
      local rollsel = 0
      local pitchsel = 0
      local yawsel = 0

      local altsel = 0
      for k = 1, #RTH.sensorLalist do
	 if (RTH.sensorIdlist[k] == RTH.settings.altId) and
	    (RTH.sensorPalist[k] == RTH.settings.altPa) then
	    altsel = k
	 end
	 if (RTH.sensorIdlist[k] == RTH.settings.hdgId) and
	    (RTH.sensorPalist[k] == RTH.settings.hdgPa) then
	    hdgsel = k
	 end
	 ---[[
	 if (RTH.sensorIdlist[k] == RTH.settings.rollId) and
	    (RTH.sensorPalist[k] == RTH.settings.rollPa) then
	    rollsel = k
	 end
	 if (RTH.sensorIdlist[k] == RTH.settings.yawId) and
	    (RTH.sensorPalist[k] == RTH.settings.yawPa) then
	    yawsel = k
	 end
	 if (RTH.sensorIdlist[k] == RTH.settings.pitchId) and
	    (RTH.sensorPalist[k] == RTH.settings.pitchPa) then
	    pitchsel = k
	 end
	 --]]
      end

      form.addRow(2)
      form.addLabel({label="GPS Lat Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.gpsLalist, latsel, true,
			(function(i)
			      RTH.settings.latId = RTH.gpsIdlist[i]
			      RTH.settings.latPa = RTH.gpsPalist[i]
			      system.pSave("RTHlatId", RTH.settings.latId)
			      system.pSave("RTHlatPa", RTH.settings.latPa)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="GPS Lng Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.gpsLalist, lngsel, true,
			(function(i)
			      RTH.settings.lngId = RTH.gpsIdlist[i]
			      RTH.settings.lngPa = RTH.gpsPalist[i]			      
			      system.pSave("RTHlngId", RTH.settings.lngId)
			      system.pSave("RTHlngPa", RTH.settings.lngPa)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      
      -- optional: the GPS receiver's course over ground, if it sends one.
      -- Without it Rscu computes the heading from GPS points 3 m apart,
      -- which is coarse at low ground speed (EX positions are 0.001' steps)
      form.addRow(2)
      form.addLabel({label="Heading Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.sensorLalist, hdgsel, true,
			(function(i)
			      RTH.settings.hdgId = RTH.sensorIdlist[i]
			      RTH.settings.hdgPa = RTH.sensorPalist[i]
			      system.pSave("RTHhdgId", RTH.settings.hdgId)
			      system.pSave("RTHhdgPa", RTH.settings.hdgPa)			   
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Altitude Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.sensorLalist, altsel, true,
			(function(i)
			      RTH.settings.altId = RTH.sensorIdlist[i]
			      RTH.settings.altPa = RTH.sensorPalist[i]
			      system.pSave("RTHaltId", RTH.settings.altId)
			      system.pSave("RTHaltPa", RTH.settings.altPa)			   
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      ---[[
      form.addRow(2)
      form.addLabel({label="Roll Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.sensorLalist, rollsel, true,
			(function(i)
			      RTH.settings.rollId = RTH.sensorIdlist[i]
			      RTH.settings.rollPa = RTH.sensorPalist[i]
			      system.pSave("RTHrollId", RTH.settings.rollId)
			      system.pSave("RTHrollPa", RTH.settings.rollPa)			   
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      
      form.addRow(2)
      form.addLabel({label="Pitch Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.sensorLalist, pitchsel, true,
			(function(i)
			      RTH.settings.pitchId = RTH.sensorIdlist[i]
			      RTH.settings.pitchPa = RTH.sensorPalist[i]
			      system.pSave("RTHpitchId", RTH.settings.pitchId)
			      system.pSave("RTHpitchPa", RTH.settings.pitchPa)			   
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})

      -- the Assist's yaw angle, for the yaw damping (Rescue Settings)
      form.addRow(2)
      form.addLabel({label="Yaw Sensor", font=FONT_NORMAL})
      form.addSelectbox(RTH.sensorLalist, yawsel, true,
			(function(i)
			      RTH.settings.yawId = RTH.sensorIdlist[i]
			      RTH.settings.yawPa = RTH.sensorPalist[i]
			      system.pSave("RTHyawId", RTH.settings.yawId)
			      system.pSave("RTHyawPa", RTH.settings.yawPa)
			      return end),
			{width=155, font=FONT_NORMAL, alignRight=false})
      --]]
      form.addRow(1)
      form.addLink((function()
	       form.reinit(1) end), {label="<<<Back to main menu", font=FONT_NORMAL})

   elseif subform == 13 then
      form.addRow(2)
      local font
      if Screen.width == 320 then font = FONT_MINI else font = FONT_NORMAL end
      
      form.addLabel({label="Min Circling Dist (m)", font=font})
      form.addIntbox(RTH.settings.circleMin, 0, 10000, 100, 0, 1,
		     (function(x)
			   RTH.settings.circleMin = x
			   system.pSave("circleMin", x)
			   if DFM_Rscu_CircleInner and DFM_Rscu_CircleOuter then
			      DFM_Rscu_CircleInner = x
			      DFM_Rscu_CircleOuter = x * CMULT
			   end
			   return end),
		     {width=155, font=font, alignRight=false})

      --[[
      form.addRow(2)
      form.addLabel({label="Map zoom level", font=FONT_NORMAL})
      form.addIntbox(magIdx, 1, #magVal, 1, 0, 1,
		     (function(x)
			   magIdx = x
			   system.pSave("magIdx", magIdx)
			   return end),
		     {width=155, font=font, alignRight=false})
      --]]
      form.addRow(1)
      form.addLink((function()
	       local save = buttonSet
	       buttonSet = 2
	       keyPressGPS(KEY_1)
	       buttonSet = save
	       form.reinit(13) end), {label="Set Point A", font=font})
      
      form.addRow(1)
      form.addLink((function()
	       local save = buttonSet
	       buttonSet = 2
	       keyPressGPS(KEY_2)
	       buttonSet = save
	       form.reinit(13) end), {label="Set Point B", font=font})
      
      form.addRow(1)
      form.addLink((function()
	       form.reinit(1) end), {label="<<<Back to main menu", font=font})
   end
end

local function drawShape(col, row, shape, rotation, mag)
   local sinShape = math.sin(rotation)
   local cosShape = math.cos(rotation)
   renShape:reset()
   for _, point in ipairs(shape) do
      renShape:addPoint(
	 col + mag*(point[1] * cosShape - point[2] * sinShape + 0.5),
	 row + mag*(point[1] * sinShape + point[2] * cosShape + 0.5)
      )
   end
   renShape:renderPolygon()
end

local function drawLine(col, row, shape, rotation, lw)
   local sinShape = math.sin(rotation)
   local cosShape = math.cos(rotation)
   renShape:reset()
   for _, point in ipairs(shape) do
      renShape:addPoint(
	 col + (point[1] * cosShape - point[2] * sinShape + 0.5),
	 row + (point[1] * sinShape + point[2] * cosShape + 0.5)
      )
   end
   renShape:renderPolyline(lw)
end

local function printForm()

   local font

   if Screen.width == 320 then font = FONT_MINI else font = FONT_NORMAL end

   local h = lcd.getTextHeight(font)

   if pointsToRender > 2 then
      lcd.drawText(10, Screen.height - 3*h, "Flight points cached: "..pointsToRender.."/100", font)
   end

   if activeSf == 13 then 
      if RTH.curPos then
	 local lt, lg = gps.getValue(RTH.curPos)
	 lcd.drawText(10, Screen.height - 7*h, string.format("Current: (%.5f°,%.5f°)", lt, lg), font)
      end
      if pointA then
	 local lt, lg = gps.getValue(pointA)
	 lcd.drawText(10, Screen.height - 6*h, string.format("Point A:  (%.5f°,%.5f°)", lt, lg), font)
      else
	 lcd.drawText(10, Screen.height - 6*h, "Point A not set", font)	 
      end
      if pointB then
	 local lt, lg = gps.getValue(pointB) 
	 lcd.drawText(10, Screen.height - 5*h, string.format("Point B:  (%.5f°,%.5f°)", lt, lg), font)
      else
	 lcd.drawText(10, Screen.height - 5*h, "Point B not set", font)
      end
      if pointA and RTH.curPos then
	 local pp
	 if pointB then pp = pointB else pp = RTH.curPos end
	 local dd = gps.getDistance(pointA, pp)
	 local bb = gps.getBearing(pointA, pp)
	 lcd.drawText(10, Screen.height - 4*h,
		      string.format("A->B  %.1fm %d°  Field rotation %.1f°", dd, bb, bb - 90),
		      font)
      end
   end
end

local function destroy()
   if RTH.settings.steerCtrl then system.setControl(RTH.settings.steerCtrl, 0, 0) end
   if RTH.settings.elevCtrl then system.setControl(RTH.settings.elevCtrl, 0, 0) end
   system.unregisterControl(const.ailControl)
   system.unregisterControl(const.eleControl)
end


local function printTeleMix()

   if not config.Amix or not config.Emix then
      lcd.drawText(5,20, "No Ail or Ele mix curves")
      return
   end
   
   local x0,y0 = Screen.width - 100, 5
   local xl, yl = 1.23*80, 80
   local min, max = -100, 100
   
   local function xp(val)
      return x0 + xl * (val - min) / (max - min)
   end

   local function yp(val)
      return 130  - (y0 + yl * (val - min) / (max - min))
   end
   
   if not RTH.settings.steerCtrl or not RTH.settings.steer then
      lcd.drawText(5, 20, "No steering Control", FONT_NORMAL)
      return
   end

   --print("steer", RTH.settings.steer)
   local ns = RTH.settings.steer / 180.0
   local am = mixOut(config.Amix, ns)
   local em = RTH.settings.maxElevGain / 100 * mixOut(config.Emix, ns)

   lcd.setColor(0,0,255)
   lcd.drawCircle(xp(ns * 100), yp(am * 100), 4)
   for i=2,#config.Amix.points,1 do
      lcd.drawLine(xp(config.Amix.points[i-1].x), yp(config.Amix.points[i-1].y),
		   xp(config.Amix.points[i].x), yp(config.Amix.points[i].y))
      lcd.setColor(0,0,255)
   end

   lcd.setColor(255,0,0)
   drawX(xp(ns * 100), yp(em * 100), 4)
   for i=2,#config.Emix.points,1 do
      lcd.setColor(255,0,0)
      lcd.drawLine(xp(config.Emix.points[i-1].x),
		   yp(RTH.settings.maxElevGain / 100 * config.Emix.points[i-1].y),
		   xp(config.Emix.points[i].x),
		   yp(RTH.settings.maxElevGain / 100 * config.Emix.points[i].y))
   end

end

local function printTeleAH()

   --local xc = 50
   --local dx = 40

   local hLineShape = {
      {-40,0},
      {40,0}
   }

   local vLineShape = {
      {-40,-30},
      {-40, 30}
   }

   local hDashShape = {
      {-40, 0},
      {-30, 0}
   }
   local pitch = pitchVal or 0 -- system.getInputs("P2") * 90 -- pitchVal or 0 
   local roll = rollVal or 0 --system.getInputs("P3") * 180 -- rollVal or 0

   --print(roll)
   --print(pitch)
   drawLine(50, 85, hLineShape, math.rad(roll), 2)
   drawLine(50, 85, hLineShape, 0, 1)
   drawLine(50, 85, vLineShape, 0, 1)
   drawLine(50, 85 - pitch, hDashShape, 0, 2)
   
end

--[[
local function printTeleAHFancy()
   
   local HP = require 'DFM-Rscu/hp1345a'
   local function drawPitch(rr, roll, pitch, pitchR, radAH, X0, Y0, scl)

      local XH,YH,X1,X2,X3,Y1,Y2,Y3,X4,Y4
      local pp, pps
      local xxx = 70
      local XHS = 18 * radAH / xxx
      local  XHL = 40 * radAH / xxx
      local  scale = scl * radAH / xxx
      
      local sinRoll = math.sin(math.rad(-roll))
      local cosRoll = math.cos(math.rad(-roll))
      local delta = pitch % 15    
      --local ren = lcd.renderer()
      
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
	    rr:reset()
	    rr:addPoint(X0 + radAH + X1, Y0 + radAH + Y1)
	    rr:addPoint(X0 + radAH + X2, Y0 + radAH + Y2)
	    if (XH == XHL) then
	       rr:renderPolyline(2)
	    else
	       rr:renderPolyline(1)
	    end
	    
	    if (XH == XHS) then
	       HP.drawHP1345A(rr, X0 + radAH + X3, Y0 + radAH + Y3, pps, scale,
			      math.rad(roll), 2);
	       HP.drawHP1345A(rr, X0 + radAH + X4, Y0 + radAH + Y4, pps, scale,
			      math.rad(roll), 2);
	    end
	 end
	 i = i + 15
      until i >= 45 + delta
   end

   
   local pitch = pitchVal or 0 -- system.getInputs("P2") * 90 -- pitchVal or 0 
   local roll = rollVal or 0 --system.getInputs("P3") * 180 -- rollVal or 0
   --183
   local rowAH = 150 / 2 - 20; --widget.width / 2 - 20;
   local radAH = 150 / 2 - 20; --widget.width / 2 - 20;
   local pitchR = radAH / 25;

   local tanRoll
   local cosRoll
   
   local dPitch_1
   local dPitch_2

   local X0, Y0, X1, Y1, Y2, YH
   --local ren = lcd.renderer()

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
   --X0 160 Y0 79
   X0 = 50 - radAH --widget.x0 - radAH
   Y0 = 90 - radAH --widget.y0 - radAH
   lcd.setClipping(X0, Y0, 2 * radAH, 2 * radAH)
   X0 = 0
   Y0 = 0
   -- draw sky over entire box
   lcd.setColor(0,0,255)
   --lcd.setColor(widget.rgbSkyColor.r, widget.rgbSkyColor.g, widget.rgbSkyColor.b)
   lcd.drawFilledRectangle(X0, Y0, 2 * radAH + 1, 2 * radAH + 1);

   lcd.setColor(210,105,30)
   --lcd.setColor(widget.rgbLandColor.r, widget.rgbLandColor.g, widget.rgbLandColor.b)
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
   drawPitch(ren, roll, pitch, pitchR, radAH, X0, Y0, 0.5);
   
   lcd.resetClipping()

end
--]]

local function printTeleStatusP(w,h)

   -- Note: for two-box size: w = 223, h = 252 for 24-II, w = 151, h = 69 for legacy color TXs
   --           one-box size: w = 223, h =  55 for 24-II, w = 151, h = 24 for legacy color TXs
   
   if not RTH.gpsBearingTo then
      lcd.drawText(20, h/2-10, "No GPS Bearing")
      return
   end

   local font
   if h <= 24 then font = FONT_MINI else font = FONT_NORMAL end

   if h > 24 then
      lcd.drawText(21-lcd.getTextWidth(FONT_MINI, "N") / 2,
		   12 + 4 - lcd.getTextHeight(FONT_MINI, "N") / 2,
		   "N", FONT_MINI)
      
      drawShape(20, 12+4, config.arrow, -fieldRotation, 1)
      lcd.drawCircle(20, 12+4, 9)
   end
   
   local x00, y00
   x00 = spND == 1 and 20 or 10
   y00 = spND == 1 and 30 or 20

   if h <= 24 then y00 = 15 end
   lcd.drawText(x00, h - y00,
		string.format("Alt: %dm   Dist: %3dm",
			      (RTH.altitude or 0), (RTH.gpsDistance or 0)),
		font)

   local rb = math.floor(RTH.gpsBearingTo - math.deg(fieldRotation) + 0.5)
   rb = (rb + 360) % 360
   if rb == 0 or rb == 180 then
      lcd.setColor(0,0,0)
   elseif rb > 0 and rb < 180 then
      lcd.setColor(34,139,34)
   elseif rb > 180 and rb < 360 then
      lcd.setColor(255,0,0)
   end

   local x0
   x0 = spND == 1 and 18 or 18
   local y0
   y0 = spND == 1 and 18 or -2

   if h <= 55 and spND == 1 then
      y0 = -28
   end

   if h <= 24 then y0 = -12 end   
   local cc = math.deg(math.abs(fieldRotation)) < 0.5 and "T" or "R"
   lcd.drawText(w/2-x0, h/2 + y0, string.format("%.3d°"..cc,
		(RTH.gpsBearingTo - math.deg(fieldRotation)+360)%360),
		font)

   if RTH.settings.onoff < 0 then
      if redCircle then lcd.drawImage(w-30, 8, redCircle) end
   else
      if greenCircle then lcd.drawImage(w-30, 8, greenCircle) end
   end

   local mag
   
   mag = spND == 1 and 1.5 or 0.6
   lcd.setColor(0,0,255)
   local ofst
   ofst = spND == 1 and 25 or 15

   if math.deg(math.abs(fieldRotation)) < 0.5 then
      lcd.setColor(255,153,0)
   else
      lcd.setColor(0,0,255)
   end

   if h > 55 then
      drawShape(w/2, h/2 - ofst, config.homeshape,
		math.rad(RTH.gpsBearingTo) - fieldRotation, mag)
   end

   -- can render to image in this tele window or the full screen .. so long as one of them
   -- is on screen it keeps the image updated

   lcd.setColor(0,0,255)
   if RTH.renderer then
      if pointsToRender > 0 and holdTele == 0 then
	 setRibbonColor(0,0,255)   -- into the ribbon images
	 for i,_ in ipairs(magVal) do
	    local RR = RTH.renderer[i]
	    if RR then RR:renderPolyline(2) end
	 end
	 lcd.setColor(0,0,255)
	 pointsToRender = 0
      end
   end
end


local errCntS = 0
local function printTeleStatus(w,h)
   --print("$", w,h)
   local s,e = pcall(printTeleStatusP, w, h)
   if not s then
      errCntS = errCntS + 1
      if errCntS < 5 then 
	 print(appName..": Tele Status Error - "..e)
      end
   end
end

--local count = 0

local function printTeleGPSP(w,h)

   if not RTH.gpsBearingTo then
      lcd.drawText(5,5, "No GPS signal")
      return
   end

   printTeleAH(w,h)
   printTeleMix(w,h)

   local x, y, ix, iy, ix0, iy0

   lcd.setColor(255,0,0)

   ix0, iy0 = xytopixel(0, 0)
   local rc = Screen.width * RTH.settings.circleMin / (xmax[magIdx] - xmin[magIdx])
   lcd.drawCircle(ix0, iy0, rc)
   lcd.setColor(0,0,255)
   lcd.drawCircle(ix0, iy0, rc * CMULT)
   
   lcd.setColor(0,0,0)

   local function plotGPS(p1, p2, r)
      local bb, dd, xx, yy, iix, iiy
      bb = gps.getBearing(p1,p2)
      dd = gps.getDistance(p1,p2)
      xx = dd * math.sin(math.rad(bb))
      yy = dd * math.cos(math.rad(bb))
      xx,yy = rotateXY(xx, yy, fieldRotation)
      iix, iiy = xytopixel(xx, yy)
      local rad = 3
      if r then rad = r end
      drawX(iix, iiy, rad)
      lcd.drawCircle(iix, iiy, rad+1)
   end
   
   if (RTH.settings.circStrat == steerMode.racetrack or RTH.settings.circStrat == steerMode.leftright) 
      and RTH.aimPosOutbound and RTH.zeroPos and RTH.aimPosA and RTH.aimPosB then

      plotGPS(RTH.zeroPos, RTH.aimPosOutbound, 5)
      plotGPS(RTH.zeroPos, RTH.aimPosA)
      plotGPS(RTH.zeroPos, RTH.aimPosB)

      if pointA then lcd.setColor(255,0,0) plotGPS(RTH.zeroPos, pointA) end
      if pointB then lcd.setColor(0,255,0) plotGPS(RTH.zeroPos, pointB) end
      if pointZ then lcd.setColor(0,0,255) plotGPS(RTH.zeroPos, pointZ) end
      
   end

   if not RTH.gpsHeading or not RTH.gpsDistance or not RTH.gpsBearingTo then return end
   
   lcd.setColor(0,0,255)
   
   if RTH.renderer and RTH.ribbon and config.fullScreenTele ~= 0 then
      if holdTele == 0 then
	 if pointsToRender > 0 then
	    setRibbonColor(0,0,255)   -- into the ribbon images
	    for i,_ in ipairs(magVal) do
	       local RR = RTH.renderer[i]
	       if RR then RR:renderPolyline(2) end
	    end
	    lcd.setColor(0,0,255)
	    pointsToRender = 0
	 end
	 if RTH.ribbon[magIdx] then lcd.drawImage(0,0,RTH.ribbon[magIdx]) end
      else
	 if redCircle then lcd.drawImage(w-30, 8, redCircle) end	 
      end
   else
      --print("not renderer", #ixP, ixP[1], iyP[1])
      for i=1, #ixP, 1 do
	 lcd.drawCircle(ixP[i], iyP[i], 1)
      end
   end

   --[[
   if RTH.renderer then
      lcd.drawImage(0,0,RTH.ribbon[magIdx])
   else
      lcd.setColor(0,0,0)
      for i=1, #ixP, 1 do
	 --if i == 1 then print("Loop 1", ixP[1]) end
	 lcd.drawCircle(ixP[i], iyP[i], 1)
      end
   end
   --]]
   
   x = RTH.gpsDistance * math.sin(math.rad(RTH.gpsBearingTo))
   y = RTH.gpsDistance * math.cos(math.rad(RTH.gpsBearingTo))
   x,y = rotateXY(x, y, fieldRotation)
   ix, iy = xytopixel(x, y)

   
   if RTH.settings.onoff < 1 then
      lcd.setColor(0,255,0)
   else
      if flyingOutbound then lcd.setColor(255,0,0) else lcd.setColor(0,0,255) end
   end

   local mag = 1.8
   if not RTH.renderer then mag = 1.2 end
   
   drawShape(ix,iy, config.Glider, math.rad(RTH.gpsHeading or 0) - fieldRotation, mag) 

   lcd.setColor(0,0,0)
   ix0 , iy0 = xytopixel(0, 0)
   lcd.drawCircle(ix0, iy0, 2)
   
   lcd.drawText(40, 5, string.format("[%d,%d,%d,%d]   steer: %s  turn: %s",
				      math.floor(xmin[magIdx] + 0.5),
				      math.floor(xmax[magIdx] + 0.5),
				      math.floor(ymin[magIdx] + 0.5),
				      math.floor(ymax[magIdx] + 0.5),
				      inv(steerMode)[RTH.settings.circStrat],
				      inv(turnMode)[RTH.settings.turnDir]), FONT_MINI)

   lcd.drawText(70, Screen.height - 25,
		string.format("D: %dm", RTH.gpsDistance), FONT_MINI)
   local cc = math.deg(math.abs(fieldRotation)) < 0.5 and "T" or "R"
   lcd.drawText(Screen.width - 100, Screen.height - 25,
		string.format("B: %.3d°"..cc,
			      (RTH.gpsBearingTo - math.deg(fieldRotation)+360) % 360),
		FONT_MINI)

   lcd.drawText(0, Screen.height - 25, string.format("CPU %d%%", system.getCPU()), FONT_MINI)

   lcd.drawText(21-lcd.getTextWidth(FONT_MINI, "N") / 2,
		12 + 4 - lcd.getTextHeight(FONT_MINI, "N") / 2,
		"N", FONT_MINI)
   drawShape(20, 12+4, config.arrow, -fieldRotation, 1)
   lcd.drawCircle(20, 12+4, 9)

   if RTH.renderer then -- only display on 24-II, not enough space on smaller screen
      if math.deg(math.abs(fieldRotation)) < 0.5 then
	 lcd.setColor(255,153,0)
      else
	 lcd.setColor(0,0,255)
      end
      
      drawShape(Screen.width - 60, Screen.height - 60, config.homeshape,
		math.rad(RTH.gpsBearingTo) - fieldRotation,0.8)
   end
end

local errCntT = 0
local function printTeleGPS()
   --print("$", w,h)
   local s,e = pcall(printTeleGPSP, Screen.width, Screen.height)
   if not s then
      errCntT = errCntT + 1
      if errCntT < 5 then 
	 print(appName..": Tele error - "..e)
      end
   end
end

local function logfileCB(jdx)
   --print("logfileCB", jdx)
   local idx
   for i=1,#logret,1 do
      if jdx == logret[i] then idx = i end
   end
   --print("idx", idx)
   if idx == 1 then
      --print("log gpsBearingFrom", math.floor((RTH.gpsBearingFrom or 0) + 0.5))
      return math.floor((RTH.gpsBearingFrom or 0) + 0.5)
   elseif idx == 2 then
      --print("log gpsBearingTo", math.floor((RTH.gpsBearingTo or 0) + 0.5))
      return math.floor((RTH.gpsBearingTo or 0) + 0.5)
   elseif idx == 3 then
      --print("log gpsDistance", math.floor(10 * (RTH.gpsDistance or 0) + 0.5))
      return math.floor(10 * (RTH.gpsDistance or 0) + 0.5), 1
   elseif idx == 4 then
      --print("log gpsHeading", math.floor((RTH.gpsHeading or 0) + 0.5))
      return math.floor((RTH.gpsHeading or 0) + 0.5)
   elseif idx == 5 then
      --print("log steering", math.floor((RTH.settings.steer or 0) / 1.8 + 0.5))      
      return math.floor((RTH.settings.steer or 0)/1.8 + 0.5)
   elseif idx == 6 then
      --print("log AC", math.floor(logAC * 100 + 0.5)
      return math.floor(logAC * 100 + 0.5)
   elseif idx == 7 then
      --print("log EC", math.floor(logEC * 100 + 0.5)
      return math.floor(logEC * 100 + 0.5)
   else
      return -999
   end
end

local function init()

   emflag = select(2, system.getDeviceType())

   config = {fullScreenTele = 0}

   local ok, dc
   ok, dc = pcall(json.decode, io.readall(prefix() .. pathApp.."Json/Config.jsn"))
   if ok and type(dc) == "table" and dc.Amix and dc.Emix and dc.annMax and dc.annDelay then
      config = dc
   else
      appMsg("Config.jsn parms?")
   end

   renShape   = lcd.renderer()
   
   system.registerForm(1, MENU_APPS, "DFM-Rscu", initForm, keyPress, printForm)
   system.registerTelemetry(2, "DFM-Rscu Status", 0, printTeleStatus)

   if config.fullScreenTele ~= 0 then
      system.registerTelemetry(1, "DFM-Rscu Map", 4, printTeleGPS, keyPressGPS)
      if system.setTelemetryButton then
	 print(appName..": Setting tele buttons")
	 buttonSet = 1
	 for b=1,5,1 do
	    system.setTelemetryButton(1, b, buttonText[buttonSet][b], 1)
	 end
      else
	 print(appName..": Cannot set Tele Buttons")
      end
   end
   
   RTH.settings = {}

   RTH.settings.latId = system.pLoad("RTHlatId", 0)
   RTH.settings.latPa = system.pLoad("RTHlatPa", 0)

   RTH.settings.lngId = system.pLoad("RTHlngId", 0)
   RTH.settings.lngPa = system.pLoad("RTHlngPa", 0)

   RTH.settings.altId = system.pLoad("RTHaltId", 0)
   RTH.settings.altPa = system.pLoad("RTHaltPa", 0)

   RTH.settings.hdgId = system.pLoad("RTHhdgId", 0)
   RTH.settings.hdgPa = system.pLoad("RTHhdgPa", 0)   

   RTH.settings.rollPa = system.pLoad("RTHrollPa", 0)
   RTH.settings.rollId = system.pLoad("RTHrollId", 0)

   RTH.settings.pitchId = system.pLoad("RTHpitchId", 0)
   RTH.settings.pitchPa = system.pLoad("RTHpitchPa", 0)      

   RTH.settings.yawId = system.pLoad("RTHyawId", 0)
   RTH.settings.yawPa = system.pLoad("RTHyawPa", 0)

   RTH.settings.onoffSw = system.pLoad("RTHonoffSw")
   RTH.settings.calSw = system.pLoad("RTHcalSw")
   RTH.settings.elevInput = system.pLoad("elevInput")
   
   RTH.settings.distUnits = system.pLoad("RTHdistUnits", 1) -- meters is default
   RTH.settings.circStrat = system.pLoad("RTHcircStrat", steerMode.racetrack)
   RTH.settings.turnDir = system.pLoad("RTHturnDir", turnMode.random)
   
   RTH.settings.circleMin = system.pLoad("circleMin", 150)
   RTH.settings.maxElevGain = system.pLoad("maxElevGain", 0)

   readSensors(RTH) -- moved to tele menu

   rescueOnDelay = system.pLoad("rescueOnDelay", 3)
   holdTurn = system.pLoad("holdTurn", 4)
   -- 100 ms: a little smoothing of the servo commands, but far less lag
   -- than the old 1000 (with the Assist's own lag, about 2 s from command
   -- to bank on Harry's 2026-11-26 flights)
   eleDelay = system.pLoad("eleDelay", 100)
   ailDelay = system.pLoad("ailDelay", 100)
   magIdx = system.pLoad("magIdx", 1)
   -- heading from GPS points (menu "Heading from GPS"): 1 = points 3 m
   -- apart, as before; 2 = fit over 6 m. Cruise speed in km/h (0 = off)
   -- sets vref, below which the steering is reduced (see hdgCfg)
   hdgCfg.mode = system.pLoad("hdgMethod", 1) == 2 and 2 or 0
   hdgCfg.dist = 6
   hdgCfg.vref = system.pLoad("cruiseKmh", 0) / 3.6
   steerCfg.law = system.pLoad("steerLaw", 1) == 2 and 2 or 1
   steerCfg.maxBank = system.pLoad("maxBank", 23)
   steerCfg.yawDamp = math.min(system.pLoad("yawDamp", 5), YAWDAMPMAX) / 10
   
   flyingOutbound = false
   calibrating = false

   -- UIDriver test hooks (emulator only). system.UIDriver is nil on the TX,
   -- so this costs nothing there
   local uid = system.UIDriver
   if uid then
      uid.expose("rscuHdg", function() return hdgCfg end)
      uid.expose("rscuSteer", function()
	 return {law = steerCfg.law, maxBank = steerCfg.maxBank, ailDelay = ailDelay,
		 ail = logAC, elev = logEC,
		 elevPerAil = (logAC and math.abs(logAC) > 0.0) and logEC / math.abs(logAC) or nil,
		 yawRate = yawRate, yawDamp = steerCfg.yawDamp}
      end)
      uid.expose("rscuHist", function() return {speed = hdgHist.speed, n = #hdgHist} end)
      uid.expose("rscu", function()
	 local zl, zo
	 if RTH.zeroPos then zl, zo = gps.getString(RTH.zeroPos) end
	 return {zeroLat = zl, zeroLon = zo, dist = RTH.gpsDistance,
		 circleMax = RTH.settings.circleMin * CMULT,
		 maxElevGain = RTH.settings.maxElevGain, calibrating = calibrating,
		 rescueOn = RTH.settings.onoff,
		 configOK = (config.Amix and config.Emix) and true or false,
		 heading = RTH.gpsHeading, steer = RTH.settings.steer,
		 outbound = flyingOutbound, circStrat = RTH.settings.circStrat,
		 turnDir = RTH.settings.turnDir, rescueOnDelay = rescueOnDelay,
		 holdTurn = holdTurn,
		 -- what line 870 would send to the elevator now, and its inputs
		 elevCalc = steerCfg.law == 1 and
		    bankElevator(bankAileron(RTH.settings.steer or 0, hdgHist.speed)) or
		    RTH.settings.maxElevGain / 100 *
		    mixOut(config.Emix, (RTH.settings.steer or 0) / 180),
		 validElev = (RTH.settings.elevCtrl and config.Emix and
				 RTH.settings.maxElevGain) and true or false}
      end)
   end
   
   RTH.gpsReads = 0
   RTH.curPos = nil
   RTH.zeroPos = nil

   RTH.settings.steerCtrl = nil
   RTH.settings.steerCtrl = system.registerControl(const.ailControl, "Rscu Steering", "RTS")

   RTH.settings.steer = 0
   RTH.settings.onoff = -1
   
   if RTH.settings.steerCtrl then
      print(appName ..": Steering registered to control "..RTH.settings.steerCtrl)
      system.setControl(RTH.settings.steerCtrl, RTH.settings.steer, 0)
   else
      print(appName .. ": Could not register steer control")
      appMsg("no steer control")
   end

   RTH.settings.elevCtrl = nil
   RTH.settings.elevCtrl = system.registerControl(const.eleControl, "Rscu Elevator", "RTE")

   --[[
   testLatControl = system.registerControl(10, "Latency", "LAT")
   print("testLatControl", testLatControl)
   testLatOut = 1
   if not system.setControl(testLatControl, testLatOut, 0) then
      print("set control failed")
   end
   testLatTime = system.getTimeCounter()
   --]]
   
   RTH.settings.elev = 0
   
   if RTH.settings.elevCtrl then
      print(appName ..": Elevator registered to control "..RTH.settings.elevCtrl)
      system.setControl(RTH.settings.elevCtrl, RTH.settings.elev, 0)
   else
      print(appName .. ": Could not register elevator control")
      appMsg("no elev control")
   end
   
   logret = {}
   logret[1] = system.registerLogVariable("RTHBrgFrom", "°", logfileCB)
   logret[2] = system.registerLogVariable("RTHBrgTo",   "°", logfileCB)
   logret[3] = system.registerLogVariable("RTHDst",     "m", logfileCB)
   logret[4] = system.registerLogVariable("RTHHdg",     "°", logfileCB)
   logret[5] = system.registerLogVariable("RTHStr",     "%", logfileCB)
   logret[6] = system.registerLogVariable("AilMix",     "",  logfileCB)
   logret[7] = system.registerLogVariable("EleMix",     "",  logfileCB)   

   greenCircle = lcd.loadImage(prefix() .. pathApp .. "Images/small_green_circle.png")
   redCircle = lcd.loadImage(prefix() .. pathApp .. "Images/small_red_circle.png")

   system.setProperty("NativeDraw", 1)
   spND = system.getProperty("NativeDraw")
   ppA = prefix().. pathApp .. "Audio/"
   
   if spND == 1 then
      print(appName..": Using 24-II NativeDraw")
      Screen.width = 458
      Screen.height = 343
      if config.fullScreenTele ~= 0 then
	 RTH.ribbon = {}
	 RTH.renderer = {}
	 for i,_ in ipairs(magVal) do
	    RTH.ribbon[i] = lcd.createImage(Screen.width, Screen.height)
	    if not RTH.ribbon[i] then
	       print(appName..": Could not create ribbon image "..i)
	    end
	    if RTH.ribbon[i] then
	       RTH.renderer[i] = lcd.renderer(RTH.ribbon[i])
	    end
	    if not RTH.renderer[i] then print(appName..": Could not create renderer "..i) end
	 end
	 iPMAX = 2
      else
	 iPMAX = 100
      end
   else
      Screen.width = 320
      Screen.height = 160
      iPMAX = 100
   end

   fieldRotation = 0
   holdTele = 0
   
   setMag(magIdx)

   -- Set screen sizes, start at +/- initHalfWid m .. see parallel code in keyPressGPS()
   for i,_ in ipairs(magVal) do
      xmax[i] = magVal[i] * initHalfWid
      xmin[i] = -xmax[i]
      ymin[i] = -Screen.height / Screen.width * magVal[i] * initHalfWid
      ymax[i] = -ymin[i]
   end

   Fields = scanGPSFiles()

   if declareGlobal then
      print("DFM-Rscu setting globals")
      declareGlobal("DFM_Rscu_CircleCenter", 0)
      declareGlobal("DFM_Rscu_CircleInner", RTH.settings.circleMin)
      declareGlobal("DFM_Rscu_CircleOuter", RTH.settings.circleMin * CMULT)
      --dumpGlobalVars()
   end

   
end
   
-- The TX Applications list shows about 6 characters of version, so it
-- gets the date and letter; release is the full version, which
-- build/script.lua uses for App.json, the zip name and the app store
return {init=init, loop=loop, author="DFM", destroy=destroy, version=appVersion:sub(-5), release=appVersion, name=appName}
