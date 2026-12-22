#!/bin/sh
# TestMitter acceptance tests. Run from the parent of Apps (the Emulator folder):
#   Apps/TestMX/test/run-tests.sh [path-to-lua]
# (default Apps/TestMX/testmx, the testmx program: TestMX/build-testmx.sh).
# Another Lua 5.3.1 built with LUA_32BITS and LUA_FLOORN2I works too, with
# TestMX/testmx_c.so built for it (TestMX/build.sh).
# Tests: GpsTest on the emulator and DS-24 5.08 profiles, EnvDump and FontDump
# on those and the DS-16 5.06 profile, JsonProbe against the emulator's json,
# against the measured outputs, the DFM-TimG UIDriver scripts with DFM-HUD (SensorL replays
# Log/20190926/16-56-45.log, unpacked from 16-56-45.log.gz if missing), and
# DFM-Maps' scripts on the maps-bds458 (emulator) and maps-bds320 (ds24-508)
# fixtures (TestMX/testmx-uid.lua), DFM-HUD with fake Engo glasses, and
# DFM-SWT's press counting with a real model file, DFM-Crow/DFM-Amix curve
# learning on stubs, DFM-InsP's sequencer, and DFM-Rscu/DFM-Path
# rescue and path steering on their own SensorE configs.
# Exit code: the number of failed tests.
#
# Coded by Claude Code with guidance from D. McQueeney
LUA=${1:-$PWD/Apps/TestMX/testmx}
[ -z "$1" ] && [ -f "$LUA.exe" ] && LUA=$LUA.exe
T=Apps/TestMX/test
fails=0
# (not TMP: on Windows MSYS2 takes /tmp from TMP, so changing it moves /tmp)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
ok() { echo "PASS: $1"; }
# an app's tests run only if its folder is here (JetiLuaTest, the released
# test tools, has only some of the apps)
has() { [ -f Apps/$1/$1.lua ]; }
skip() { echo "SKIP: $1 (not in this copy)"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }

# the emulator profile sorts strings with en_US.UTF-8 collation, as the
# emulator does; say whether this machine has it (a warning, not a failure)
# (the testmx program off glibc has its own copy of that order)
"$LUA" -e 'local own = package.preload.testmx_c and require("testmx_c").collate("en_US.UTF-8")
   print("collation en_US.UTF-8: " .. (own and "TestMitter'"'"'s copy of glibc'"'"'s order" or
      os.setlocale("en_US.UTF-8", "collate") and "available" or "MISSING, string order may differ from the emulator"))'

# the top-level app files are gitignored symlinks to the app folders. Links
# made here are removed at the end, so the emulator's list (appset) stays
# as it was
made=""
for a in GpsTest UIDriver SensorL SensorE DFM-TimG DFM-HUD DFM-Maps DFM-SWT DFM-Rscu DFM-Path DFM-InsP DFM-Dial DFM-Batt; do
   has $a || continue
   if [ ! -e Apps/$a.lua ]; then ln -s $a/$a.lua Apps/$a.lua && made="$made Apps/$a.lua"; fi
done
# (one trap for both: a second "trap ... EXIT" would replace the first)
trap 'for l in $made; do [ -L "$l" ] && rm "$l"; done; rm -rf "$WORK"' EXIT
if [ ! -f Log/20190926/16-56-45.log ] && [ -f $T/16-56-45.log.gz ]; then
   mkdir -p Log/20190926
   gunzip -c $T/16-56-45.log.gz > Log/20190926/16-56-45.log
fi

