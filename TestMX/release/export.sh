#!/bin/sh
# Export the test tools from JetiLuaDFM to a clone of JetiLuaTest. Changes
# go one way only: JetiLuaDFM is where the tools are edited, and the
# release repo is rebuilt from it each time.
#
#   Apps/TestMX/release/export.sh <JetiLuaTest clone>     (from anywhere)
#
# What it does:
#   1. Takes the files git tracks in the paths below from this repo's working
#      tree, leaving out the apps and test data that stay here. It refuses
#      to run if any of them has uncommitted changes (-f exports anyway and
#      marks the export "dirty").
#   2. Adds this folder's release files: README.md, LICENSE, .gitignore
#      (from gitignore), .gitattributes (from gitattributes) and
#      .github/workflows/testmx.yml.
#   3. Writes EXPORTED.txt: the source commit and the list of files.
#   4. Copies them into the clone. A file the previous export listed (in
#      its EXPORTED.txt) and this one doesn't is removed there; nothing else
#      is. The clone must be empty (apart from .git) or hold an earlier
#      export.
# Nothing is committed or pushed: review the clone with git status / diff,
# then commit there.
#
# Coded by Claude Code with guidance from D. McQueeney

set -e
force=""
[ "$1" = -f ] && { force=1; shift; }
DEST=$1
[ -n "$DEST" ] && [ -d "$DEST" ] || { echo "usage: $0 [-f] <JetiLuaTest clone>" >&2; exit 2; }
DEST=$(cd "$DEST" && pwd)

SRC=$(cd "$(dirname "$0")/../.." && pwd)        # JetiLuaDFM (the Apps folder)
REL=$SRC/TestMX/release
cd "$SRC"

# what is released: the tools, the four checks of TestMitter against real
# TXs, and DFM-Batt as the example app
PATHS="TestMX UIDriver SensorE SensorL GpsTest EnvDump FontDump JsonProbe DFM-Batt"
# what stays here: this folder, the HUD's fake glasses, other apps' fixtures and test logs
KEEP='^TestMX/release/|^TestMX/devices/|^TestMX/test/maps-|^TestMX/test/swt-|^TestMX/test/crow-amix-|^TestMX/test/2[0-9-]*.*\.log\.gz$|^TestMX/fixtures/(maps|insp|rscu|dial|model)-'

LIST=$(mktemp)
git ls-files -- $PATHS | grep -E -v "$KEEP" > "$LIST"

dirty=$(git status --porcelain -- $PATHS | grep -v '^??' || true)
if [ -n "$dirty" ]; then
   if [ -z "$force" ]; then
      echo "uncommitted changes in exported paths (commit them, or -f):" >&2
      echo "$dirty" >&2
      exit 1
   fi
   state=" (dirty: working tree has uncommitted changes)"
fi

# the clone must be empty or an earlier export
others=$(ls -A "$DEST" | grep -v '^\.git$' || true)
if [ -n "$others" ] && [ ! -f "$DEST/EXPORTED.txt" ]; then
   echo "$DEST holds files but no EXPORTED.txt: not an earlier export, stopping" >&2
   exit 1
fi

# files the previous export put there that this one doesn't have: removed
# one by one (only files that export listed, nothing else)
if [ -f "$DEST/EXPORTED.txt" ]; then
   sed -n '/^Files:$/,$p' "$DEST/EXPORTED.txt" | sed 1d | while read -r f; do
      grep -qxF "$f" "$LIST" || { [ -f "$DEST/$f" ] && rm "$DEST/$f" && echo "removed $f"; } || true
   done
fi

# the tools (tar keeps the folders and modes; works with GNU and BSD tar)
tar -cf - -T "$LIST" | tar -xf - -C "$DEST"
cp "$REL/README.md" "$REL/LICENSE" "$DEST/"
cp "$REL/gitignore" "$DEST/.gitignore"
cp "$REL/gitattributes" "$DEST/.gitattributes"
mkdir -p "$DEST/.github/workflows"
cp "$REL/testmx.yml" "$DEST/.github/workflows/testmx.yml"
{
   echo "Exported from JetiLuaDFM $(git rev-parse --short HEAD) ($(git log -1 --format=%cs))$state"
   echo "by TestMX/release/export.sh. Don't edit these files here: change them in"
   echo "JetiLuaDFM and export again."
   echo
   echo "Files:"
   cat "$LIST"
} > "$DEST/EXPORTED.txt"

n=$(wc -l < "$LIST")
echo "exported $n files from $(git rev-parse --short HEAD)$state to $DEST"
