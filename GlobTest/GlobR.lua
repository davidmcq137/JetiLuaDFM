--[[
   GlobR.lua - reader half of the throwaway declareGlobal test; see GlobW.lua.
   Prints, once a second for 30 s, what this app sees of GlobW's globals,
   and (0.2) whether it shares GlobW's system and gps tables.
--]]

--luacheck: globals GT_Init GT_Assign GT_Num GT_Fresh GT_Sys GT_Gps GT_SysFn

local LOG = "Apps/GlobTest.log"   -- 0.3: the TX console can't scroll back, so keep a copy

local function out(s)
   print(s)
   local f = io.open(LOG, "a")
   if f then io.write(f, s, "\n"); io.close(f) end
end

local nextT, t0          -- nextT nil: print now (the emulator's clock can be negative)

local function show(v)
   if type(v) == "table" then return "table n=" .. tostring(v.n) end
   return tostring(v)
end

local function loop()
   local now = system.getTimeCounter()
   if now - t0 > 30000 or (nextT and now < nextT) then return end
   nextT = now + 1000
   out(string.format("GlobR: GT_Num=%s  GT_Init=%s  GT_Assign=%s  GT_Fresh=%s",
		       show(GT_Num), show(GT_Init), show(GT_Assign), show(GT_Fresh)))
   -- question 4 (0.2): shared system and gps tables? (SensorE needs them)
   out(string.format("GlobR: same system table %s, same gps table %s, system.GT_probe=%s, getSensors wrapped %s",
		       tostring(GT_Sys ~= nil and rawequal(system, GT_Sys)),
		       tostring(GT_Gps ~= nil and rawequal(gps, GT_Gps)),
		       tostring(system.GT_probe),
		       tostring(GT_SysFn ~= nil and rawequal(system.getSensors, GT_SysFn))))
end

local function init()
   t0 = system.getTimeCounter()
end

return {init = init, loop = loop, author = "DFM", version = "0.3", name = "GlobR"}
