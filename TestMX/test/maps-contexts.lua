--[[
   DFM-Maps' off-screen contexts (the renderers that draw the ribbon into the
   map images) on the 458 px maps: none while the ribbon is off, one for each
   image when it is on or turned on later, and those of the field left are
   dropped when another field is set up (the map browser). In dark triangle
   mode no level may be left waiting for its plain background.

   Run from the parent of Apps (the Emulator folder):
     ~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/test/maps-contexts.lua
   Exit code 0 when every case is right. Each case runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, ribbon points at the start, dark triangle mode
local cases = {
   {"ribbon off", 0},
   {"ribbon on", 300},
   {"ribbon off, turned on in flight", 0, turnOn = true},
   {"ribbon off, dark, turned on in flight", 0, turnOn = true, dark = true},
   {"ribbon on, dark", 300, dark = true},
   {"another field, as in the browser", 300, other = true},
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
   print(string.format("maps-contexts: %d cases, %d failed", #cases, bad))
   os.exit(bad == 0 and 0 or 1)
end

local c = cases[n]
local fix = "maps-bds458"
local FW = dofile("Apps/TestMX/testmx.lua")
FW.setup{profile = "emu-ds24ii-606", fixture = {fix}, sandbox = true, model = "TestMX", mult = 300}

-- level 1's centre and heading, from the fixture
local fp = assert(io.open("Apps/TestMX/fixtures/" .. fix .. "/Apps/DFM-Maps/Maps/Fields.jsn"))
local txt = fp:read("a")
fp:close()
local function num(k) return tonumber(txt:match('"' .. k .. '"%s*:%s*(%-?[%d%.]+)')) end
local img = txt:match('"images"%s*:%s*(%b[])'):match("%b{}")
txt = img
local clat, clng, head = num("lat"), num("lng"), math.rad(num("heading"))

local ID = 4304521
local function sens(param, label, t)
   t.id, t.param, t.label, t.sensorName, t.valid, t.unit = ID, param, label, "MGPS", true, t.unit or ""
   t.decimals, t.value = t.decimals or 0, t.value or 0
   table.insert(FW.sensors, t)
   return t
end
sens(0, "MGPS", {type = 1})
local lat = sens(2, "Latitude", {type = 9})
local lng = sens(3, "Longitude", {type = 9, decimals = 3})
sens(4, "Quality", {type = 1, value = 1})
sens(5, "SatCount", {type = 1, value = 8})
sens(6, "Altitude", {type = 1, unit = "m", value = 115})
sens(8, "Speed", {type = 1, unit = "m/s", value = 10})
local function enc(d) -- degrees -> JETI degrees << 16 | minutes * 1000
   d = math.abs(d)
   local deg = math.floor(d)
   return (deg << 16) | math.floor((d - deg) * 60000 + 0.5)
end
local px, py = 0, 0
local function put(wobble)
   local x, y = px + wobble, py
   local e = x * math.cos(head) + y * math.sin(head)
   local nn = -x * math.sin(head) + y * math.cos(head)
   lat.valGPS = enc(clat + math.deg(nn / 6378137))
   lng.valGPS = enc(clng + math.deg(e / (6378137 * math.cos(math.rad(clat)))))
end
put(0)

FW.load{"DFM-Maps"}
FW.initApps{"DFM-Maps"}

-- the app's own locals, found through its loop function and the functions
-- it uses (the test hooks need UIDriver)
local seen = {}
local function find(f, want, depth)
   if seen[f] or depth > 6 then return end
   seen[f] = true
   for i = 1, 255 do
      local k, v = debug.getupvalue(f, i)
      if not k then break end
      if k == want then return f, i end
      if type(v) == "function" then
	 local g, j = find(v, want, depth + 1)
	 if g then return g, j end
      end
   end
end
local app = FW.app("DFM-Maps")
local function locate(name) seen = {}; return find(app.t.loop, name, 0) end
local function get(f, i) return (select(2, debug.getupvalue(f, i))) end
local cf, ci = locate("currentImage")
local ff, fi = locate("Field")
assert(cf and ff, "currentImage or Field not found")


local vf, vi = locate("variables")
local pf, pi = locate("fieldPNG")
local gf, gi = locate("Fields")
local sf, si = locate("setField")
assert(vf and pf and gf and sf, "app locals not found")
local V = get(vf, vi)
V.histMax, V.histMaxSet = c[2], c[2]
if c.dark then V.triEnabled, V.triColorMode = true, "Dark" end

local errs = {}
local function check(ok, msg) if not ok then errs[#errs + 1] = msg end end
local function count(t)
   local k = 0
   for _, v in pairs(t or {}) do if v then k = k + 1 end end
   return k
end

local last, w = 0, 0
FW.onFrame(function(now)
   if now - last >= 500 then last = now; w = 4 - w; put(w) end
end)
FW.run(20000)
px, py = 0, 600 -- out to the second level, so its image is read
FW.run(6000)
local Field = get(ff, fi)
check(Field and Field.images and #Field.images == 3, "no field with 3 images")
if #errs == 0 then
   local imgs = count(get(pf, pi))
   if c[2] == 0 then
      check(imgs == 2, "images read " .. imgs .. ", expected 2 (those visited)")
      check(count(Field.renderer) == 0, count(Field.renderer) .. " contexts with the ribbon off")
   end
   if c.turnOn then
      V.histMax = 300
      FW.run(15000)
   end
   if c[2] > 0 or c.turnOn then
      imgs = count(get(pf, pi))
      check(imgs == 3, "images read " .. imgs .. ", expected 3")
      check(count(Field.renderer) == 3, count(Field.renderer) .. " contexts, expected 3")
      check(Field.renderer[1], "level 1 has no context")
      check(Field.needBackground == nil, "a plain background was never painted")
   end
   if c.other then
      local Fs = get(gf, gi)
      local copy = {}
      for k, v in pairs(Field) do copy[k] = v end
      copy.renderer = nil
      Fs.OTHER = copy
      get(sf, si)("OTHER", true)
      check(count(Field.renderer) == 0, "the field left still holds " .. count(Field.renderer) .. " contexts")
      check(count(get(pf, pi)) == 0, "images still held")
      Fs.OTHER = nil
   end
end
if not c.other then
   local code = FW.finish()
   if code ~= 0 then errs[#errs + 1] = "exit code " .. tostring(code) end
end
print(string.format("%s: %s %s", #errs == 0 and "PASS" or "FAIL", c[1], table.concat(errs, "; ")))
os.exit(#errs == 0 and 0 or 1)
