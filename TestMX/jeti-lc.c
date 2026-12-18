/*
** jeti-lc: compile JETI Lua apps to .lc files for DC/DS transmitters.
**
**   jeti-lc DFM-Batt.lua     writes DFM-Batt.lc next to it
**   jeti-lc DFM-Batt/        compiles every .lua in the folder (not below)
**   jeti-lc -g App.lua       keeps debug info (line numbers in errors)
**
** Built from Lua 5.3.1 with JETI model's changes (jeti-lua.patch, published
** with their permission), so the bytecode is the transmitter's: 32-bit
** numbers, 4-byte string sizes, JETI's type numbers. By default debug info
** is stripped (smaller files, less memory on the transmitter), as luac -s.
** Each .lc is loaded back before it is written, and a .lua is never
** overwritten. On Windows you can drop .lua files or folders on jeti-lc.exe.
**
** The name inside the .lc (shown in error messages when -g keeps it) is the
** file's name, or folder/file for files found in a folder, as luac gives
** when run from the Apps folder.
**
** MIT License, Copyright (c) 2026 David McQueeney (see LICENSE)
** Coded by Claude Code with guidance from D. McQueeney
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <dirent.h>

#include "lua.h"
#include "lauxlib.h"

#ifdef _WIN32
#include <windows.h>
#endif

#define JETI_LC_VERSION "1.1.0"   /* the JetiLuaTest release */

static int strip = 1;
static int failed = 0, done = 0;

typedef struct { char *p; size_t n, cap; } Buf;

static int writer (lua_State *L, const void *p, size_t sz, void *ud) {
  Buf *b = (Buf *)ud;
  (void)L;
  if (b->n + sz > b->cap) {
    size_t cap = b->cap ? b->cap : 4096;
    char *np;
    while (cap < b->n + sz) cap *= 2;
    np = (char *)realloc(b->p, cap);
    if (np == NULL) return 1;
    b->p = np; b->cap = cap;
  }
  memcpy(b->p + b->n, p, sz);
  b->n += sz;
  return 0;
}

static int isdir (const char *path) {
  struct stat st;
  return stat(path, &st) == 0 && S_ISDIR(st.st_mode);
}

static int endswith (const char *s, const char *suffix) {
  size_t n = strlen(s), m = strlen(suffix);
  return n >= m && strcmp(s + n - m, suffix) == 0;
}

/* the last part of a path, without trailing slashes */
static void lastpart (const char *path, char *out, size_t outsz) {
  size_t n = strlen(path);
  const char *s;
  while (n > 1 && (path[n - 1] == '/' || path[n - 1] == '\\')) n--;
  s = path + n;
  while (s > path && s[-1] != '/' && s[-1] != '\\') s--;
  n = (size_t)(path + n - s);
  if (n >= outsz) n = outsz - 1;
  memcpy(out, s, n);
  out[n] = '\0';
}

static char *readall (const char *path, size_t *len) {
  FILE *f = fopen(path, "rb");
  char *p = NULL;
  size_t n = 0, cap = 0, r;
  if (f == NULL) return NULL;
  do {
    if (n == cap) {
      char *np;
      cap = cap ? cap * 2 : 65536;
      np = (char *)realloc(p, cap);
      if (np == NULL) { free(p); fclose(f); return NULL; }
      p = np;
    }
    r = fread(p + n, 1, cap - n, f);
    n += r;
  } while (r > 0);
  if (ferror(f)) { free(p); fclose(f); return NULL; }
  fclose(f);
  *len = n;
  return p;
}

/* compile path (a .lua) to the .lc next to it; name goes inside the .lc */
static void compile (lua_State *L, const char *path, const char *name) {
  size_t len, off = 0;
  char *src, *out, *tmp, chunk[1100];
  Buf b = {NULL, 0, 0};
  FILE *f;
  int ok;

  src = readall(path, &len);
  if (src == NULL) {
    fprintf(stderr, "jeti-lc: can't read %s\n", path);
    failed++; return;
  }
  /* as luaL_loadfile: skip a UTF-8 BOM and a first line starting with '#'
     (keeping its newline, so line numbers stay right) */
  if (len >= 3 && memcmp(src, "\xEF\xBB\xBF", 3) == 0) off = 3;
  if (off < len && src[off] == '#') {
    while (off < len && src[off] != '\n') off++;
  }
  if (off < len && src[off] == 27) {
    fprintf(stderr, "jeti-lc: %s is already compiled\n", path);
    free(src); failed++; return;
  }
  snprintf(chunk, sizeof chunk, "@%s", name);
  ok = luaL_loadbufferx(L, src + off, len - off, chunk, "t");
  free(src);
  if (ok != LUA_OK) {
    fprintf(stderr, "jeti-lc: %s\n", lua_tostring(L, -1));
    lua_pop(L, 1); failed++; return;
  }
  if (lua_dump(L, writer, &b, strip) != 0) {
    fprintf(stderr, "jeti-lc: %s: out of memory\n", path);
    lua_pop(L, 1); free(b.p); failed++; return;
  }
  lua_pop(L, 1);
  /* load it back: it must be valid bytecode in this (JETI's) format */
  if (luaL_loadbufferx(L, b.p, b.n, chunk, "b") != LUA_OK) {
    fprintf(stderr, "jeti-lc: %s: the .lc doesn't load back: %s\n",
            path, lua_tostring(L, -1));
    lua_pop(L, 1); free(b.p); failed++; return;
  }
  lua_pop(L, 1);

  out = (char *)malloc(strlen(path) + 8);
  tmp = (char *)malloc(strlen(path) + 8);
  strcpy(out, path);
  strcpy(out + strlen(out) - 4, ".lc");
  sprintf(tmp, "%s.tmp", out);
  f = fopen(tmp, "wb");
  ok = f != NULL && fwrite(b.p, 1, b.n, f) == b.n;
  if (f != NULL && fclose(f) != 0) ok = 0;
  if (ok) {
    remove(out);  /* Windows rename won't replace a file */
    ok = rename(tmp, out) == 0;
  }
  if (!ok) {
    fprintf(stderr, "jeti-lc: can't write %s\n", out);
    remove(tmp); failed++;
  } else {
    printf("%s -> %s (%.1f KB -> %.1f KB%s)\n", path, out,
           len / 1024.0, b.n / 1024.0, strip ? "" : ", debug info kept");
    done++;
  }
  free(out); free(tmp); free(b.p);
}

