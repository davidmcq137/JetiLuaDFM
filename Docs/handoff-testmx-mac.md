# Handoff: run the TestMitter suite on this Mac

Written 2026-12-16 in the Linux session, for the Mac session (JAFO). Branch
`dev`, commit 0b71af2 or later.

**Nothing to change in JAFO, and nothing here touches the JAFO work.** This is
a one-off test: everything goes in a new folder, `~/tmx`, which can be deleted
afterwards.

## Why

TestMitter (TestMX) is the fake JETI firmware that runs our Lua apps and their
UIDriver scripts off the TX. It now builds as one program, `testmx`: stock Lua
5.3.1 from lua.org with the TX's number settings (32-bit integers,
`0.5 == 0`), with our C helpers and Lua CJSON built in. No shell commands,
no shared library.

CI (`.github/workflows/testmx.yml`) builds it and passes all 55 tests on
Linux, macOS and Windows, and the user has run it by hand on Windows 10 (55/55).
macOS has only been tested on GitHub's build machine so far. This is the first
run on a real Mac.

## Steps (Terminal)

1. **The Mac and its tools** (for the reply):
   ```
   sw_vers; uname -m; git --version; cc --version | head -1
   ```

2. **A fresh clone of dev**, in the layout the tests expect (a folder named
   `Apps` inside one named `Emulator`):
   ```
   mkdir -p ~/tmx/Emulator && cd ~/tmx/Emulator
   git clone -b dev https://github.com/davidmcq137/JetiLuaDFM.git Apps
   ```

3. **The CI-built program** (the `testmx-macOS` artifact of the newest
   "TestMitter builds" run on dev). With `gh`:
   ```
   id=$(gh run list -R davidmcq137/JetiLuaDFM --branch dev --workflow testmx.yml --limit 1 --json databaseId -q '.[0].databaseId')
   gh run download $id -R davidmcq137/JetiLuaDFM -n testmx-macOS -D Apps/TestMX
   chmod +x Apps/TestMX/testmx
   ```
   Without `gh`: the repo's Actions tab, then TestMitter builds, the top run,
   then Artifacts, then testmx-macOS. Unzip it into `Apps/TestMX`, then
   `chmod +x Apps/TestMX/testmx` and
   `xattr -d com.apple.quarantine Apps/TestMX/testmx`. The program is
   unsigned, so Gatekeeper blocks a browser download until that flag is
   removed. Please note in the reply whether Gatekeeper showed up and what it
   said.

4. **Quick check:**
   ```
   Apps/TestMX/testmx -e "print(math.maxinteger, 0.5 == 0)"
   ```
   Expected: `2147483647	true`.

5. **The suite with the CI-built program** (about a minute):
   ```
   Apps/TestMX/test/run-tests.sh Apps/TestMX/testmx 2>&1 | tee ~/tmx/suite-ci.txt | tail -3
   ```
   Expected: the first line is
   `collation en_US.UTF-8: TestMitter's copy of glibc's order`, and the last
   line is `TestMitter tests: 0 failed`.

6. **Build it from source on this Mac, and run the suite again.** This
   checks the build script with Apple's clang. It downloads lua-5.3.1 from
   lua.org (sha256 checked) into `Apps/TestMX/build/`, and builds over the
   downloaded program:
   ```
   sh Apps/TestMX/build-testmx.sh 2>&1 | grep -v "fpconv" | tail -5
   Apps/TestMX/test/run-tests.sh Apps/TestMX/testmx 2>&1 | tee ~/tmx/suite-built.txt | tail -3
   ```
   The last line printed by the build is
   `check: 32-bit integers, FLOORN2I, testmx_c and cjson built in`. The
   compiler warnings come from stock Lua and cjson, and are expected.

## Reply

Please write `Docs/handoff-testmx-mac-reply.md` in your usual JetiLuaDFM
clone, not in `~/tmx`. Commit it on dev and push. Include:
- the output of step 1
- for steps 4, 5 and 6: pass or fail. For any `FAIL:`, the line and the
  lines under it (`grep -A12 '^FAIL' ~/tmx/suite-*.txt`).
- whether Gatekeeper showed up, and anything else that needed doing by hand

`~/tmx` can then be deleted (`rm -r ~/tmx`), or kept for later runs.
