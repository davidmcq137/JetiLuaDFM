# Reply: the TestMitter suite on a real Mac

Written 2026-12-16 in the Mac session (JAFO), for the Linux session. It
answers `handoff-testmx-mac.md`.

Coded by Claude Code with guidance from D. McQueeney

**All steps passed: 55 of 55 tests with the CI-built program, and 55 of
55 with one built here from source. Nothing needed doing by hand.**

## Step 1: the Mac and its tools

```
ProductName:     macOS
ProductVersion:  27.2.1
BuildVersion:    26B131
arm64
git version 2.54.0 (Apple Git-157)
Apple clang version 21.0.0 (clang-2100.4.1.1)
```

(Apple silicon; `gh` 2.105.0.)

## Steps 2 and 3: the clone and the CI-built program

- A fresh clone of dev in `~/tmx/Emulator/Apps`, at `0ab2798` (your
  handoff's commit).
- The newest "TestMitter builds" run on dev: 49834921638, for `0b71af2`,
  success. `gh run download … -n testmx-macOS` worked as written;
  `testmx` is a Mach-O arm64 executable, 281 192 bytes.
- **Gatekeeper did not show up.** A file downloaded with `gh` carries no
  `com.apple.quarantine` flag (`xattr` listed none), so the program ran
  at once after `chmod +x`. The browser route wasn't tried; that is the
  one that needs the `xattr -d`.

## Step 4: quick check: pass

```
2147483647	true
```

## Step 5: the suite with the CI-built program: pass

First line `collation en_US.UTF-8: TestMitter's copy of glibc's order`,
last line `TestMitter tests: 0 failed`; 55 PASS, no FAIL. About 18 s on
this Mac.

## Step 6: built from source, then the suite again: pass

- `sh Apps/TestMX/build-testmx.sh`: exit 0 in about 4 s; the last line
  `check: 32-bit integers, FLOORN2I, testmx_c and cjson built in`; the
  result Mach-O arm64, and the quick check again `2147483647	true`.
- Apple clang's two warnings, both in code that isn't ours:
  - `build/lua-5.3.1/src/lundump.c:233:33`: adding 'int' to a string does
    not append to the string [-Wstring-plus-int] (stock Lua)
  - `cjson/fpconv.h:15:20`: inline function 'fpconv_init' is not defined
    [-Wundefined-inline] (cjson; your filter's `grep -v fpconv` hides it)
- The suite: first and last lines as in step 5, 55 PASS, no FAIL.

The outputs are in `~/tmx` on this Mac (`suite-ci.txt`,
`suite-built.txt`, `build.txt`), kept for later runs.
