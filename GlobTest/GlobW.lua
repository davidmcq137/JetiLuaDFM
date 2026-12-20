--[[
   GlobW.lua - writer half of a throwaway declareGlobal test (with GlobR.lua)

   Questions:
   1. declareGlobal(name, localTable): does the global hold that same table,
      or a copy? (GT_Init)
   2. Are changes made in place through the writer's local seen by other
      apps? (GT_Init.n, GT_Assign.n)
   3. Reassigning a number, as DFM-Rscu does (GT_Num), and a table
      assigned after declaring, as DFM-Maps does (GT_Assign)
   4. (0.2) Do apps share the system and gps tables? SensorE works by
      replacing system.getSensorByID and others for every app, so it can
      only ever work on a 6.05+ transmitter if they do. GlobW declares
      its own system and gps tables (GT_Sys, GT_Gps), puts a field in
      system (system.GT_probe) and wraps system.getSensors (GT_SysFn);
      GlobR says whether it sees the same tables, the field and the
      wrapper. The wrapper only calls the original, and is taken out
      again after the 30 s

   Every second the writer bumps a counter and writes it four ways;
   GlobR prints what another app sees. Both stop printing after 30 s.
   0.3: every line also goes to Apps/GlobTest.log (the TX console
   can't scroll back).

   Kept as a tool. Result on a DS-24 II, firmware 6.06 (2026-12-20): all
   four answered yes. GT_Init is the same table; in-place changes,
   reassigned numbers and fresh tables are seen by the other app; apps
   share the system and gps tables, including the wrapped getSensors.
--]]

--luacheck: globals declareGlobal GT_Init GT_Assign GT_Num GT_Fresh GT_Sys GT_Gps GT_SysFn

local LOG = "Apps/GlobTest.log"   -- 0.3: the TX console can't scroll back, so keep a copy

local function out(s)
   print(s)
   local f = io.open(LOG, "a")
   if f then io.write(f, s, "\n"); io.close(f) end
end

local tInit = {n = 0}          -- passed to declareGlobal as the initial value
local tAssign = {n = 0}        -- assigned to the global after declaring it
local count, nextT, t0 = 0  -- nextT nil: print now (the emulator's clock can be negative)
local origGetSensors        -- system.getSensors before GlobW wrapped it
local wrapper

local function unwrap()
   if origGetSensors and rawequal(system.getSensors, wrapper) then
      system.getSensors = origGetSensors
      out("GlobW: system.getSensors put back")
   end
   origGetSensors = nil
   system.GT_probe = nil
end

local function loop()
   local now = system.getTimeCounter()
   if now - t0 > 30000 then
      if origGetSensors then unwrap() end
      return
   end
   if nextT and now < nextT then return end
   nextT = now + 1000
   count = count + 1
   tInit.n = count             -- in place, through the local
   tAssign.n = count           -- in place, through the local
   system.GT_probe = count     -- a field in the system table
   if declareGlobal then
      GT_Num = count           -- reassign a number
      GT_Fresh = {n = count}   -- a new table each time
   end
   out(string.format("GlobW %2d: wrote %d; here GT_Init is tInit: %s, GT_Assign is tAssign: %s",
		       count, count, tostring(rawequal(GT_Init, tInit)),
		       tostring(rawequal(GT_Assign, tAssign))))
end

local function init()
   t0 = system.getTimeCounter()
   local dev, emu = system.getDeviceType()
   out("GlobW: " .. tostring(dev) .. (emu == 1 and " (emulator)" or "") ..
	 ", declareGlobal " .. (declareGlobal and "present" or "MISSING"))
   if declareGlobal then
      declareGlobal("GT_Init", tInit)
      declareGlobal("GT_Assign", 0)
      GT_Assign = tAssign
      declareGlobal("GT_Num", 0)
      declareGlobal("GT_Fresh", 0)
   end
   -- question 4: this app's system and gps tables, and a wrapped function
   origGetSensors = system.getSensors
   wrapper = function(...) return origGetSensors(...) end
   local ok, err = pcall(function() system.getSensors = wrapper end)
   out("GlobW: wrapping system.getSensors " .. (ok and "worked" or ("failed: " .. tostring(err))))
   if not ok then origGetSensors = nil end
   if declareGlobal then
      declareGlobal("GT_Sys", system)
      declareGlobal("GT_Gps", gps)
      declareGlobal("GT_SysFn", wrapper)
   end
end

local function destroy()
   unwrap()
end

return {init = init, loop = loop, destroy = destroy, author = "DFM", version = "0.3", name = "GlobW"}
