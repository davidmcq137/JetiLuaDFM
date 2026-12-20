--[[
   MemTop.lua - shows Lua memory in a small telemetry window

   The DS-24 II has no built-in Lua memory display (the emulator's
   System -> Memory top-bar choice needs "Dbg":1 and doesn't exist on a
   6.06 TX). This app registers a small Lua telemetry window showing
   collectgarbage("count"): the highest value in each 1 s period (0.2:
   the raw value changed too fast to read, and an average would hide the
   peaks that matter), and the highest seen since the app started. Put
   it on the desktop, or in the top bar instead of the clock
   (Timers/Sensors -> Main Screen).

   Question it answers: is the count the whole Lua state (all apps) or
   just this app? With DFM-Maps running, Maps' own prof.log shows about
   600-900 KB. If MemTop shows about the same, apps share one Lua state
   and this is the total; if it shows tens of KB, it is MemTop's own.

   Every 10 s it also appends a line to Apps/MemTop.log, since the TX
   console can't scroll back. The first draw of each window size logs
   that size too.

   Measured 2026-12-20 on a DS-24 II (6.06): about 800 KB with Maps
   running, so it is the total for all apps (one shared Lua state).

   Coded by Claude Code with guidance from D. McQueeney
--]]

local LOG = "Apps/MemTop.log"
local shown, peak = 0, 0 -- shown: the highest value in the last full 1 s period
local winMax = 0         -- highest value in the current 1 s period
local nextShow, nextLog  -- nil: now (the emulator's clock can be negative)
local sizesLogged = {}

local function log(s)
   local f = io.open(LOG, "a")
   if f then io.write(f, s, "\n"); io.close(f) end
end

local function kb(x) return string.format("%d", math.floor(x + 0.5)) end

local function loop()
   local now = collectgarbage("count")
   if now > winMax then winMax = now end
   if now > peak then peak = now end
   local t = system.getTimeCounter()
   if not nextShow or t >= nextShow then
      nextShow = t + 1000
      shown, winMax = winMax, 0
   end
   if nextLog and t < nextLog then return end
   nextLog = t + 10000
   log(string.format("MemTop: Lua %s KB, peak %s KB", kb(shown), kb(peak)))
end

local function printWin(w, h)
   local key = w .. "x" .. h
   if not sizesLogged[key] then
      sizesLogged[key] = true
      log("MemTop: window " .. key .. " px")
   end
   -- both layouts are centred vertically in the window (0.2: the text sat
   -- too close to the top)
   if h < 30 then           -- the top bar, or a very short window: one short line
      local s = kb(shown) .. "/" .. kb(peak) .. "K"
      local font = FONT_MINI
      local th = lcd.getTextHeight(font)
      local y = (h - th) // 2
      -- 0.3: the DS-24 II 6.06 top bar reports a 50x6 canvas, shorter than
      -- the text, so centring put it above the bar and clipped it (seen on
      -- a screenshot). Drawing still shows below the 6 px, so start lower
      -- to line up with the bar's icons.
      if h < th then y = 5 end
      lcd.drawText((w - lcd.getTextWidth(font, s)) // 2, y, s, font)
   else
      local h1, h2 = lcd.getTextHeight(FONT_BOLD), lcd.getTextHeight(FONT_MINI)
      local y = (h - h1 - h2) // 2
      lcd.drawText(4, y, "Lua " .. kb(shown) .. " KB", FONT_BOLD)
      lcd.drawText(4, y + h1, "peak " .. kb(peak) .. " KB", FONT_MINI)
   end
end

local function init()
   local now = collectgarbage("count")
   shown, winMax, peak = now, now, now
   system.registerTelemetry(1, "Lua memory", 1, printWin)
   print("MemTop: Lua " .. kb(now) .. " KB at init")
end

return {init = init, loop = loop, author = "DFM", version = "0.3", name = "MemTop"}
