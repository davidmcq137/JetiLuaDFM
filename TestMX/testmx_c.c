/*
   testmx_c: C helpers for TestMitter (the fake JETI firmware)

   - gps: the JETI gps library, measured with GpsTest on emulator 6.06 and
     a DS-24 on firmware 5.08 (identical results). GpsPoints hold doubles;
     numbers only drop to lua_Number (float32 in the LUA_32BITS build) when
     they are returned to Lua, as on the TX. Formulas: haversine distance
     and great-circle bearing/destination on a sphere of R = 6378137 m plus
     the first point's altitude; Web Mercator with 256 px tiles (m2px and
     px2m in float32, as measured).
   - ms():        monotonic wall clock, ms since the module loaded
   - sleep(ms):   sleep that many ms (paced mode)
   - collate(n):  glibc's en_US.UTF-8 string order off glibc (testmx)
   - fs:          the folder calls TestMitter's file layers need (list,
                  isdir, mkdirp, mkdtemp, rmrun), so it runs without a
                  Unix shell (macOS, Windows)

   Two ways to build it:
   - TestMX/build.sh: testmx_c.so, loaded by a desktop Lua with
     package.loadlib("Apps/TestMX/testmx_c.so", "luaopen_testmx_c")
   - TestMX/build-testmx.sh: one program, testmx, made from stock Lua 5.3.1
     with this file and Lua CJSON linked in (Linux, macOS, Windows/MinGW)

   Coded by Claude Code with guidance from D. McQueeney
*/

#ifdef _WIN32
#include <windows.h>
#define TESTMX_EXPORT __declspec(dllexport)
#else
#define _POSIX_C_SOURCE 200809L
#ifdef __APPLE__
#define _DARWIN_C_SOURCE        /* mkdtemp */
#endif
#include <dirent.h>
#include <errno.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>
#define TESTMX_EXPORT
#endif
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "lua.h"
#include "lauxlib.h"

#define GPS_META "GpsPoint"
#define EARTH_R 6378137.0
#define TILE 256.0

typedef struct { double lat, lng, alt; } GpsPoint;

static const double PI = 3.14159265358979323846;
static double rad(double d) { return d * PI / 180.0; }
static double deg(double r) { return r * 180.0 / PI; }

/* a number or a numeric string as a double; strings keep full precision */
static double getd(lua_State *L, int i) {
   if (lua_type(L, i) == LUA_TSTRING) {
      const char *s = lua_tostring(L, i);
      char *end;
      double v = strtod(s, &end);
      if (end == s) luaL_argerror(L, i, "number expected");
      return v;
   }
   return (double)luaL_checknumber(L, i);
}

static double optd(lua_State *L, int i, double def) {
   return lua_isnoneornil(L, i) ? def : getd(L, i);
}

static GpsPoint *checkpt(lua_State *L, int i) {
   return (GpsPoint *)luaL_checkudata(L, i, GPS_META);
}

static GpsPoint *pushpt(lua_State *L, double lat, double lng, double alt) {
   GpsPoint *p = (GpsPoint *)lua_newuserdata(L, sizeof(GpsPoint));
   p->lat = lat; p->lng = lng; p->alt = alt;
   luaL_setmetatable(L, GPS_META);
   return p;
}

/* gps.newPoint(lat, lng [, alt]) or gps.newPoint(point) */
static int l_newPoint(lua_State *L) {
   GpsPoint *src = (GpsPoint *)luaL_testudata(L, 1, GPS_META);
   if (src) { pushpt(L, src->lat, src->lng, src->alt); return 1; }
   double lat = getd(L, 1), lng = getd(L, 2), alt = optd(L, 3, 0.0);
   pushpt(L, lat, lng, alt);
   return 1;
}

/* the second position: a point at i, or lat/lng at i and i+1 (altitude 0) */
static GpsPoint second(lua_State *L, int i) {
   GpsPoint q;
   GpsPoint *p = (GpsPoint *)luaL_testudata(L, i, GPS_META);
   if (p) return *p;
   q.lat = getd(L, i); q.lng = getd(L, i + 1); q.alt = 0.0;
   return q;
}

