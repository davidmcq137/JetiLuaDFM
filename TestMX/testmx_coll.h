/*
   testmx_coll.h: included first in every file of the testmx program
   (build-testmx.sh, gcc/clang -include). The C library's own strcoll is
   declared first, then string comparisons in Lua (lvm.c's l_strcmp) are
   sent to testmx_strcoll in testmx_c.c, which gives glibc's en_US.UTF-8
   order on macOS and Windows too. Stock Lua's files stay unchanged.

   Coded by Claude Code with guidance from D. McQueeney
   Released under MIT-license, Copyright (c) 2026 David McQueeney
   (full text in testmx_c.c)
*/
#ifndef TESTMX_COLL_H
#define TESTMX_COLL_H
#include <string.h>
int testmx_strcoll(const char *a, const char *b);
#define strcoll testmx_strcoll
#endif
