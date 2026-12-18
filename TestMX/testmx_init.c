/*
   testmx_init.c: luaL_openlibs for the testmx program

   Used in place of Lua's linit.c when TestMX/build-testmx.sh builds
   testmx: the same standard libraries, plus TestMitter's C helpers
   (testmx_c) and Lua CJSON (cjson) in package.preload, so testmx.lua finds
   them without a shared library. Lua 5.3.1's own files are compiled with
   only JETI model's changes (jeti-lua.patch).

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
*/

#define linit_c
#define LUA_LIB

#include <stddef.h>

#include "lua.h"
#include "lualib.h"
#include "lauxlib.h"

int luaopen_testmx_c(lua_State *L);
int luaopen_cjson(lua_State *L);

static const luaL_Reg loadedlibs[] = {
   {"_G", luaopen_base},
   {LUA_LOADLIBNAME, luaopen_package},
   {LUA_COLIBNAME, luaopen_coroutine},
   {LUA_TABLIBNAME, luaopen_table},
   {LUA_IOLIBNAME, luaopen_io},
   {LUA_OSLIBNAME, luaopen_os},
   {LUA_STRLIBNAME, luaopen_string},
   {LUA_MATHLIBNAME, luaopen_math},
   {LUA_UTF8LIBNAME, luaopen_utf8},
   {LUA_DBLIBNAME, luaopen_debug},
#if defined(LUA_COMPAT_BITLIB)
   {LUA_BITLIBNAME, luaopen_bit32},
#endif
   {NULL, NULL}
};

static const luaL_Reg preloaded[] = {
   {"testmx_c", luaopen_testmx_c},
   {"cjson", luaopen_cjson},
   {NULL, NULL}
};

LUALIB_API void luaL_openlibs(lua_State *L) {
   const luaL_Reg *lib;
   for (lib = loadedlibs; lib->func; lib++) {
      luaL_requiref(L, lib->name, lib->func, 1);
      lua_pop(L, 1);
   }
   luaL_getsubtable(L, LUA_REGISTRYINDEX, "_PRELOAD");
   for (lib = preloaded; lib->func; lib++) {
      lua_pushcfunction(L, lib->func);
      lua_setfield(L, -2, lib->name);
   }
   lua_pop(L, 1);
}
