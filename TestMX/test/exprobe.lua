-- ExProbe: a tiny app for TestMitter's example check (examples.lua). It
-- lists the sensors it is given and prints every value each 10 s, as
--   EXPROBE <t s> <label> <value>
-- run-tests.sh links it as Apps/ExProbe.lua while the suite runs.
-- Coded by Claude Code with guidance from D. McQueeney
local list, last = {}, nil

local function show()
   local t = system.getTimeCounter()
   for _, s in ipairs(list) do
      local v = system.getSensorByID(s.id, s.param)
      local val
      if v and v.valid then
         if v.type == 9 then val = string.format("%d", v.valGPS or 0)
         else val = tostring(v.value) end
      else val = "invalid" end
      print(string.format("EXPROBE %d %s %s", (t - (last and last.t0 or t)) // 1000, s.label, val))
   end
end

local function init()
   for _, s in ipairs(system.getSensors()) do
      if s.param ~= 0 then
         list[#list + 1] = {id = s.id, param = s.param, label = s.sensorName .. "_" .. s.label}
         print("EXPROBE sensor " .. s.sensorName .. "_" .. s.label)
      end
   end
end

local function loop()
   local t = system.getTimeCounter()
   if not last then last = {t0 = t, t = t - 10000} end
   if t - last.t >= 10000 then last.t = t; show() end
end

return {init = init, loop = loop, author = "DFM", version = "1.0", name = "ExProbe"}
