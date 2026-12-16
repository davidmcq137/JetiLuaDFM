--[[
   DFM-Maps' TX clock check: an MGPS at the maps-bds458 field, with a given
   GPS time (in whatever zone the GPS is set to) and TX time; does Maps show
   "check TX date/time"? It should if they are over 15 hours apart.

   Run from the parent of Apps (the Emulator folder):
     ~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/test/maps-clock.lua
   Exit code 0 when every case is right. Each case runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, TX {y,mon,d,h,min}, GPS date {y,m,d}, GPS time {h,m}, expected number
-- of warnings, and whether the sensors are on from the start (false: after 20 s)
local cases = {
   {"GPS on UTC", {2026,11,30,12,0}, {2026,11,30}, {17,0}, 0},
   {"2-digit GPS year", {2026,11,30,12,0}, {26,11,30}, {17,0}, 0},
   {"GPS on local time", {2026,11,30,12,0}, {2026,11,30}, {12,0}, 0},
   {"GPS on UTC+2", {2026,11,30,12,0}, {2026,11,30}, {19,0}, 0},
   {"TX on UTC", {2026,11,30,17,0}, {2026,11,30}, {17,0}, 0},
   {"TX 3 h wrong: not seen", {2026,11,30,9,0}, {2026,11,30}, {17,0}, 0},
   {"14:59 slow", {2026,11,30,2,1}, {2026,11,30}, {17,0}, 0},
   {"15:00 slow", {2026,11,30,2,0}, {2026,11,30}, {17,0}, 0},
   {"15:01 slow", {2026,11,30,1,59}, {2026,11,30}, {17,0}, 1},
   {"15:00 fast", {2026,12,1,8,0}, {2026,11,30}, {17,0}, 0},
   {"15:01 fast", {2026,12,1,8,1}, {2026,11,30}, {17,0}, 1},
   {"TX clock reset", {2000,1,1,0,5}, {2026,11,30}, {17,0}, 1},
   {"a day slow", {2026,11,29,12,0}, {2026,11,30}, {17,0}, 1},
   {"a day fast", {2026,12,1,12,0}, {2026,11,30}, {17,0}, 1},
   {"a year wrong", {2025,11,30,12,0}, {2026,11,30}, {17,0}, 1},
   {"UTC is tomorrow, over a year end", {2026,12,31,20,0}, {2027,1,1}, {1,0}, 0},
   {"over a leap day", {2028,2,29,20,0}, {2028,3,1}, {1,0}, 0},
   {"east, TX is tomorrow", {2027,1,1,8,0}, {2026,12,31}, {20,30}, 0},
   {"New Zealand summer, GPS on UTC", {2027,1,1,9,0}, {2026,12,31}, {20,0}, 0},
   {"Hawaii, GPS on UTC+2", {2026,11,30,12,0}, {2026,12,1}, {0,5}, 0},
   {"GPS date not valid yet (2080)", {2026,11,30,12,0}, {2080,1,5}, {17,0}, 0},
   {"GPS date not valid yet (2000-0-0)", {2026,11,30,12,0}, {2000,0,0}, {17,0}, 0},
   {"no date sensor", {2000,1,1,0,5}, nil, {17,0}, 0},
   {"GPS on late, TX right", {2026,11,30,12,0}, {2026,11,30}, {17,0}, 0, false},
   {"GPS on late, TX reset", {2000,1,1,0,5}, {2026,11,30}, {17,0}, 1, false},
}

local n = tonumber(arg[1])
if not n then
   local bad = 0
   for i, c in ipairs(cases) do
      local cmd = string.format('"%s" "%s" %d', arg[-1], arg[0], i)
      -- Windows' cmd.exe drops the first and last quote: quote it all once more
      if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
      if not os.execute(cmd) then
	 bad = bad + 1
      end
   end
   print(string.format("maps-clock: %d cases, %d failed", #cases, bad))
   os.exit(bad == 0 and 0 or 1)
end

local c = cases[n]
local FW = dofile("Apps/TestMX/testmx.lua")
local tx, gd, gt = c[2], c[3], c[4]
FW.setup{profile = "emu-ds24ii-606", fixture = {"maps-bds458"}, sandbox = true, model = "TestMX",
	 startDate = {year = tx[1], mon = tx[2], day = tx[3], hour = tx[4], min = tx[5], sec = 0}}
local ID = 4304521
local function sens(param, label, t)
   t.id, t.param, t.label, t.sensorName, t.valid, t.unit = ID, param, label, "MGPS", true, t.unit or ""
   t.decimals, t.value = t.decimals or 0, t.value or 0
   table.insert(FW.sensors, t)
   return t
end
sens(0, "MGPS", {type = 1})
local ts = sens(1, "TimeStamp", {type = 5, valHour = gt[1], valMin = gt[2], valSec = 0})
local lat = sens(2, "Latitude", {type = 9, valGPS = (41 << 16) | 20400})
sens(3, "Longitude", {type = 9, decimals = 3, valGPS = (74 << 16) | 25800})
sens(4, "Quality", {type = 1, value = 1})
sens(5, "SatCount", {type = 1, value = 8})
sens(6, "Altitude", {type = 1, unit = "m", value = 115})
sens(8, "Speed", {type = 1, unit = "m/s", value = 10})
local ds
if gd then
   ds = sens(14, "Date", {type = 5, decimals = 1, valYear = gd[1], valMonth = gd[2], valDay = gd[3]})
end

-- cached in the TX's list but not on yet, as on a TX
local late = c[6] == false
if late then ts.valid, ds.valid = false, false end

FW.load{"DFM-Maps"}
FW.initApps{"DFM-Maps"}
local warned, field = 0, 0
FW.onPrint = function(s)
   if s:find("messageBox: Maps: check TX date/time", 1, true) then warned = warned + 1 end
   if s:find("messageBox: Maps: Black Dirt", 1, true) then field = field + 1 end
   if os.getenv("VERBOSE") then print(s) end
end
local last = 0
FW.onFrame(function(now) -- move, so that there are new positions
   if late and now >= 20000 then ts.valid, ds.valid = true, true end
   if now - last >= 500 then
      last = now
      lat.valGPS = (41 << 16) | (20400 + (now // 500) % 20)
   end
end)
FW.run(40000)
local code = FW.finish()
local ok = code == 0 and field == 1 and warned == c[5]
print(string.format("%s: %s (warnings %d, expected %d; field found %d; code %s)",
		    ok and "PASS" or "FAIL", c[1], warned, c[5], field, tostring(code)))
os.exit(ok and 0 or 1)
