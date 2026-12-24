local output_dir = "release-output/compiled-apps"

local function os_execute(cmd)
   io.stderr:write(string.format("[ %s exec] %s\n", arg[0], cmd))
   return os.execute(cmd)
end

local function fsize(path)
   local fh = io.open(path, "rb")
   if not fh then return 0 end
   local n = fh:seek("end")
   fh:close()
   return n
end

-- quote a path for the shell (sound file names have spaces, !, ...)
local function shq(s)
   return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Every .wav in an app's output folder goes to 16 kHz mono (as JETI's own
-- voice files), in place: the zip gets these, the repo keeps the recordings.
-- Runs after the app's folder is copied; before 2026-12-21 Maps' files were
-- resampled first and the copy put the originals back. -G: sox lowers the
-- gain if resampling would clip. Files already 16 kHz mono or lower are
-- left alone; a file sox can't read is shipped as it is, with a warning.
local function resample_wavs(dir)
   local f = assert(io.popen("find " .. shq(dir) .. " -type f -iname '*.wav'"))
   local n, before, after = 0, 0, 0
   for path in f:lines() do
      local info = io.popen("soxi -r " .. shq(path) .. " 2>/dev/null && soxi -c " .. shq(path) .. " 2>/dev/null")
      local rate = tonumber(info:read("l") or "")
      local chans = tonumber(info:read("l") or "")
      info:close()
      if not rate or not chans then
         io.stderr:write("WARNING: sox can't read " .. path .. ", shipped as it is\n")
      elseif rate > 16000 or chans > 1 then
         local tmp = path .. ".tmp.wav"
         local sz0 = fsize(path)
         if os.execute(string.format("sox -G %s -r 16000 -c 1 %s", shq(path), shq(tmp))) then
            assert(os.rename(tmp, path))
            n, before, after = n + 1, before + sz0, after + fsize(path)
         else
            os.remove(tmp)
            io.stderr:write("WARNING: sox failed on " .. path .. ", shipped as it is\n")
         end
      end
   end
   f:close()
   if n > 0 then
      io.stderr:write(string.format("[resample] %s: %d files, %.1f MB -> %.1f MB\n",
                                    dir, n, before / 1e6, after / 1e6))
   end
end

local function listing(path)
   f = assert(io.popen("ls -1 " .. path))
   s = {}
   for line in f:lines() do
      s[1+#s] = line
   end

   local _, _, exit_code = f:close()
   if exit_code == 0 then
      return s
   else
      return nil
   end
end

local app_settings = {
  ['DFM-Maps']  = {no_lc = true},
  ['DFM-InsP']  = {no_strip = true},
  ['DFM-SWT']   = {no_lc = true},
  ['DFM-Watt']  = {no_lc = true},
  ['DFM-Dial']  = {no_strip = true},
  ['DFM-TimG']  = {no_lc = true},
  ['DFM-Chute'] = {no_lc = true},
  ['DFM-SpdA']  = {no_lc = true},
  ['DFM-Smoke'] = {no_lc = true},
  ['CTU-DFM']   = {no_lc = true},
  ['Glass']     = {no_lc = true},
  ['DFM-HUD']   = {no_lc = true},
  ['DFM-BLE']   = {no_lc = true},  
  ['DFM-Rscu']   = {no_lc = true},
  ['DFM-Path']   = {no_lc = true}  
}

local function make_lc(lua_source, lc_out, no_strip)
   assert(
      os_execute(
         string.format('%sc %s -o %s %s',
                       arg[-1],
		       no_strip,
                       lc_out,
                       lua_source)))
end

local function build_app(app)
   os_execute(string.format("cp -r %s %s", app, output_dir))
   resample_wavs(string.format("%s/%s", output_dir, app))

   -- Find and load the lua source
   local lua_source = string.format('%s.lua', app)
   local app_chunk, err = loadfile(lua_source)
   if not app_chunk then
      lua_source = string.format('%s/%s.lua', app, app)
      app_chunk, err = loadfile(lua_source)
   end
   if not app_chunk then
      print(string.format("Cannot load: %s ", app))
      return nil
   end
   
   -- Compile main module if we are supposed to (it goes in the root)
   local lua_artifact = nil
   local ns
   if not (app_settings[app] and app_settings[app].no_strip) then
      ns = "-s"
   else
      ns = ""
   end
   if not (app_settings[app] and app_settings[app].no_lc) then
     lua_artifact = string.format('%s.lc', app)
     make_lc(lua_source, string.format("%s/%s", output_dir, lua_artifact), ns)
   else
     lua_artifact = string.format('%s.lua', app)
     assert(os_execute(string.format('cp %s %s/%s', lua_source, output_dir, lua_artifact)))
   end
   
   -- Compile secondary modules if there are any (they remain in app dir)
   local modules = listing(app)
   for _, f in ipairs(modules) do
      v = string.format('%s/%s', app, f)
      if v:sub(-4) == ".lua" and f ~= lua_source then
         make_lc(v, string.format("%s/%s.lc", output_dir,v:sub(1, -5)), ns)
      end
   end

   -- Run the chunk to get the returned table. An app whose version is
   -- shortened for the TX Applications list (about 6 characters show)
   -- gives its full version as release, and the build uses that
   local info = app_chunk()
   info.version = info.release or info.version

   -- Add the version and release date to App.json "in place"
   local json_filename = string.format('%s/App.json', app)
   assert(
      os_execute(
         string.format(
            "jq '. + {version: %q, releaseDate: %q}' %s >%s/%s",
            info.version,
            os.date("%a %e %b %Y %H:%M:%S %z"),
            json_filename,
            output_dir,
            json_filename)))

   -- Produce the zip. Every app has SensorE/ (emulator sensor configs) and
   -- UIDriver/ (test scripts and logs): they are for testing, not for the
   -- TX, so they stay out of the zip
   os_execute(string.format("mkdir -p %s", output_dir))
   zip_name = string.format('%s-v%s.zip', app, info.version)
   assert(
      os_execute(
         string.format(
            "cd %s && zip -r %s %s %s %s -x '%s/SensorE/*' '%s/UIDriver/*'",
            output_dir,
            --&&
            zip_name,
            lua_artifact,
            json_filename,
            app,
            app, app)))

   return {
      app = app,
      version = info.version,
      name = info.name,
      author = info.author,
      zip = zip_name
   }
end

local function rpad(s, l, c)
  return s .. string.rep(c or ' ', l - #s)
end

local function main()
   assert(os_execute(string.format("rm -rvf %s", output_dir)))
   assert(os_execute(string.format("mkdir -p %s", output_dir)))

   local rs = {}
   local go = function(a) 
      table.insert(rs, assert(build_app(a)))
   end

   local app_json_files = listing("*/App.json")

   for _, app_json_path in ipairs(app_json_files) do
      local subdir = app_json_path:match("(.*/)")
      subdir = subdir:sub(1, -2) -- Remove trailing slash
      go(subdir)
   end

   io.stderr:write("===========================================================================\n")
   for _, r in ipairs(rs) do
      io.stderr:write(string.format("%s%s%s\n",
                                    rpad(r.name, 30),
                                    rpad(tostring(r.version), 8),
                                    r.zip))
   end

   -----------
   local mf = io.open(string.format("%s/manifest.txt", output_dir), "w")
   for _, r in ipairs(rs) do
      mf:write(string.format("%s\n", r.zip))
   end
   mf:close()

end

main()
