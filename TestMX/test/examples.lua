--[[
   The beginner examples in SensorE/examples and SensorL/examples: each one
   loads, gives the sensors its README promises, and its values move as
   described. ExProbe (exprobe.lua) prints the values every 10 s.

   Run from the parent of Apps (the Emulator folder), with Apps/ExProbe.lua
   linked to Apps/TestMX/test/exprobe.lua (run-tests.sh does that):
     Apps/TestMX/testmx Apps/TestMX/test/examples.lua
   Exit code 0 when every example is right. Each runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, app (SensorE or SensorL), config, seconds to run, checks: for each
-- value label, "const" (never changes), "moves" (changes), "rises" (last >
-- first), or a number it must equal; only = the exact list of values
local cases = {
   {"SensorE slider", "SensorE", "slider", 30, {Demo_EGT = 400}},
   {"SensorE waveforms", "SensorE", "waveforms", 60,
    {Demo_EGT = "moves", Demo_Airspeed = "moves", Demo_Gear = 0, Demo_Stage = "rises"}},
   {"SensorE battery", "SensorE", "battery", 120,
    {Pack_Voltage = "moves", Pack_Current = 20, Pack_Capacity = "rises"}},
   {"SensorE gps-figure", "SensorE", "gps-figure", 60,
    {MGPS_Latitude = "moves", MGPS_Longitude = "moves", MGPS_SatCount = 9, MGPS_AltRelat_ = "moves"}},
   {"SensorL jungmeister", "SensorL", "jungmeister.jsn", 120,
    {["MUI-75_Capacity"] = "rises", MGPS_Latitude = "moves"}},
   {"SensorL jungmeister-battery", "SensorL", "jungmeister-battery.jsn", 120,
    {["MUI-75_Capacity"] = "rises"},
    only = {"MUI-75_Capacity", "MUI-75_Current", "MUI-75_Voltage"}},
}

local n = tonumber(arg[1])
if not n then
   local bad = 0
   for i in ipairs(cases) do
      local cmd = string.format('"%s" "%s" %d', arg[-1], arg[0], i)
      if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
      if not os.execute(cmd) then bad = bad + 1 end
   end
   print(string.format("examples: %d cases, %d failed", #cases, bad))
   os.exit(bad == 0 and 0 or 1)
end

local c = cases[n]
-- apps print with the real print: catch it before TestMitter copies it
local first, last, names = {}, {}, {}
local realPrint = print
print = function(...)
   local parts = {}
   for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
   local s = table.concat(parts, "\t")
   local label = s:match("^EXPROBE sensor (.+)$")
   if label then names[#names + 1] = label end
   local lab, v = s:match("^EXPROBE %d+ (.+) (%S+)$")
   if lab then
      last[lab] = last[lab] or {}
      table.insert(last[lab], v)
   end
   if os.getenv("VERBOSE") or not s:find("^EXPROBE") and s:find("FAIL") then realPrint(s) end
end
local FW = dofile("Apps/TestMX/testmx.lua")
FW.setup{profile = "emu-ds24ii-606", sandbox = true, model = "TestMX"}
-- the beginner's way: name the example in the app's own .jsn
if c[2] == "SensorE" then
   FW.writeFile("Apps/SensorE.jsn",
		'{"configDir": "Apps/SensorE/examples/' .. c[3] .. '"}')
else
   local f = assert(io.open("Apps/SensorL/examples/" .. c[3], "rb"))
   local s = f:read("a"); f:close()
   FW.writeFile("Apps/SensorL/SensorL.jsn", s)
end
FW.load{c[2], "ExProbe"}
FW.initApps()
FW.run(c[4] * 1000)
local code = FW.finish()
local why = {}
for lab, want in pairs(c[5]) do
   local key = lab:gsub("_$", ".")   -- AltRelat_ stands for "AltRelat."
   local vs = last[key]
   if not vs then why[#why + 1] = key .. " missing"
   else
      local a, b = tonumber(vs[1]), tonumber(vs[#vs])
      local moves = false
      for _, v in ipairs(vs) do if v ~= vs[1] then moves = true end end
      if vs[1] == "invalid" or vs[#vs] == "invalid" then why[#why + 1] = key .. " invalid"
      elseif want == "moves" and not moves then why[#why + 1] = key .. " never changes"
      elseif want == "rises" and not (a and b and b > a) then why[#why + 1] = key .. " doesn't rise"
      elseif want == "const" and moves then why[#why + 1] = key .. " changes"
      elseif type(want) == "number" and a ~= want then why[#why + 1] = key .. " is " .. tostring(a) .. ", not " .. want
      end
   end
end
if c.only then
   local got = table.concat(names, ","); local exp = table.concat(c.only, ",")
   if got ~= exp then why[#why + 1] = "values " .. got .. ", not " .. exp end
end
local ok = code == 0 and #why == 0 and #names > 0
realPrint(string.format("%s: %s (%d values%s)", ok and "PASS" or "FAIL", c[1], #names,
		    #why > 0 and ("; " .. table.concat(why, "; ")) or ""))
os.exit(ok and 0 or 1)
