--[[
   The release build (build/script.lua, on beta) runs each app's main file
   with plain Lua, no TX API, to read the version the app returns. Do the
   same here, so an app that touches system, lcd, form, ... at load is caught
   on dev, not when beta fails to build (Maps 10.0.1221b did).

   Run from the parent of Apps (the Emulator folder):
     <lua> Apps/TestMX/test/app-load.lua <App> ...
   For each app: Apps/<App>.lua if it is there, else Apps/<App>/<App>.lua
   (the build's order). Prints one line per app; exit code 0 if all load
   and return a table with a version.

   Coded by Claude Code with guidance from D. McQueeney
--]]

local bad, n = 0, 0
for _, app in ipairs(arg) do
   local file = "Apps/" .. app .. ".lua"
   local chunk, err = loadfile(file)
   if not chunk then
      file = "Apps/" .. app .. "/" .. app .. ".lua"
      chunk, err = loadfile(file)
   end
   n = n + 1
   if not chunk then
      bad = bad + 1
      print("FAIL: " .. app .. ": " .. tostring(err))
   else
      -- quiet: some apps print at load
      local p = print
      print = function() end
      local ok, info = pcall(chunk)
      print = p
      if not ok then
	 bad = bad + 1
	 print("FAIL: " .. app .. ": " .. tostring(info))
      elseif type(info) ~= "table" or info.version == nil then
	 bad = bad + 1
	 print("FAIL: " .. app .. ": " .. file .. " returns no version")
      else
	 print("ok: " .. app .. " " .. tostring(info.version))
      end
   end
end
print(string.format("app-load: %d apps, %d failed", n, bad))
os.exit(bad == 0 and 0 or 1)
