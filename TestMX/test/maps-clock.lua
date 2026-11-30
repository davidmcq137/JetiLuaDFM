--[[
   DFM-Maps' TX clock check: an MGPS at the maps-bds458 field, with a given
   GPS time (UTC) and TX time; does Maps show "check TX date/time"?

   Run from the parent of Apps (the Emulator folder):
     ~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/test/maps-clock.lua
   Exit code 0 when every case is right. Each case runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, TX {y,mon,d,h,min}, GPS date {y,m,d}, GPS time {h,m}, utc_offset
-- (s, json text, nil = no timezone in Fields.jsn), expected number of warnings
local E = "-18000"
local cases = {
   {"standard time right", {2026,11,30,12,0}, {26,11,30}, {17,0}, E, 0},
   {"4-digit GPS year", {2026,11,30,12,0}, {2026,11,30}, {17,0}, E, 0},
   {"DST hour accepted", {2026,7,1,13,0}, {26,7,1}, {17,0}, E, 0},
   {"29 min slow", {2026,11,30,11,31}, {26,11,30}, {17,0}, E, 0},
   {"35 min slow", {2026,11,30,11,25}, {26,11,30}, {17,0}, E, 1},
   {"95 min fast", {2026,11,30,13,35}, {26,11,30}, {17,0}, E, 1},
   {"TX on UTC", {2026,11,30,17,0}, {26,11,30}, {17,0}, E, 1},
   {"TX clock reset", {2000,1,1,0,5}, {26,11,30}, {17,0}, E, 1},
   {"a day wrong", {2026,11,29,12,0}, {26,11,30}, {17,0}, E, 1},
   {"UTC is tomorrow, over a year end", {2026,12,31,20,0}, {27,1,1}, {1,0}, E, 0},
   {"over a leap day", {2028,2,29,20,0}, {28,3,1}, {1,0}, E, 0},
   {"east, TX is tomorrow", {2027,1,1,8,0}, {26,12,31}, {20,30}, "41400", 0},
   {"GPS date not valid yet (2080)", {2026,11,30,12,0}, {80,1,5}, {17,0}, E, 0},
   {"GPS date not valid yet (0)", {2026,11,30,12,0}, {0,0,0}, {17,0}, E, 0},
   {"old download, no timezone", {2000,1,1,0,5}, {26,11,30}, {17,0}, nil, 0},
   {"timezone null", {2000,1,1,0,5}, {26,11,30}, {17,0}, "null", 0},
   {"no date sensor", {2000,1,1,0,5}, nil, {17,0}, E, 0},
}

local n = tonumber(arg[1])
if not n then
   local bad = 0
   for i, c in ipairs(cases) do
      if not os.execute(string.format('"%s" "%s" %d', arg[-1], arg[0], i)) then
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
local fn = "Apps/DFM-Maps/Maps/Fields.jsn"
if c[5] ~= nil then
   local s, k = FW.readFile(fn):gsub('"elevation":{',
      '"timezone":' .. (c[5] == "null" and "null" or '{"id":"X","utc_offset":' .. c[5] .. "}") ..
      ',"elevation":{', 1)
   assert(k == 1, "no elevation in the fixture's Fields.jsn")
   FW.writeFile(fn, s)
end

local ID = 4304521
local function sens(param, label, t)
   t.id, t.param, t.label, t.sensorName, t.valid, t.unit = ID, param, label, "MGPS", true, t.unit or ""
   t.decimals, t.value = t.decimals or 0, t.value or 0
   table.insert(FW.sensors, t)
   return t
end
sens(0, "MGPS", {type = 1})
sens(1, "TimeStamp", {type = 5, valHour = gt[1], valMin = gt[2], valSec = 0})
local lat = sens(2, "Latitude", {type = 9, valGPS = (41 << 16) | 20400})
sens(3, "Longitude", {type = 9, decimals = 3, valGPS = (74 << 16) | 25800})
sens(4, "Quality", {type = 1, value = 1})
sens(5, "SatCount", {type = 1, value = 8})
sens(6, "Altitude", {type = 1, unit = "m", value = 115})
sens(8, "Speed", {type = 1, unit = "m/s", value = 10})
if gd then
   sens(14, "Date", {type = 5, decimals = 1, valYear = gd[1], valMonth = gd[2], valDay = gd[3]})
end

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
   if now - last >= 500 then
      last = now
      lat.valGPS = (41 << 16) | (20400 + (now // 500) % 20)
   end
end)
FW.run(40000)
local code = FW.finish()
local ok = code == 0 and field == 1 and warned == c[6]
print(string.format("%s: %s (warnings %d, expected %d; field found %d; code %s)",
		    ok and "PASS" or "FAIL", c[1], warned, c[6], field, tostring(code)))
os.exit(ok and 0 or 1)
