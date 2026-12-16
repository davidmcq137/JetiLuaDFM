--[[
   DFM-Maps' auto-zoom in the map view: an MGPS flown to points given in the
   frame of the first image in the field's file (17) (x right, y up, m from its centre).
   Maps should zoom out only when a wider image shows the point, go straight
   to that image, and stay put for a point behind the images' shared bottom
   edge. On 458 px maps 17 and the half levels are skipped (16/15/14).

   Run from the parent of Apps (the Emulator folder):
     ~/lua-5.3.1-Jeti-typefix/src/lua Apps/TestMX/test/maps-zoom.lua
   Exit code 0 when every case is right. Each case runs in its own process.

   Coded by Claude Code with guidance from D. McQueeney
--]]

-- name, fixture, profile, number of levels, then {x, y, expected image file}...
local W, L = {"maps-bds458", "emu-ds24ii-606", 3}, {"maps-bds320", "ds24-508", 7}
local cases = {
   {"458 at the centre", W, {0, 0, "16"}},
   {"458 in front", W, {0, 300, "16"}},
   {"458 just behind the edge", W, {0, -165, "16"}},
   {"458 far behind the edge", W, {0, -600, "16"}},
   {"458 behind, then in front again", W, {0, -600, "16"}, {0, 0, "16"}},
   {"458 one level out", W, {0, 600, "15"}},
   {"458 one level out, to the side", W, {600, 300, "15"}},
   {"458 skips a level", W, {0, 1500, "14"}},
   {"458 out, then behind", W, {0, 600, "15"}, {0, -300, "15"}},
   {"458 behind, then out", W, {0, -300, "16"}, {0, 600, "15"}, {0, 0, "15"}},
   {"458 beyond every image", W, {0, 6000, "16"}},
   {"458 to the side and behind", W, {300, -300, "16"}},
   {"320 at the centre", L, {0, 0, "17"}},
   {"320 just behind the edge", L, {0, -78, "17"}},
   {"320 far behind the edge", L, {0, -500, "17"}},
   {"320 half level", L, {0, 100, "16.5"}},
   {"320 skips levels", L, {0, 400, "15"}},
   {"320 out, then behind", L, {0, 100, "16.5"}, {0, -300, "16.5"}},
}

local n = tonumber(arg[1])
if not n then
   local bad = 0
   for i, c in ipairs(cases) do
      local cmd = string.format('"%s" "%s" %d', arg[-1], arg[0], i)
      -- Windows' cmd.exe drops the first and last quote: quote it all once more
      if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
      if not os.execute(cmd) then
	 bad = bad + 1
      end
   end
   print(string.format("maps-zoom: %d cases, %d failed", #cases, bad))
   os.exit(bad == 0 and 0 or 1)
end

local c = cases[n]
local fix, profile, levels = c[2][1], c[2][2], c[2][3]
local FW = dofile("Apps/TestMX/testmx.lua")
-- 300%: the TX setting the app asks for; image loads need it
FW.setup{profile = profile, fixture = {fix}, sandbox = true, model = "TestMX", mult = 300}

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

local last, w = 0, 0
FW.onFrame(function(now) -- move a little, so that there are new positions
   if now - last >= 500 then last = now; w = 4 - w; put(w) end
end)
FW.run(20000) -- field found and images read
local Field = get(ff, fi)
local errs = {}
if not Field or not Field.images then errs[#errs + 1] = "no field" else
   if #Field.images ~= levels then
      errs[#errs + 1] = string.format("%d levels, expected %d", #Field.images, levels)
   end
   for k = 3, #c do
      px, py = c[k][1], c[k][2]
      FW.run(6000)
      local i = get(cf, ci)
      local got = i and Field.images[i].file:match("([%d%.]+)%.png$")
      if got ~= c[k][3] then
	 errs[#errs + 1] = string.format("(%d, %d): image %s, expected %s", px, py, tostring(got), c[k][3])
      end
   end
end
local code = FW.finish()
if code ~= 0 then errs[#errs + 1] = "exit code " .. tostring(code) end
print(string.format("%s: %s %s", #errs == 0 and "PASS" or "FAIL", c[1], table.concat(errs, "; ")))
os.exit(#errs == 0 and 0 or 1)