static int l_getDistance(lua_State *L) {
   GpsPoint a = *checkpt(L, 1), b = second(L, 2);
   double f1 = rad(a.lat), f2 = rad(b.lat);
   double df = f2 - f1, dl = rad(b.lng - a.lng);
   double h = sin(df / 2) * sin(df / 2)
      + cos(f1) * cos(f2) * sin(dl / 2) * sin(dl / 2);
   double c = 2 * atan2(sqrt(h), sqrt(1 - h));
   lua_pushnumber(L, (lua_Number)((EARTH_R + a.alt) * c));
   return 1;
}

static int l_getBearing(lua_State *L) {
   GpsPoint a = *checkpt(L, 1), b = second(L, 2);
   double f1 = rad(a.lat), f2 = rad(b.lat), dl = rad(b.lng - a.lng);
   double y = sin(dl) * cos(f2);
   double x = cos(f1) * sin(f2) - sin(f1) * cos(f2) * cos(dl);
   double t = fmod(deg(atan2(y, x)) + 360.0, 360.0);
   lua_pushnumber(L, (lua_Number)t);
   return 1;
}

/* gps.getDestination(point, distance, bearing [, altitude]) */
static int l_getDestination(lua_State *L) {
   GpsPoint a = *checkpt(L, 1);
   double d = getd(L, 2), brg = rad(getd(L, 3));
   double alt = optd(L, 4, a.alt);
   double dr = d / (EARTH_R + alt);
   double f1 = rad(a.lat), l1 = rad(a.lng);
   double f2 = asin(sin(f1) * cos(dr) + cos(f1) * sin(dr) * cos(brg));
   double l2 = l1 + atan2(sin(brg) * sin(dr) * cos(f1),
                          cos(dr) - sin(f1) * sin(f2));
   double lng = fmod(deg(l2) + 540.0, 360.0) - 180.0;
   pushpt(L, deg(f2), lng, a.alt);
   return 1;
}

static int l_getValue(lua_State *L) {
   GpsPoint *p = checkpt(L, 1);
   lua_pushnumber(L, (lua_Number)p->lat);
   lua_pushnumber(L, (lua_Number)p->lng);
   return 2;
}

static int l_getString(lua_State *L) {
   GpsPoint *p = checkpt(L, 1);
   char b[64];
   snprintf(b, sizeof b, "%.8f", p->lat); lua_pushstring(L, b);
   snprintf(b, sizeof b, "%.8f", p->lng); lua_pushstring(L, b);
   return 2;
}

/* Web Mercator world pixels at zoom z */
static double world(double z) { return TILE * pow(2.0, z); }
static double mx(double lng, double z) { return (lng + 180.0) / 360.0 * world(z); }
static double my(double lat, double z) {
   double f = rad(lat);
   return (1.0 - log(tan(f) + 1.0 / cos(f)) / PI) / 2.0 * world(z);
}
static double ilng(double x, double z) { return x / world(z) * 360.0 - 180.0; }
static double ilat(double y, double z) {
   double n = PI * (1.0 - 2.0 * y / world(z));
   return deg(atan(sinh(n)));
}

/* gps.getLcdXY(point, topLeft, zoom) */
static int l_getLcdXY(lua_State *L) {
   GpsPoint *p = checkpt(L, 1), *tl = checkpt(L, 2);
   double z = getd(L, 3);
   lua_pushnumber(L, (lua_Number)(mx(p->lng, z) - mx(tl->lng, z)));
   lua_pushnumber(L, (lua_Number)(my(p->lat, z) - my(tl->lat, z)));
   return 2;
}

/* gps.getLL(x, y, topLeft, zoom) */
static int l_getLL(lua_State *L) {
   double x = getd(L, 1), y = getd(L, 2);
   GpsPoint *tl = checkpt(L, 3);
   double z = getd(L, 4);
   pushpt(L, ilat(my(tl->lat, z) + y, z), ilng(mx(tl->lng, z) + x, z), 0.0);
   return 1;
}

/* gps.offset(point, dx, dy, zoom): moves the point, returns nothing */
static int l_offset(lua_State *L) {
   GpsPoint *p = checkpt(L, 1);
   double dx = getd(L, 2), dy = getd(L, 3), z = getd(L, 4);
   double nx = mx(p->lng, z) + dx, ny = my(p->lat, z) + dy;
   p->lat = ilat(ny, z);
   p->lng = ilng(nx, z);
   return 0;
}

/* metres per pixel at the point's latitude. Unlike the rest of the
   library this is float32 maths on the TX: cosf, then float products
   (fitted to all 12 m2px/px2m results of GpsTest; double maths misses
   the 60 degree pair by one float32 step) */