static int cmpstr (const void *a, const void *b) {
  return strcmp(*(char *const *)a, *(char *const *)b);
}

static void compiledir (lua_State *L, const char *dir) {
  DIR *d = opendir(dir);
  struct dirent *e;
  char **names = NULL, folder[512];
  size_t n = 0, cap = 0, i;
  if (d == NULL) {
    fprintf(stderr, "jeti-lc: can't open folder %s\n", dir);
    failed++; return;
  }
  while ((e = readdir(d)) != NULL) {
    if (!endswith(e->d_name, ".lua")) continue;
    if (n == cap) {
      cap = cap ? cap * 2 : 32;
      names = (char **)realloc(names, cap * sizeof *names);
    }
    names[n++] = strdup(e->d_name);
  }
  closedir(d);
  if (n == 0) printf("jeti-lc: no .lua files in %s\n", dir);
  qsort(names, n, sizeof *names, cmpstr);
  lastpart(dir, folder, sizeof folder);
  for (i = 0; i < n; i++) {
    char *path = (char *)malloc(strlen(dir) + strlen(names[i]) + 2);
    char *name = (char *)malloc(strlen(folder) + strlen(names[i]) + 2);
    size_t dl = strlen(dir);
    int sep = dl > 0 && (dir[dl - 1] == '/' || dir[dl - 1] == '\\');
    /* join with the separator the folder path already uses */
    sprintf(path, "%s%s%s", dir,
            sep ? "" : (strchr(dir, '\\') && !strchr(dir, '/') ? "\\" : "/"),
            names[i]);
    sprintf(name, "%s/%s", folder, names[i]);
    if (!isdir(path)) compile(L, path, name);
    free(path); free(name); free(names[i]);
  }
  free(names);
}

static void usage (void) {
  printf(
    "jeti-lc " JETI_LC_VERSION ": compile Lua apps to .lc files for JETI DC/DS transmitters\n"
    "\n"
    "usage: jeti-lc [-g] file.lua|folder ...\n"
    "  file.lua  writes file.lc next to it\n"
    "  folder    compiles every .lua in the folder (not in folders below it)\n"
    "  -g        keep debug info: error messages show line numbers, but the\n"
    "            .lc is bigger and uses more memory (default: stripped)\n");
}

static void pause_if_dropped (void) {
#ifdef _WIN32
  /* started from Explorer (files dropped on jeti-lc.exe, or a
     double-click): the console window is ours alone and closes when we
     exit, so wait. Not when input isn't that console (Git Bash's mintty,
     a script, a pipe): there nobody would press Enter */
  DWORD ids[2];
  if (GetConsoleProcessList(ids, 2) == 1 &&
      GetFileType(GetStdHandle(STD_INPUT_HANDLE)) == FILE_TYPE_CHAR) {
    printf("\nPress Enter to close.");
    getchar();
  }
#endif
}

int main (int argc, char **argv) {
  lua_State *L;
  int i, files = 0;
  for (i = 1; i < argc; i++) {
    if (strcmp(argv[i], "-g") == 0) strip = 0;
    else if (strcmp(argv[i], "-h") == 0 || strcmp(argv[i], "--help") == 0) {
      usage(); return 0;
    }
    else if (strcmp(argv[i], "-v") == 0 || strcmp(argv[i], "--version") == 0) {
      printf("jeti-lc " JETI_LC_VERSION " (" LUA_RELEASE ", JETI bytecode)\n");
      return 0;
    }
    else if (argv[i][0] == '-' && argv[i][1] != '\0') {
      fprintf(stderr, "jeti-lc: unknown option %s\n", argv[i]);
      usage(); return 1;
    }
    else files++;
  }
  if (files == 0) { usage(); pause_if_dropped(); return 1; }
  L = luaL_newstate();
  if (L == NULL) { fprintf(stderr, "jeti-lc: out of memory\n"); return 1; }
  for (i = 1; i < argc; i++) {
    const char *a = argv[i];
    char name[512];
#ifdef _WIN32
    /* cmd.exe and tab completion give "C:\some folder\" for a folder with a
       space: Windows reads the \" as a quote, so the argument ends in " */
    size_t al = strlen(a);
    if (al > 1 && a[al - 1] == '"') argv[i][al - 1] = '\0';
#endif
    if (a[0] == '-' && a[1] != '\0') continue;
    if (isdir(a)) compiledir(L, a);
    else if (!endswith(a, ".lua")) {
      fprintf(stderr, "jeti-lc: %s is not a .lua file or a folder\n", a);
      failed++;
    }
    else {
      lastpart(a, name, sizeof name);
      compile(L, a, name);
    }
  }
  lua_close(L);
  if (failed) fprintf(stderr, "jeti-lc: %d compiled, %d failed\n", done, failed);
  pause_if_dropped();
  return failed ? 1 : 0;
}
