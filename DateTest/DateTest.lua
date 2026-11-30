--[[
   DateTest: how does a TX give a GPS sensor's date, e.g. valYear 26 or 2026?

   In init, lists the time and date sensors (type 5) in system.getSensors().
   Then every second reads each with system.getSensorByID(), and shows it on
   its form (Applications menu) and telemetry page, with the TX's own date.
   Each change of validity, date or decimals (at most 40) goes to
   Apps/DateTest/datetest.out and the console.

   On a TX: unzip DateTest.zip into the TX's Apps folder, add DateTest in
   Applications (any model with the GPS), power the GPS and wait for a fix.
   Read the screen, or copy Apps/DateTest/datetest.out back.

   Coded by Claude Code with guidance from D. McQueeney
--]]

local outFile = "Apps/DateTest/datetest.out"
local list = {}      -- one per sensor: {id, param, title, lines, key, last}
local nextRead = nil
local nOut = 0

local function out(s)
   print("DateTest: " .. s)
   local fh = io.open(outFile, "a")
   if fh then
      io.write(fh, s, "\n")
      io.close(fh)
   end
end

-- a value as text, with int or float
local function T(x)
   if type(x) ~= "number" then return tostring(x) end
   return tostring(x) .. (math.type(x) == "float" and "f" or "")
end

local function txDate()
   local d = system.getDateTime()
   return string.format("%d-%02d-%02d %02d:%02d:%02d dst %s", d.year, d.mon, d.day,
			d.hour, d.min, d.sec, tostring(d.dst))
end

local function isTime(dec) return dec == 0 end

local function read(e)
   local s = system.getSensorByID(e.id, e.param)
   if not s then
      e.lines = {e.title, "  getSensorByID: nil"}
      e.key = "nil"
      return
   end
   local verdict = ""
   if not isTime(s.decimals) and s.valid and s.valYear then
      if s.valYear >= 2000 then verdict = " = 4 DIGITS"
      elseif s.valYear < 100 then verdict = " = 2 DIGITS"
      else verdict = " = ???" end
   end
   local l1 = "  valid " .. tostring(s.valid) .. "  dec " .. T(s.decimals) ..
      "  value " .. T(s.value)
   local l2
   if s.valYear or s.valMonth or s.valDay then
      l2 = "  Y " .. T(s.valYear) .. "  M " .. T(s.valMonth) .. "  D " .. T(s.valDay) .. verdict
   else
      l2 = "  no valYear"
   end
   local l3
   if s.valHour or s.valMin or s.valSec then
      l3 = "  h " .. T(s.valHour) .. "  m " .. T(s.valMin) .. "  s " .. T(s.valSec)
   else
      l3 = "  no valHour"
   end
   e.lines = {e.title, l1, l2, l3}
   -- log when this changes: not every second of the time
   e.key = tostring(s.valid) .. T(s.decimals) .. l2 .. tostring(s.valHour)
end

local function loop()
   local now = system.getTimeCounter()
   if nextRead and now - nextRead < 0 then return end
   nextRead = now + 1000
   for _, e in ipairs(list) do
      read(e)
      if e.key ~= e.last and nOut < 40 then
	 e.last = e.key
	 nOut = nOut + 1
	 out("TX " .. txDate() .. " | " .. table.concat(e.lines, " | "))
      end
   end
end

local function draw()
   local y, h = 0, lcd.getTextHeight(FONT_MINI)
   lcd.drawText(2, y, "TX " .. txDate(), FONT_MINI)
   y = y + h
   if #list == 0 then
      lcd.drawText(2, y, "No time/date (type 5) sensors listed", FONT_MINI)
   end
   for _, e in ipairs(list) do
      for _, s in ipairs(e.lines) do
	 lcd.drawText(2, y, s, FONT_MINI)
	 y = y + h
      end
   end
end

local function initForm() form.setTitle("DateTest") end

local function init()
   local dev, emu = system.getDeviceType()
   out("==== DateTest 1.0 on " .. tostring(dev) .. " emulator " .. tostring(emu) ..
       " firmware " .. tostring(system.getVersion and system.getVersion()) ..
       ", TX " .. txDate())
   for _, s in ipairs(system.getSensors()) do
      if s.type == 5 and s.param ~= 0 then
	 local e = {id = s.id, param = s.param}
	 e.title = tostring(s.sensorName) .. "." .. tostring(s.label) ..
	    " param " .. T(s.param) .. " (list dec " .. T(s.decimals) .. ")"
	 e.lines = {e.title}
	 list[#list + 1] = e
	 -- the list's own copy of the values
	 out("list: " .. e.title .. " id " .. T(s.id) .. " valid " .. tostring(s.valid) ..
	     " Y " .. T(s.valYear) .. " M " .. T(s.valMonth) .. " D " .. T(s.valDay) ..
	     " h " .. T(s.valHour) .. " m " .. T(s.valMin) .. " s " .. T(s.valSec))
      end
   end
   if #list == 0 then out("no time/date (type 5) sensors in the list") end
   system.registerForm(1, MENU_APPS, "DateTest", initForm, nil, draw)
   system.registerTelemetry(1, "DateTest", 4, draw)
end

return {init = init, loop = loop, author = "DFM", version = "1.0", name = "DateTest"}