static float mpp(GpsPoint *p, double z) {
   float c = cosf((float)rad(p->lat));
   return ((float)(2.0 * PI * EARTH_R) * c) / (float)world(z);
}

static int l_m2px(lua_State *L) {
   GpsPoint *p = checkpt(L, 1);
   float x = (float)optd(L, 2, 0.0), y = (float)optd(L, 3, 0.0);
   float k = mpp(p, getd(L, 4));
   lua_pushnumber(L, (lua_Number)(x / k));
   lua_pushnumber(L, (lua_Number)(y / k));
   return 2;
}

static int l_px2m(lua_State *L) {
   GpsPoint *p = checkpt(L, 1);
   float x = (float)optd(L, 2, 0.0), y = (float)optd(L, 3, 0.0);
   float k = mpp(p, getd(L, 4));
   lua_pushnumber(L, (lua_Number)(x * k));
   lua_pushnumber(L, (lua_Number)(y * k));
   return 2;
}

/* ---- wall clock and sleep (paced mode) ---- */

#ifdef _WIN32
static LARGE_INTEGER qpf, qp0;

static void clock_start(void) {
   QueryPerformanceFrequency(&qpf);
   QueryPerformanceCounter(&qp0);
}

/* ms since load, as an integer (fits 32 bits for 24 days) */
static int l_ms(lua_State *L) {
   LARGE_INTEGER t;
   QueryPerformanceCounter(&t);
   double ms = (double)(t.QuadPart - qp0.QuadPart) * 1000.0 / (double)qpf.QuadPart;
   lua_pushinteger(L, (lua_Integer)ms);
   return 1;
}

static int l_sleep(lua_State *L) {
   double ms = (double)luaL_checknumber(L, 1);
   if (ms > 0) Sleep((DWORD)ms);
   return 0;
}
#else
static struct timespec t0;

static void clock_start(void) {
   clock_gettime(CLOCK_MONOTONIC, &t0);
}

/* ms since load, as an integer (fits 32 bits for 24 days) */
static int l_ms(lua_State *L) {
   struct timespec t;
   clock_gettime(CLOCK_MONOTONIC, &t);
   double ms = (t.tv_sec - t0.tv_sec) * 1000.0 + (t.tv_nsec - t0.tv_nsec) / 1e6;
   lua_pushinteger(L, (lua_Integer)ms);
   return 1;
}

static int l_sleep(lua_State *L) {
   double ms = (double)luaL_checknumber(L, 1);
   if (ms > 0) {
      struct timespec t;
      t.tv_sec = (time_t)(ms / 1000.0);
      t.tv_nsec = (long)((ms - t.tv_sec * 1000.0) * 1e6);
      nanosleep(&t, NULL);
   }
   return 0;
}
#endif

/* ---- string collation (string < in Lua) ----

   build-testmx.sh compiles Lua with -Dstrcoll=testmx_strcoll, so every
   string comparison comes here. With glibc the host strcoll is used, as
   before (the emulator's order is glibc's). Elsewhere (macOS, Windows),
   collate("en_US.UTF-8") switches to the copy of glibc's order below and
   collate("C") to byte order, so the emulator profile sorts the same on
   every system. The .so build (build.sh) leaves strcoll alone.

   Known difference: glibc lets punctuation right after a digit or '$'
   count before case, in a way not modelled here; it only matters for
   strings whose letters and digits are the same (fuzzed: 41 in 2,000,000
   dense random pairs differ, 0 over all printable ASCII).
*/
#ifdef strcoll
#undef strcoll
int strcoll(const char *, const char *);
int testmx_strcoll(const char *, const char *);
#define TESTMX_OWN_STRCOLL 1
#endif

/* (-DTESTMX_FORCE_OWN_COLL: the copy on glibc too, to test it on Linux) */
#if defined(TESTMX_OWN_STRCOLL) && (!defined(__GLIBC__) || defined(TESTMX_FORCE_OWN_COLL))

/* glibc's en_US.UTF-8 order for ASCII, measured (glibc 2.31 and 2.39):
   1. letters and digits, case ignored, digits before letters; '$' counts
      too, before the digits; all other punctuation and controls ignored
   2. case: lowercase before uppercase, at the first letter that differs
   3. punctuation: position by position, each punctuation character by
      its rank in PUNCT, any other character after all of them
   Bytes >= 128 count in step 1 after the letters, by byte value (glibc
   would sort accented letters with their base letter: not modelled). */
