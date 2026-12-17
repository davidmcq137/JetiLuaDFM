#!/bin/sh
# Build testmx: one program that runs TestMitter, made from stock Lua 5.3.1
# (lua.org, compiled unchanged) with the JETI number settings LUA_32BITS
# (32-bit integers and floats) and LUA_FLOORN2I (0.5 == 0 is true), plus
# testmx_c.c and Lua CJSON linked in. No shared library, no JETI code.
#
# usage: TestMX/build-testmx.sh [lua-5.3.1-src-dir]
#   With no folder, downloads lua-5.3.1.tar.gz from lua.org into
#   TestMX/build/ (checked against lua.org's sha256) and builds from that.
# Output: TestMX/testmx (TestMX/testmx.exe on Windows). Run it like lua,
# from the Emulator folder:  Apps/TestMX/testmx Apps/TestMX/testmx.lua App
# Needs a C compiler (cc/gcc/clang; MinGW gcc in MSYS2 on Windows).
# Linux: TESTMX_STATIC=1 makes a static program (see below).
#
# Coded by Claude Code with guidance from D. McQueeney
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
LUA_SHA256=072767aad6cc2e62044a66e8562f51770d941e972dc1e4068ba719cd8bffac17
CC=${CC:-cc}

if [ -n "$1" ]; then
   LUASRC=$(cd "$1" && pwd)
else
   B="$HERE/build"
   LUASRC="$B/lua-5.3.1/src"
   if [ ! -f "$LUASRC/lua.c" ]; then
      mkdir -p "$B"
      curl -fsSL -o "$B/lua-5.3.1.tar.gz" https://www.lua.org/ftp/lua-5.3.1.tar.gz
      if command -v sha256sum >/dev/null; then got=$(sha256sum "$B/lua-5.3.1.tar.gz")
      else got=$(shasum -a 256 "$B/lua-5.3.1.tar.gz"); fi
      case "$got" in
         "$LUA_SHA256 "*) ;;
         *) echo "lua-5.3.1.tar.gz: wrong sha256: $got" >&2; exit 1 ;;
      esac
      (cd "$B" && tar xzf lua-5.3.1.tar.gz)
   fi
fi

case "$(uname -s)" in
   Linux*)  SYS="-DLUA_USE_POSIX -DLUA_USE_DLOPEN"; LIBS="-Wl,-E -ldl -lm"; EXE=testmx
            # TESTMX_STATIC=1: one static program for any x86-64 Linux (the
            # release build). No dlopen, and TestMitter's own copy of the
            # en_US order instead of the C library's locales
            if [ -n "$TESTMX_STATIC" ]; then
               SYS="-DLUA_USE_POSIX -DTESTMX_FORCE_OWN_COLL"; LIBS="-static -lm"
            fi ;;
   Darwin*) SYS="-DLUA_USE_POSIX -DLUA_USE_DLOPEN"; LIBS="-lm"; EXE=testmx ;;
   MINGW*|MSYS*|CYGWIN*) SYS=""; LIBS="-lm"; EXE=testmx.exe ;;
   *) echo "unknown system $(uname -s)" >&2; exit 1 ;;
esac

# stock Lua's sources, less linit.c (testmx_init.c replaces it) and luac.c
SRCS=""
for f in "$LUASRC"/*.c; do
   case "$(basename "$f")" in linit.c|luac.c) ;; *) SRCS="$SRCS $f" ;; esac
done

# -DLUA_COMPAT_5_2 as in stock Lua's Makefile (bit32 and friends);
# testmx_coll.h: string order from testmx_c.c (glibc's en_US order on
# macOS and Windows too; see there)
$CC -O2 -Wall -DLUA_COMPAT_5_2 -DLUA_32BITS -DLUA_FLOORN2I=1 -include "$HERE/testmx_coll.h" $SYS \
    -I"$LUASRC" -I"$HERE/cjson" -o "$HERE/$EXE" \
    $SRCS "$HERE/testmx_init.c" "$HERE/testmx_c.c" \
    "$HERE/cjson/lua_cjson.c" "$HERE/cjson/strbuf.c" "$HERE/cjson/fpconv.c" $LIBS
echo "built $HERE/$EXE from $LUASRC"
"$HERE/$EXE" -e 'assert(math.maxinteger == 2147483647 and 0.5 == 0, "not a JETI-like Lua")
                 assert(require("testmx_c").fs and require("cjson").encode)
                 print("check: 32-bit integers, FLOORN2I, testmx_c and cjson built in")'
