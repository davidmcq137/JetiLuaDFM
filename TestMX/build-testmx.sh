#!/bin/sh
# Build testmx and jeti-lc from Lua 5.3.1 with JETI model's changes.
#   testmx   one program that runs TestMitter: Lua with testmx_c.c and Lua
#            CJSON linked in
#   jeti-lc  compiles apps to .lc files for the transmitter (jeti-lc.c)
# Both use JETI's Lua: stock lua-5.3.1 from lua.org plus jeti-lua.patch
# (32-bit numbers, 0.5 == 0, JETI's bytecode and type numbers), published
# with JETI model's permission. So testmx can load the same .lc files the
# transmitter does.
#
# usage: TestMX/build-testmx.sh [jeti-lua-5.3.1-src-dir]
#   With no folder, downloads lua-5.3.1.tar.gz from lua.org into
#   TestMX/build/ (checked against lua.org's sha256), unpacks it as
#   build/lua-5.3.1-jeti and applies jeti-lua.patch. A folder you give must
#   already have JETI's changes.
# Output: TestMX/testmx and TestMX/jeti-lc (.exe on Windows). Run testmx
# like lua, from the Emulator folder:
#    Apps/TestMX/testmx Apps/TestMX/testmx.lua App
# Needs a C compiler (cc/gcc/clang; MinGW gcc in MSYS2 on Windows) and patch.
# Linux: TESTMX_STATIC=1 makes static programs (see below).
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
   LUASRC="$B/lua-5.3.1-jeti/src"
   if [ ! -f "$LUASRC/.jeti-patched" ]; then
      if [ -e "$B/lua-5.3.1-jeti" ]; then
         echo "$B/lua-5.3.1-jeti is there but not fully patched: move it away" >&2; exit 1
      fi
      mkdir -p "$B"
      if [ ! -f "$B/lua-5.3.1.tar.gz" ]; then
         curl -fsSL -o "$B/lua-5.3.1.tar.gz.part" https://www.lua.org/ftp/lua-5.3.1.tar.gz
         mv "$B/lua-5.3.1.tar.gz.part" "$B/lua-5.3.1.tar.gz"
      fi
      if command -v sha256sum >/dev/null; then got=$(sha256sum "$B/lua-5.3.1.tar.gz")
      else got=$(shasum -a 256 "$B/lua-5.3.1.tar.gz"); fi
      case "$got" in
         "$LUA_SHA256 "*) ;;
         *) echo "lua-5.3.1.tar.gz: wrong sha256: $got" >&2; exit 1 ;;
      esac
      # unpack into a fresh folder, patch, then give it its name
      T=$(mktemp -d "$B/unpack.XXXXXX")
      (cd "$T" && tar xzf "$B/lua-5.3.1.tar.gz")
      patch -p1 -d "$T/lua-5.3.1" < "$HERE/jeti-lua.patch"
      touch "$T/lua-5.3.1/src/.jeti-patched"
      mv "$T/lua-5.3.1" "$B/lua-5.3.1-jeti"
      rmdir "$T"
   fi
fi

case "$(uname -s)" in
   Linux*)  SYS="-DLUA_USE_POSIX -DLUA_USE_DLOPEN"; LIBS="-Wl,-E -ldl -lm"; X=""
            # TESTMX_STATIC=1: one static program for any x86-64 Linux (the
            # release build; jeti-lc too). No dlopen, and TestMitter's own copy of the
            # en_US order instead of the C library's locales
            if [ -n "$TESTMX_STATIC" ]; then
               SYS="-DLUA_USE_POSIX -DTESTMX_FORCE_OWN_COLL"; LIBS="-static -lm"
            fi ;;
   Darwin*) SYS="-DLUA_USE_POSIX -DLUA_USE_DLOPEN"; LIBS="-lm"; X="" ;;
   MINGW*|MSYS*|CYGWIN*) SYS=""; LIBS="-lm"; X=.exe ;;
   *) echo "unknown system $(uname -s)" >&2; exit 1 ;;
esac

# Lua's sources, less linit.c (testmx_init.c replaces it) and luac.c
SRCS=""
for f in "$LUASRC"/*.c; do
   case "$(basename "$f")" in linit.c|luac.c) ;; *) SRCS="$SRCS $f" ;; esac
done

# -DLUA_COMPAT_5_2 as in stock Lua's Makefile (bit32 and friends);
# testmx_coll.h: string order from testmx_c.c (glibc's en_US order on
# macOS and Windows too; see there)
# (LUA_32BITS and LUA_FLOORN2I come from JETI's luaconf.h)
$CC -O2 -Wall -DLUA_COMPAT_5_2 -include "$HERE/testmx_coll.h" $SYS \
    -I"$LUASRC" -I"$HERE/cjson" -o "$HERE/testmx$X" \
    $SRCS "$HERE/testmx_init.c" "$HERE/testmx_c.c" \
    "$HERE/cjson/lua_cjson.c" "$HERE/cjson/strbuf.c" "$HERE/cjson/fpconv.c" $LIBS
echo "built $HERE/testmx$X from $LUASRC"
"$HERE/testmx$X" -e 'assert(math.maxinteger == 2147483647 and 0.5 == 0, "not a JETI-like Lua")
                 assert(string.dump(function() end):byte(14) == 4, "not JETI bytecode (string sizes)")
                 assert(type(print) == "function" and type(io.stdout) == "userdata", "type() names")
                 assert(require("testmx_c").fs and require("cjson").encode)
                 print("check: JETI Lua (32-bit, FLOORN2I, bytecode), testmx_c and cjson built in")'

# jeti-lc: the same Lua, less lua.c (it has its own main)
JSRCS=""
for f in $SRCS; do
   case "$(basename "$f")" in lua.c) ;; *) JSRCS="$JSRCS $f" ;; esac
done
$CC -O2 -Wall -DLUA_COMPAT_5_2 $SYS -I"$LUASRC" -o "$HERE/jeti-lc$X" \
    $JSRCS "$LUASRC/linit.c" "$HERE/jeti-lc.c" $LIBS
echo "built $HERE/jeti-lc$X"
"$HERE/jeti-lc$X" --version