static const char PUNCT[] =
   "\x01\x02\x03\x04\x05\x06\x07\x08\x0e\x0f\x10\x11\x12\x13\x14\x15\x16"
   "\x17\x18\x19\x1a\x1b\x1c\x1d\x1e\x1f\x7f\t\n\x0b\x0c\r !\"#%&'()*+,-./"
   ":;<=>?@[\\]^_`{|}~";

static int w1(unsigned char c) {        /* step 1 weight, 0 = ignored */
   if (c == '$') return 1;
   if (c >= '0' && c <= '9') return 2 + (c - '0');
   if (c >= 'a' && c <= 'z') return 12 + (c - 'a');
   if (c >= 'A' && c <= 'Z') return 12 + (c - 'A');
   if (c >= 128) return 38 + (c - 128);
   return 0;
}

static int w4(unsigned char c) {        /* step 3 weight */
   const char *p = w1(c) ? NULL : strchr(PUNCT, c);
   return p && c ? 1 + (int)(p - PUNCT) : 1000;
}

static int collEnUS(const unsigned char *a, const unsigned char *b) {
   const unsigned char *x = a, *y = b;
   int level;
   for (level = 1; level <= 3; level++) {
      x = a; y = b;
      for (;;) {
	 int wx = 0, wy = 0;
	 if (level < 3) {
	    while (*x && !w1(*x)) x++;
	    while (*y && !w1(*y)) y++;
	 }
	 if (!*x || !*y) {
	    if (*x || *y) return *x ? 1 : -1;
	    break;
	 }
	 if (level == 1) { wx = w1(*x); wy = w1(*y); }
	 else if (level == 2) { wx = (*x >= 'A' && *x <= 'Z'); wy = (*y >= 'A' && *y <= 'Z'); }
	 else { wx = w4(*x); wy = w4(*y); }
	 if (wx != wy) return wx < wy ? -1 : 1;
	 x++; y++;
      }
   }
   return 0;
}

static int collMode;     /* 0 host strcoll, 1 en_US (glibc's), 2 bytes */

int testmx_strcoll(const char *a, const char *b) {
   if (collMode == 1) return collEnUS((const unsigned char *)a, (const unsigned char *)b);
   if (collMode == 2) return strcmp(a, b);
   return strcoll(a, b);
}

/* collate(name) -> true if handled here, false to use os.setlocale */
static int l_collate(lua_State *L) {
   const char *n = luaL_checkstring(L, 1);
   if (strcmp(n, "en_US.UTF-8") == 0) collMode = 1;
   else if (strcmp(n, "C") == 0 || strcmp(n, "POSIX") == 0) collMode = 2;
   else { collMode = 0; lua_pushboolean(L, 0); return 1; }
   lua_pushboolean(L, 1);
   return 1;
}

#else

#ifdef TESTMX_OWN_STRCOLL
int testmx_strcoll(const char *a, const char *b) { return strcoll(a, b); }
#endif

static int l_collate(lua_State *L) {
   luaL_checkstring(L, 1);
   lua_pushboolean(L, 0);
   return 1;
}

#endif

/* ---- folders, for TestMitter's file layers (no shell commands) ----

   fs.list(path)    -> {{name, isFolder, size}, ...}; {} if no such folder.
                       Like "find -mindepth 1 -maxdepth 1": a symlink is
                       not followed, so it is listed as a file
   fs.isdir(path)   -> true if path is a folder (symlinks followed)
   fs.mkdirp(path)  -> true; makes the folder and its parents
   fs.mkdtemp()     -> a new empty folder testmx-run-XXXXXX in the system
                       temp folder, or nil, message
   fs.rmrun(path)   -> true; deletes a run folder and everything in it.
                       Refuses (error) any folder whose name doesn't start
                       with testmx-run-, and never follows a symlink out
*/

#define RUN_PREFIX "testmx-run-"

static int isRunFolder(const char *p) {
   const char *b = p, *s;
   for (s = p; *s; s++) if (*s == '/' || *s == '\\') b = s + 1;
   return strncmp(b, RUN_PREFIX, strlen(RUN_PREFIX)) == 0 && strlen(b) > strlen(RUN_PREFIX);
}

