--[[
   testmx-uid: play an app's UIDriver script under TestMitter, unattended

   Loads UIDriver, a sensor app (SensorE by default) and the target app,
   opens the target's form at 1 s (the "human" of waitForm), and plays the
   script until UIDriver logs DONE or STOPPED. confirm steps are skipped
   (selection.jsn "unattended"), never passed: nobody is there to look.

   The run uses TestMitter's file layers: what it writes goes to a temp run
   folder, it reads a fixture (TestMX/fixtures/<name>/, laid out like the
   SD card) and the files git doesn't ignore, so the pilot's working data
   (M-*.jsn, maps, logs, selection.jsn ...) is neither seen nor changed.

   Run from the parent of Apps (the Emulator folder):
     Apps/TestMX/testmx Apps/TestMX/testmx-uid.lua \
        --app DFM-Batt --script jungmeister.jsn --model TestMX \
        --sensor SensorL --fixture batt-jungmeister
   --fixture takes several, comma-separated, e.g. maps-tri,maps-bds458: a
   file in an earlier one hides the same file in a later one (settings
   presets first, then the field data).
   Options: -p profile (default emu-ds24ii-606), --sensor SensorE|SensorL|none,
   --form <label pattern> (default the app), --minutes n (TX time, default 20),
   --model <name> (system.getProperty("Model")), --model-file <file>
   (getProperty("ModelFile"), a file in Model/ or a fixture's Model/), --seed n, --keep (keep and
   print the run folder), --trace (log every file access), --lc (run the
   app and its modules as stripped bytecode, as the transmitter runs the .lc
   files jeti-lc makes; --lc-g keeps debug info, as jeti-lc -g), --out <file>
   (copy the result log there), --also A[,B] (more apps, loaded and
   started after the target, e.g. --also DFM-HUD), --controls P5=-0.5,SA=-1
   (stick, slider and switch positions -1..1; unset ones read 0),
   --target-first (start the target before the sensor app and UIDriver),
   --no-form (don't open the target's form: for apps that work only from
   their telemetry windows, like DFM-HUD sending gauges), --serial
   PORT=DEVICE (attach TestMX/devices/DEVICE.lua to that serial port, e.g.
   --serial ttyUSB0=engo; its state is exposed to UIDriver as DEVICE, so a
   script can check "engo.counts.x05").
   Exit code 0 only when the script ends DONE with 0 FAIL and no app errored.

   Coded by Claude Code with guidance from D. McQueeney

----------------------------------------------------------------------------

   Released under MIT-license

   Copyright (c) 2026 David McQueeney

   Permission is hereby granted, free of charge, to any person
   obtaining a copy of this software and associated documentation
   files (the "Software"), to deal in the Software without
   restriction, including without limitation the rights to use, copy,
   modify, merge, publish, distribute, sublicense, and/or sell copies
   of the Software, and to permit persons to whom the Software is
   furnished to do so, subject to the following conditions:

   The above copyright notice and this permission notice shall be
   included in all copies or substantial portions of the Software.

   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
   EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
   MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
   NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS
   BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
   ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
   CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
   SOFTWARE.

----------------------------------------------------------------------------
--]]

local FW = dofile("Apps/TestMX/testmx.lua")