# every released app (a folder with App.json) loads the way the release
# build loads it: plain Lua, no TX API, returning its version
apps=""
for j in Apps/*/App.json; do
   [ -f "$j" ] || continue
   a=${j#Apps/}; a=${a%/App.json}
   apps="$apps $a"
done
if [ -n "$apps" ]; then
   if "$LUA" $T/app-load.lua $apps > $WORK/app-load 2>&1; then
      ok "Apps load as in the release build: $(tail -1 $WORK/app-load)"
   else
      bad "Apps load as in the release build"; grep -v '^ok:' $WORK/app-load
   fi
fi

# GpsTest writes Apps/GpsTest/gpstest.out; keep any existing one
OUT=Apps/GpsTest/gpstest.out
[ -f $OUT ] && cp $OUT $OUT.keep
if "$LUA" Apps/TestMX/testmx.lua GpsTest > /dev/null && cmp -s $OUT $T/gpstest-emu606.txt; then
   ok "GpsTest emu-ds24ii-606 = emulator 6.06"
else
   bad "GpsTest emu-ds24ii-606"; diff $OUT $T/gpstest-emu606.txt | head -20
fi
# the 5.08 file was written by an older GpsTest with a shorter header
if "$LUA" Apps/TestMX/testmx.lua -p ds24-508 GpsTest > /dev/null; then
   tail -n +2 $OUT > $WORK/got; tail -n +2 $T/gpstest-ds24-508.txt > $WORK/want
fi
if cmp -s $WORK/got $WORK/want; then
   ok "GpsTest ds24-508 = DS-24 fw 5.08 (apart from the header)"
else
   bad "GpsTest ds24-508"; diff $WORK/got $WORK/want | head -20
fi
if [ -f $OUT.keep ]; then mv $OUT.keep $OUT; else rm -f $OUT; fi

# EnvDump: what an app sees (globals, libraries, constants) against the
# real dumps; the clock lines differ, EnvDump 1.5+ adds check and probe
# lines, and the emulator's internal
# globals/globalVarList tables aren't modelled
[ -e Apps/EnvDump.lua ] || ln -s EnvDump/EnvDump.lua Apps/EnvDump.lua
EOUT=Apps/EnvDump/envdump.out
[ -f $EOUT ] && cp $EOUT $EOUT.keep
SKIP='^check \|^probe \|^getTime\|^getDateTime\|^os.time\|^globals \|globals\.\|^G globals \|globalVarList'
for pr in "emu-ds24ii-606 envdump-emu606" "ds24ii-606 envdump-ds24ii-606" "ds24-508 envdump-ds24-508" "ds16-506 envdump-ds16-506"; do
   set -- $pr
   rm -f $EOUT
   "$LUA" Apps/TestMX/testmx.lua -p $1 -t 2 EnvDump > /dev/null
   grep -v "$SKIP" $EOUT > $WORK/got 2>/dev/null; grep -v "$SKIP" $T/$2.txt > $WORK/want
   if cmp -s $WORK/got $WORK/want; then
      ok "EnvDump $1 = $2.txt"
   else
      bad "EnvDump $1"; diff $WORK/got $WORK/want | head -20
   fi
done
if [ -f $EOUT.keep ]; then mv $EOUT.keep $EOUT; else rm -f $EOUT; fi

# FontDump: text metrics against the real dumps, every line (FontDump 1.2
# measures Latin-1 too)
[ -e Apps/FontDump.lua ] || ln -s FontDump/FontDump.lua Apps/FontDump.lua
FOUT=Apps/FontDump/fontdump.out
[ -f $FOUT ] && cp $FOUT $FOUT.keep
for pr in "emu-ds24ii-606 fontdump-emu606" "ds24ii-606 fontdump-ds24ii-606" "ds24-508 fontdump-ds24-508" "ds16-506 fontdump-ds16-506"; do
   set -- $pr
   rm -f $FOUT
   "$LUA" Apps/TestMX/testmx.lua -p $1 -t 1 FontDump > /dev/null
   # the header line carries FontDump's version
   tail -n +2 $FOUT > $WORK/got 2>/dev/null; tail -n +2 $T/$2.txt > $WORK/want
   if cmp -s $WORK/got $WORK/want; then
      ok "FontDump $1 = $2.txt"
   else
      bad "FontDump $1"; LC_ALL=C diff -a $WORK/got $WORK/want | head -20
   fi
done
if [ -f $FOUT.keep ]; then mv $FOUT.keep $FOUT; else rm -f $FOUT; fi

# JsonProbe: TestMitter's json (the real Lua CJSON, TestMX/cjson) against
# the emulator's, every case after the header line
if [ ! -e Apps/JsonProbe.lua ]; then
   ln -s JsonProbe/JsonProbe.lua Apps/JsonProbe.lua && made="$made Apps/JsonProbe.lua"
fi
JOUT=Apps/JsonProbe/jsonprobe.out
[ -f $JOUT ] && cp $JOUT $JOUT.keep
rm -f $JOUT
"$LUA" Apps/TestMX/testmx.lua -t 1 JsonProbe > /dev/null
sed 1d $JOUT > $WORK/got 2>/dev/null; sed 1d Apps/JsonProbe/jsonprobe-emu606.txt > $WORK/want
if cmp -s $WORK/got $WORK/want; then
   ok "JsonProbe emu-ds24ii-606 = jsonprobe-emu606.txt"
else
   bad "JsonProbe emu-ds24ii-606"; diff $WORK/got $WORK/want | head -20
fi
if [ -f $JOUT.keep ]; then mv $JOUT.keep $JOUT; else rm -f $JOUT; fi

# the beginner examples (SensorE/examples, SensorL/examples): each loads,
# gives the values the README promises, and they move as described.
# ExProbe (test/exprobe.lua) prints them
if [ ! -e Apps/ExProbe.lua ]; then
   ln -s TestMX/test/exprobe.lua Apps/ExProbe.lua && made="$made Apps/ExProbe.lua"
fi
if "$LUA" $T/examples.lua > $WORK/examples 2>&1; then
   ok "SensorE and SensorL examples: $(tail -1 $WORK/examples)"
else
   bad "SensorE and SensorL examples"; grep -E '^(PASS|FAIL)' $WORK/examples
fi

# DFM-TimG's scripts: SensorL replays the Georgia Jets log, the sliders
# sit where the TimG test model has them, and TimG starts first (the init
# order that once broke SensorL). hud-test runs the real DFM-HUD, which
# reads TimG's DFM_TimG global; its serial port is TestMitter's null device
if ! has DFM-TimG || ! has DFM-HUD; then skip "DFM-TimG"; else
for t in "timg-test -" "hud-test DFM-HUD"; do
   set -- $t
   s=$1; also=""; [ "$2" = - ] || also="--also $2"
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-TimG --script $1.jsn --sensor SensorL \
	$also --controls P5=-0.5,P6=0.1,SA=-1 --target-first --form Geriatric > $WORK/$s 2>&1; then
      ok "DFM-TimG $s: $(grep '^==== DONE' $WORK/$s)"
   else
      bad "DFM-TimG $s"; grep -v '^\[UID\]' $WORK/$s | tail -30
   fi
done
# SensorE variant DFM-TimG/fuel (fixture timg-fuel): the fuel follows P5.
# Two flights without a restart, no fuel sensor, gear switch up at start.
# (timg-fuel-knob tests TimG's fuel test control, which is commented out
# in the shipped app: add "timg-fuel-knob -" here when it's turned on)
for t in "timg-two-flights -" "timg-no-fuel -" "timg-gear-up-at-start SA=1,SB=-1"; do
   set -- $t
   s=$1; c=""; [ "$2" = - ] || c="--controls $2"
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-TimG --script $1.jsn --sensor SensorE \
	--fixture timg-fuel --model TestMX --form Geriatric $c > $WORK/$s 2>&1; then
      ok "DFM-TimG $s: $(grep '^==== DONE' $WORK/$s)"
   else
      bad "DFM-TimG $s"; grep -v '^\[UID\]' $WORK/$s | tail -30
   fi
done
fi

if ! has DFM-Maps; then skip "DFM-Maps"; else
# DFM-Maps' UIDriver scripts through the file layers (nothing is read from
# or written to the working data): the field data in maps-bds458 (DS-24 II)
# or maps-bds320 (DS-24, older TXs), settings from a preset listed before it
# (none = Maps' init defaults, as on a first start); confirm steps are
# skipped, as nobody is there to answer them. ds24ii-606 is the real
# DS-24 II (no debug library, so UIDriver counts telemetry button calls as
# the target's). On ds24-508 the telemetry button steps are skipped too
# (fw 5.08 has no setTelemetryButton)
for t in "nofly-test maps-bds458 emu-ds24ii-606" "maps-smoke maps-tri,maps-bds458 emu-ds24ii-606" \
	 "nofly-test maps-bds458 ds24ii-606" \
	 "nofly-test maps-bds320 ds24-508" "maps-smoke maps-tri,maps-bds320 ds24-508" \
	 "maps-incompat maps-tri,maps-bds458 ds24-508"; do
   set -- $t
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-Maps --script $1.jsn \
	--fixture $2 --model TestMX -p $3 > $WORK/$1-$3 2>&1; then
      ok "DFM-Maps $1 ($2, $3): $(grep '^==== DONE' $WORK/$1-$3)"
   else
      bad "DFM-Maps $1 ($2, $3)"; grep -v '^\[UID\]' $WORK/$1-$3 | tail -30
   fi
done

# DFM-Maps' auto-zoom (bottom edge rule, 17 and half levels skipped on 458 px maps)
if "$LUA" $T/maps-zoom.lua > $WORK/maps-zoom 2>&1; then
   ok "DFM-Maps auto-zoom: $(tail -1 $WORK/maps-zoom)"
else
   bad "DFM-Maps auto-zoom"; grep '^FAIL\|^maps-zoom\|error' $WORK/maps-zoom
fi

# DFM-Maps' off-screen contexts: only with the ribbon on, and not for the field left
if "$LUA" $T/maps-contexts.lua > $WORK/maps-contexts 2>&1; then
   ok "DFM-Maps contexts: $(tail -1 $WORK/maps-contexts)"
else
   bad "DFM-Maps contexts"; grep '^FAIL\|^maps-contexts\|error' $WORK/maps-contexts
fi

# DFM-Maps' TX clock check (GPS time + the field's UTC offset)
if "$LUA" $T/maps-clock.lua > $WORK/maps-clock 2>&1; then
   ok "DFM-Maps clock check: $(tail -1 $WORK/maps-clock)"
else
   bad "DFM-Maps clock check"; grep '^FAIL\|^maps-clock\|error' $WORK/maps-clock
fi

# DFM-Maps' red/blue swap: real DS-24 II up to firmware 6.06 only
if "$LUA" $T/maps-swap.lua > $WORK/maps-swap 2>&1; then
   ok "DFM-Maps red/blue swap: $(tail -1 $WORK/maps-swap)"
else
   bad "DFM-Maps red/blue swap"; grep '^FAIL\|^maps-swap\|error' $WORK/maps-swap
fi
fi

# DFM-HUD against TestMitter's fake Engo glasses (TestMX/devices/engo.lua):
# config upload, select, battery polls and gauge frames. HUD opens ttyUSB0
# in the emulator and COM1 on a TX; its form stays closed (no gauges are
# sent while a form is open); model Abc has the gauges (Json/GG_Abc.jsn)
if ! has DFM-HUD; then skip "DFM-HUD"; else
for t in "emu-ds24ii-606 ttyUSB0" "ds24ii-606 COM1"; do
   set -- $t
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-HUD --script engo-test.jsn --model Abc \
	--no-form --serial $2=engo -p $1 > $WORK/engo-$1 2>&1; then
      ok "DFM-HUD engo-test ($1): $(grep '^==== DONE' $WORK/engo-$1)"
   else
      bad "DFM-HUD engo-test ($1)"; grep -v '^\[UID\]' $WORK/engo-$1 | tail -30
   fi
done
fi

# DFM-SWT's press counting (1 press, 2 presses, a long press) on switch SA.
# SWT reads the model file at init: a real one (0004Ultr.jsn, 57 KB) from
# the model-ultr fixture. Emulator profile only: the clock starts negative
# there (SWT 0.6 counted the long press as a short one), and on a TX
# profile UIDriver can't tell SWT's form ("Short/Long Switch") is SWT's
if ! has DFM-SWT; then skip "DFM-SWT"
elif "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-SWT --script swt-presses.jsn --sensor none \
     --fixture model-ultr --model-file 0004Ultr.jsn > $WORK/swt 2>&1; then
   ok "DFM-SWT swt-presses: $(grep '^==== DONE' $WORK/swt)"
else
   bad "DFM-SWT swt-presses"; grep -v '^\[UID\]' $WORK/swt | tail -30
fi

# DFM-SWT's logic on stubs (swt-checks.lua): choices that survive a
# sensor added between runs, RSSI by name, units by the sensor's live
# unit, the model file scan, controls that keep their numbers, the
# German voice fallback. Stubs, because TestMitter can't yet change a
# model's sensors between two runs (README to-do)
if ! has DFM-SWT; then skip "DFM-SWT swt-checks"
elif "$LUA" $T/swt-checks.lua > $WORK/swtc 2>&1; then
   ok "DFM-SWT swt-checks: $(tail -1 $WORK/swtc)"
else
   bad "DFM-SWT swt-checks"; grep -v '^PASS' $WORK/swtc | tail -30
fi

# DFM-Crow and DFM-Amix on stubs (crow-amix-checks.lua): controls in "C"
# (0..100%) mode, points set only by a real correction, Lua control
# numbers kept, damaged curve files, voice fallback, controls cleared in
# the menu
if ! has DFM-Crow || ! has DFM-Amix; then skip "DFM-Crow/DFM-Amix crow-amix-checks"
elif "$LUA" $T/crow-amix-checks.lua > $WORK/crow 2>&1; then
   ok "DFM-Crow/DFM-Amix crow-amix-checks: $(tail -1 $WORK/crow)"
else
   bad "DFM-Crow/DFM-Amix crow-amix-checks"; grep -v '^PASS' $WORK/crow | tail -30
fi

# DFM-SpdA on stubs (spda-checks.lua): a damaged or partial model file,
# speed converted by the sensor's own unit, the telemetry window, warning
# hysteresis, proportional switches, the sensor menu entry found by ID,
# label widths on the DS-24
if ! has DFM-SpdA; then skip "DFM-SpdA spda-checks"
elif "$LUA" $T/spda-checks.lua > $WORK/spda 2>&1; then
   ok "DFM-SpdA spda-checks: $(tail -1 $WORK/spda)"
else
   bad "DFM-SpdA spda-checks"; grep -v '^PASS' $WORK/spda | tail -30
fi

# DFM-Rscu and DFM-Path on their own SensorE configs (Apps/<App>/SensorE).
# Emulator profile only: in the emulator Rscu picks its GPS sensors by label
# (Latitude, Longitude ...), so the scripts need no saved settings
rp() {
   has $1 || { [ "$2" = rscu-test ] || [ "$2" = path-controls-test ] && skip $1; return; }
   if "$LUA" Apps/TestMX/testmx-uid.lua --app $1 --script $2.jsn ${3:+--fixture $3} > $WORK/$2 2>&1; then
      ok "$1 $2: $(grep '^==== DONE' $WORK/$2)"
   else
      bad "$1 $2"; grep -v '^\[UID\]' $WORK/$2 | tail -30
   fi
}
rp DFM-Rscu rscu-test
rp DFM-Rscu rscu-controls-test
# heading from a GPS course sensor: SensorE variant DFM-Rscu/hdg, chosen by
# the rscu-hdg fixture's Apps/DFM-Rscu/UIDriver/config.jsn
rp DFM-Rscu rscu-hdg-sensor rscu-hdg
# steering home at 2.7 m/s on the EX GPS grid: computed heading vs sensor
rp DFM-Rscu rscu-slow-leg rscu-slow
# into a strong wind (Harry 2026-11-25): Fit 6 m + cruise speed (Curves), smoke test
rp DFM-Rscu rscu-wind-leg rscu-wind
# into the wind with a modelled JETI Assist (Harry 2026-11-26): the bank-angle
# steering law must hold course; Harry's old setup is logged (it weaves)
rp DFM-Rscu rscu-assist-leg rscu-assist
# into a light wind with the 2 s turn lag of Harry's 2026-12-05 logs: without
# yaw damping it weaves (logged), with 0.5 (0.6.1213a default) it holds course
rp DFM-Rscu rscu-yaw-leg rscu-yaw
# slow flight (Harry 2026-12-13): damping 1.0 rocks the model, held within the
# 10 deg damping limit; 0.5 must keep the bank steady
rp DFM-Rscu rscu-yaw-slow rscu-yaw-slow
rp DFM-Path path-controls-test

# DFM-Dial: min/max warnings across restarts ("restartApp"). Since 1.14 "no
# warning" is false, so a warning on one dial only saves as [false,5], not
# [null,5] (Lua CJSON); upgrade-113 starts from a 1.13 file holding [null,5]
# (fixture dial-113). The model name picks the file, DD_TestMX.jsn
rd() {
   has DFM-Dial || { [ "$1" = warn-roundtrip ] && skip DFM-Dial; return; }
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-Dial --script $1.jsn --model TestMX $2 > $WORK/$1 2>&1; then
      ok "DFM-Dial $1: $(grep '^==== DONE' $WORK/$1)"
   else
      bad "DFM-Dial $1"; grep -v '^\[UID\]' $WORK/$1 | tail -30
   fi
}
rd warn-roundtrip
rd upgrade-113 "--fixture dial-113"

# DFM-Batt (2.6): a whole flight (setup, the battery choice opening when the
# RX appears, SensorE's IBP draining the pack, both warnings, the cycle count
# kept over a restart), one test per bug fixed in 2.6, and upgrades from 2.5
# files (fixtures batt-25: cycle histories and a group wiped to 0; batt-moved:
# a group moved up by a deletion, found by name)
# (with --lc in the options the app runs as bytecode: "as .lc" in the name)
asLc() { case "$1" in *--lc-g*) echo " (as .lc, -g)" ;; *--lc*) echo " (as .lc)" ;; esac; }
rb() {
   has DFM-Batt || { [ "$1" = flight ] && skip DFM-Batt; return; }
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-Batt --script $1.jsn --model TestMX $2 > $WORK/$1 2>&1; then
      ok "DFM-Batt $1$(asLc "$2"): $(grep '^==== DONE' $WORK/$1)"
   else
      bad "DFM-Batt $1$(asLc "$2")"; grep -v '^\[UID\]' $WORK/$1 | tail -30
   fi
}
for t in flight f1-model-group hidden-pack clr-pack double-select delete-group; do rb $t; done
rb upgrade-25 "--fixture batt-25"
rb group-moved "--fixture batt-moved"
# a pilot's day on batt-26 (two groups with cycle histories, two models):
# flights with the TX off and on between, two models sharing the table,
# and the Settings links (re-select, clear the model, clear the groups)
for t in many-flights two-models reselect clear-all clear-groups; do rb $t "--fixture batt-26"; done
# a real flight: SensorL replays Harry Curzon's Jungmeister (MUI-75, 3792 mAh
# in 10 minutes) from fixture batt-jungmeister; both warnings at the log
# times the pack crosses them, neither early or twice, and one cycle counted
rb jungmeister "--sensor SensorL --fixture batt-jungmeister"
# the same flight with DFM-Batt as stripped bytecode, as jeti-lc makes it
# for the transmitter (testmx is built on JETI's Lua, so it's the TX format)
rb jungmeister "--sensor SensorL --fixture batt-jungmeister --lc"

# DFM-InsP's sequencer after panel edits, on the insp-aaa fixture (settings
# with 2 panels and 2 old sequencer entries naming panels that are gone)
ip() {
   has DFM-InsP || { [ "$1" = seq-stale-target ] && skip DFM-InsP; return; }
   if "$LUA" Apps/TestMX/testmx-uid.lua --app DFM-InsP --script $1.jsn \
	--fixture ${2:-insp-aaa} --model TestMX $3 > $WORK/$1 2>&1; then
      ok "DFM-InsP $1$(asLc "$3"): $(grep '^==== DONE' $WORK/$1)"
   else
      bad "DFM-InsP $1$(asLc "$3")"; grep -v '^\[UID\]' $WORK/$1 | tail -30
   fi
}
ip seq-stale-target
ip seq-new-entry
ip seq-image-change
ip panel-list
# InsP ships as a .lc with debug info kept (the CI's no_strip)
ip panel-list insp-aaa --lc-g
ip bad-settings insp-bad,insp-aaa
# Lua variables from sensors in the default units (km/h airspeed, m/s vario)
ip var-units insp-units,insp-aaa
# virtualGauges without a gaugeRadius, and the gauges after them
ip virtual-gauge insp-vgauge,insp-aaa --no-form
# pilot variables used by others: rename carried into them, delete refused
ip var-refs insp-vars,insp-units,insp-aaa

# jeti-lc (built with testmx by build-testmx.sh): its .lc files must be
# byte for byte what JETI's luac makes (lc-sample.lc: luac -s, the default;
# lc-sample-g.lc: luac, as jeti-lc -g), and DFM-Batt's folder must compile
# to JETI bytecode (4-byte string sizes) that loads back in testmx
JLC=Apps/TestMX/jeti-lc; [ -f $JLC.exe ] && JLC=$JLC.exe
if [ -f "$JLC" ]; then
   mkdir $WORK/lcs && cp $T/lc-sample.lua $WORK/lcs/
   if "$JLC" $WORK/lcs/lc-sample.lua > $WORK/jlcs 2>&1 && cmp $WORK/lcs/lc-sample.lc $T/lc-sample.lc >> $WORK/jlcs 2>&1 &&
      "$JLC" -g $WORK/lcs/lc-sample.lua >> $WORK/jlcs 2>&1 && cmp $WORK/lcs/lc-sample.lc $T/lc-sample-g.lc >> $WORK/jlcs 2>&1; then
      ok "jeti-lc: lc-sample.lua stripped and -g, the same bytes as JETI's luac"
   else
      bad "jeti-lc: lc-sample.lua"; cat $WORK/jlcs
   fi
   if has DFM-Batt; then
      mkdir $WORK/lc && cp Apps/DFM-Batt/*.lua $WORK/lc/
      if "$JLC" $WORK/lc/ > $WORK/jlc 2>&1 && cp $WORK/lc/DFM-Batt.lc $WORK/s.lc &&
         "$JLC" -g $WORK/lc/DFM-Batt.lua >> $WORK/jlc 2>&1 &&
         cat > $WORK/chk.lua <<'EOF' && "$LUA" $WORK/chk.lua $WORK/s.lc $WORK/lc/DFM-Batt.lc >> $WORK/jlc 2>&1; then
local function chk(p)
   local f = assert(io.open(p, "rb")); local b = f:read("a"); f:close()
   assert(b:byte(14) == 4, p .. ": not JETI bytecode")
   assert(load(b, p, "b"), p .. ": does not load"); return #b
end
local s, g = chk(arg[1]), chk(arg[2])
assert(g > s, "-g not bigger than stripped")
EOF
         ok "jeti-lc: DFM-Batt's folder, stripped and -g, JETI bytecode that loads"
      else
         bad "jeti-lc: DFM-Batt"; cat $WORK/jlc
      fi
   fi
   # Windows: a folder given as "C:\some folder\" reaches jeti-lc with a
   # " at the end, and with no files and input not a console (a script,
   # Git Bash) it must exit, not wait for Enter
   case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*)
      mkdir $WORK/lcq && cp $T/lc-sample.lua $WORK/lcq/
      if "$JLC" "$WORK/lcq\"" > $WORK/jlcq 2>&1 && [ -f $WORK/lcq/lc-sample.lc ] &&
         { timeout 20 "$JLC" < /dev/null > /dev/null 2>&1; [ $? -eq 1 ]; }; then
         ok "jeti-lc on Windows: folder ending in \", no files without a console"
      else
         bad "jeti-lc on Windows"; cat $WORK/jlcq
      fi ;;
   esac
else
   echo "SKIP: jeti-lc (not built here)"
fi

# warnings that don't fail a test: message boxes too long for a DS-24
grep -h '^\[FW\] warning:' $WORK/* 2>/dev/null | sort -u | sed 's/^\[FW\] warning: /WARN: /'

echo "TestMitter tests: $fails failed"
exit $fails