static void pushEntry(lua_State *L, int i, const char *name, int isDir, double size) {
   lua_createtable(L, 3, 0);
   lua_pushstring(L, name);
   lua_rawseti(L, -2, 1);
   lua_pushboolean(L, isDir);
   lua_rawseti(L, -2, 2);
   lua_pushinteger(L, (lua_Integer)size);   /* lua_Number is float32 here */
   lua_rawseti(L, -2, 3);
   lua_rawseti(L, -2, i);
}

/* mkdir every prefix of path that ends at a separator, then path itself */
static void mkdirAll(char *p, int (*mk)(const char *)) {
   char *s;
   for (s = p + 1; *s; s++) {
      if (*s == '/' || *s == '\\') {
	 char c = *s;
	 *s = 0;
	 mk(p);
	 *s = c;
      }
   }
   mk(p);
}

#ifdef _WIN32

static int l_list(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
   WIN32_FIND_DATAA fd;
   HANDLE h;
   int i = 0;
   lua_pushfstring(L, "%s\\*", path);
   lua_newtable(L);
   h = FindFirstFileA(lua_tostring(L, -2), &fd);
   if (h == INVALID_HANDLE_VALUE) return 1;
   do {
      if (strcmp(fd.cFileName, ".") == 0 || strcmp(fd.cFileName, "..") == 0) continue;
      pushEntry(L, ++i, fd.cFileName, (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0,
		(double)fd.nFileSizeHigh * 4294967296.0 + (double)fd.nFileSizeLow);
   } while (FindNextFileA(h, &fd));
   FindClose(h);
   return 1;
}

static int l_isdir(lua_State *L) {
   DWORD a = GetFileAttributesA(luaL_checkstring(L, 1));
   lua_pushboolean(L, a != INVALID_FILE_ATTRIBUTES && (a & FILE_ATTRIBUTE_DIRECTORY));
   return 1;
}

static int mk1(const char *p) { return CreateDirectoryA(p, NULL) ? 0 : -1; }

static int l_mkdtemp(lua_State *L) {
   char tmp[MAX_PATH + 1], dir[MAX_PATH + 64];
   DWORD n = GetTempPathA(sizeof tmp, tmp);
   int k;
   if (n == 0 || n > MAX_PATH) { lua_pushnil(L); lua_pushstring(L, "no temp folder"); return 2; }
   for (k = 0; k < 1000; k++) {
      unsigned r = (unsigned)GetTickCount() ^ ((unsigned)GetCurrentProcessId() << 16) ^ (unsigned)(k * 2654435761u);
      sprintf(dir, "%s" RUN_PREFIX "%06x", tmp, r & 0xFFFFFF);
      if (CreateDirectoryA(dir, NULL)) {
	 char *s;
	 for (s = dir; *s; s++) if (*s == '\\') *s = '/';
	 lua_pushstring(L, dir);
	 return 1;
      }
   }
   lua_pushnil(L); lua_pushstring(L, "can't make a run folder");
   return 2;
}

static void rmtree(const char *p) {
   WIN32_FIND_DATAA fd;
   char pat[MAX_PATH + 4], sub[2 * MAX_PATH + 2];
   HANDLE h;
   if (strlen(p) > MAX_PATH) return;
   sprintf(pat, "%s\\*", p);
   h = FindFirstFileA(pat, &fd);
   if (h != INVALID_HANDLE_VALUE) {
      do {
	 if (strcmp(fd.cFileName, ".") == 0 || strcmp(fd.cFileName, "..") == 0) continue;
	 sprintf(sub, "%s\\%s", p, fd.cFileName);
	 if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) &&
	     !(fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) {
	    rmtree(sub);
	 } else if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
	    RemoveDirectoryA(sub);      /* a junction: remove the link only */
	 } else {
	    SetFileAttributesA(sub, FILE_ATTRIBUTE_NORMAL);
	    DeleteFileA(sub);
	 }
      } while (FindNextFileA(h, &fd));
      FindClose(h);
   }
   RemoveDirectoryA(p);
}

#else  /* POSIX */

