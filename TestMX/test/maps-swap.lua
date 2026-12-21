--[[
   DFM-Maps' red/blue swap for drawing into images: on a real DS-24 II it
   swaps with firmware up to appInfo.lastSwapFW (6.06) and not after; the
   emulator never swaps; a firmware version it can't read swaps (as before
   10.0.1221b). Checks the line Maps prints at load.

   Run from the parent of Apps (the Emulator folder):
     ~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/test/maps-swap.lua
   Exit code 0 when every case is right. Each case runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, profile, firmware version (nil: the profile's), swap expected
local cases = {
   {"emulator 6.06", "emu-ds24ii-606", nil, false},
   {"TX 6.06", "ds24ii-606", nil, true},
   {"TX 6.05", "ds24ii-606", "6.05", true},
   {"TX 5.08", "ds24ii-606", "5.08", true},
   {"TX 6.07", "ds24ii-606", "6.07", false},
   {"TX 6.10 (not 6.1)", "ds24ii-606", "6.10", false},
   {"TX 7.00", "ds24ii-606", "7.00", false},
   {"TX 7.0", "ds24ii-606", "7.0", false},
   {"TX unreadable", "ds24ii-606", "beta", true},
}

local n = tonumber(arg[1])
if not n then
   local bad = 0
   for i in ipairs(cases) do
      local cmd = string.format('"%s" "%s" %d', arg[-1], arg[0], i)
      -- Windows' cmd.exe drops the first and last quote: quote it all once more
      if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
      if not os.execute(cmd) then
	 bad = bad + 1
      end
   end
   print(string.format("maps-swap: %d cases, %d failed", #cases, bad))
   os.exit(bad == 0 and 0 or 1)
end

local c = cases[n]
-- the apps' print is the host's, taken when TestMitter loads: watch it
local seen
local hostPrint = print
print = function(...)
   local t = {...}
   for i = 1, select("#", ...) do t[i] = tostring(t[i]) end
   local s = table.concat(t, " ")
   local st = s:match("DFM%-Maps: firmware .-, red/blue swap (%a+)")
   if st then seen = (st == "on") end
   if os.getenv("VERBOSE") then hostPrint(...) end
end
local FW = dofile("Apps/TestMX/testmx.lua")
FW.setup{profile = c[2], fixture = {"maps-bds458"}, sandbox = true, model = "TestMX"}
if c[3] then FW.profile().version = c[3] end
FW.load{"DFM-Maps"}
FW.initApps{"DFM-Maps"}
FW.run(2000)
local code = FW.finish()
print = hostPrint
local ok = code == 0 and seen == c[4]
print(string.format("%s: %s (swap %s, expected %s; code %s)", ok and "PASS" or "FAIL",
		    c[1], tostring(seen), tostring(c[4]), tostring(code)))
os.exit(ok and 0 or 1)