local o = {profile = "emu-ds24ii-606", sensor = "SensorE", minutes = 20, seed = 1}
local i = 1
while i <= #arg do
   local a, v = arg[i], arg[i + 1]
   if a == "-p" then o.profile = v; i = i + 1
   elseif a == "--app" then o.app = v; i = i + 1
   elseif a == "--script" then o.script = v; i = i + 1
   elseif a == "--fixture" then   -- one, or several "a,b": the first wins
      o.fixture = {}
      for f in v:gmatch("[^,]+") do o.fixture[#o.fixture + 1] = f end
      i = i + 1
   elseif a == "--model" then o.model = v; i = i + 1
   elseif a == "--model-file" then o.modelFile = v; i = i + 1
   elseif a == "--sensor" then o.sensor = v; i = i + 1
   elseif a == "--form" then o.form = v; i = i + 1
   elseif a == "--minutes" then o.minutes = tonumber(v); i = i + 1
   elseif a == "--seed" then o.seed = math.tointeger(tonumber(v)); i = i + 1
   elseif a == "--out" then o.out = v; i = i + 1
   elseif a == "--also" then
      o.also = {}
      for f in v:gmatch("[^,]+") do o.also[#o.also + 1] = f end
      i = i + 1
   elseif a == "--controls" then
      o.controls = {}
      for k, x in v:gmatch("([^,=]+)=([^,]+)") do
	 o.controls[k] = tonumber(x) or error("--controls: " .. k .. "=" .. x .. " is not a number")
      end
      i = i + 1
   elseif a == "--target-first" then o.targetFirst = true
   elseif a == "--no-form" then o.noForm = true
   elseif a == "--serial" then
      local port, dev = v:match("^([^=]+)=(.+)$")
      if not port then io.stderr:write("testmx-uid: --serial PORT=DEVICE\n"); os.exit(2) end
      o.serial = o.serial or {}
      o.serial[#o.serial + 1] = {port = port, dev = dev}
      i = i + 1
   elseif a == "--lc" then o.lc = "strip"
   elseif a == "--lc-g" then o.lc = "debug"
   elseif a == "--keep" then o.keep = true
   elseif a == "--trace" then o.trace = true
   else io.stderr:write("testmx-uid: unknown option " .. a .. "\n"); os.exit(2) end
   i = i + 1
end
if not o.app or not o.script then
   io.stderr:write("usage: testmx-uid.lua --app App --script script.jsn [--fixture name] [--model name] ...\n")
   os.exit(2)
end

local RESULT = "Apps/" .. o.app .. "/UIDriver/result.log"

local ok, code = pcall(function()
   FW.setup{profile = o.profile, seed = o.seed, fixture = o.fixture, sandbox = true,
	    model = o.model, modelFile = o.modelFile, keep = o.keep, trace = o.trace,
	    lcApps = o.lc and {[o.app] = o.lc}}
   FW.writeFile("Apps/UIDriver/selection.jsn", string.format(
      '{"app":"%s","script":"%s","mode":"play","unattended":true}', o.app, o.script))
   if o.controls then FW.controls = o.controls end
   local devices = {}
   for _, sd in ipairs(o.serial or {}) do
      local m = dofile("Apps/TestMX/devices/" .. sd.dev .. ".lua")
      local dev = m.new{}
      FW.serialDevice(sd.port, dev)
      devices[#devices + 1] = {name = sd.dev, port = sd.port, dev = dev}
   end
   local names, init = {"UIDriver"}, {}
   if o.sensor ~= "none" then names[#names + 1] = o.sensor; init[#init + 1] = o.sensor end
   names[#names + 1] = o.app
   init[#init + 1] = "UIDriver"
   if o.targetFirst then table.insert(init, 1, o.app) else init[#init + 1] = o.app end
   for _, a in ipairs(o.also or {}) do names[#names + 1] = a; init[#init + 1] = a end
   FW.load(names)
   FW.initApps(init)
   if #devices > 0 then
      local uid = FW.app("UIDriver").env.system.UIDriver
      for _, d in ipairs(devices) do
	 if uid and uid.expose and d.dev.state then uid.expose(d.name, d.dev.state) end
      end
   end

   local opened = false
   FW.onFrame(function(now)
      if not opened and not o.noForm and now >= 1000 then
	 opened = true
	 if not FW.openForm(o.form or o.app) then FW.fail("can't open the form of " .. (o.form or o.app)) end
      end
   end)

   local nextCheck, done = 0, nil
   FW.run(o.minutes * 60 * 1000, function()
      if FW.now() < nextCheck then return false end
      nextCheck = FW.now() + 5000
      local s = FW.readFile(RESULT) or ""
      done = s:match("[=#]+ DONE:[^\n]*") or s:match("[=#]+ STOPPED[^\n]*")
      return done ~= nil
   end)
   for _, d in ipairs(devices) do
      if d.dev.summary then print(string.format("[FW] %s on %s: %s", d.name, d.port, d.dev.summary())) end
   end
   local s = FW.readFile(RESULT) or ""
   if o.out then local f = assert(io.open(o.out, "wb")); f:write(s); f:close() end
   for l in s:gmatch("[^\n]+") do
      if l:find("^%s+FAILED ") or l:find("^%s+check failed") or l:find(" SKIP ") then print(l) end
   end
   if not done then
      FW.fail("UIDriver did not finish " .. o.script .. " in " .. o.minutes .. " TX minutes")
   else
      print(done)
      local fails = tonumber(done:match("(%d+) FAIL"))
      local checkFails = tonumber(done:match("(%d+) failed"))
      if not done:find("DONE") or fails ~= 0 or checkFails ~= 0 then FW.fail("UIDriver: " .. done) end
   end
   return FW.finish()
end)

if not ok then FW.cleanup(); print("testmx-uid: " .. tostring(code)); os.exit(1) end
os.exit(code)