static int l_list(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
   DIR *d = opendir(path);
   struct dirent *e;
   int i = 0;
   lua_newtable(L);
   if (!d) return 1;
   while ((e = readdir(d)) != NULL) {
      struct stat st;
      if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
      lua_pushfstring(L, "%s/%s", path, e->d_name);
      if (lstat(lua_tostring(L, -1), &st) == 0) {
	 lua_pop(L, 1);
	 pushEntry(L, ++i, e->d_name, S_ISDIR(st.st_mode), (double)st.st_size);
      } else {
	 lua_pop(L, 1);
      }
   }
   closedir(d);
   return 1;
}

static int l_isdir(lua_State *L) {
   struct stat st;
   lua_pushboolean(L, stat(luaL_checkstring(L, 1), &st) == 0 && S_ISDIR(st.st_mode));
   return 1;
}

static int mk1(const char *p) { return mkdir(p, 0777); }

static int l_mkdtemp(lua_State *L) {
   const char *t = getenv("TMPDIR");
   luaL_Buffer b;
   char *s;
   if (!t || !*t) t = "/tmp";
   lua_pushfstring(L, "%s%s" RUN_PREFIX "XXXXXX", t, t[strlen(t) - 1] == '/' ? "" : "/");
   s = (char *)malloc(lua_rawlen(L, -1) + 1);
   if (!s) return luaL_error(L, "out of memory");
   strcpy(s, lua_tostring(L, -1));
   lua_pop(L, 1);
   if (!mkdtemp(s)) {
      free(s);
      lua_pushnil(L); lua_pushstring(L, strerror(errno));
      return 2;
   }
   luaL_buffinit(L, &b);
   luaL_addstring(&b, s);
   free(s);
   luaL_pushresult(&b);
   return 1;
}

static void rmtree(const char *p) {
   DIR *d = opendir(p);
   if (d) {
      struct dirent *e;
      while ((e = readdir(d)) != NULL) {
	 struct stat st;
	 size_t n;
	 char *sub;
	 if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
	 n = strlen(p) + strlen(e->d_name) + 2;
	 sub = (char *)malloc(n);
	 if (!sub) continue;
	 snprintf(sub, n, "%s/%s", p, e->d_name);
	 if (lstat(sub, &st) == 0 && S_ISDIR(st.st_mode)) rmtree(sub);   /* not a symlink */
	 else unlink(sub);
	 free(sub);
      }
      closedir(d);
   }
   rmdir(p);
}

#endif

static int l_mkdirp(lua_State *L) {
   size_t n;
   const char *p = luaL_checklstring(L, 1, &n);
   char *s = (char *)malloc(n + 1);
   if (!s) return luaL_error(L, "out of memory");
   memcpy(s, p, n + 1);
   mkdirAll(s, mk1);
   free(s);
   lua_pushboolean(L, 1);
   return 1;
}

static int l_rmrun(lua_State *L) {
   const char *p = luaL_checkstring(L, 1);
   if (!isRunFolder(p)) return luaL_error(L, "TestMitter: won't delete %s (not a " RUN_PREFIX " folder)", p);
   rmtree(p);
   lua_pushboolean(L, 1);
   return 1;
}

static const luaL_Reg fsfuncs[] = {
   {"list", l_list}, {"isdir", l_isdir}, {"mkdirp", l_mkdirp},
   {"mkdtemp", l_mkdtemp}, {"rmrun", l_rmrun}, {NULL, NULL}
};

static const luaL_Reg gpsfuncs[] = {
   {"newPoint", l_newPoint}, {"getDistance", l_getDistance},
   {"getBearing", l_getBearing}, {"getDestination", l_getDestination},
   {"getValue", l_getValue}, {"getString", l_getString},
   {"getLcdXY", l_getLcdXY}, {"getLL", l_getLL}, {"offset", l_offset},
   {"m2px", l_m2px}, {"px2m", l_px2m}, {NULL, NULL}
};

TESTMX_EXPORT int luaopen_testmx_c(lua_State *L) {
   clock_start();
   luaL_newmetatable(L, GPS_META);
   lua_pop(L, 1);
   lua_newtable(L);
   luaL_newlib(L, gpsfuncs);
   lua_setfield(L, -2, "gps");
   luaL_newlib(L, fsfuncs);
   lua_setfield(L, -2, "fs");
   lua_pushcfunction(L, l_collate);
   lua_setfield(L, -2, "collate");
   lua_pushcfunction(L, l_ms);
   lua_setfield(L, -2, "ms");
   lua_pushcfunction(L, l_sleep);
   lua_setfield(L, -2, "sleep");
   return 1;
}
