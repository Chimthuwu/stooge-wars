#!/usr/bin/env bash
# Publish a release: the Windows build (which updates itself from here on) and the GitHub release.
#   bash tools/release.sh "what changed"
# Run it from a committed and pushed main. It builds from a clean copy of HEAD, so uncommitted work
# stays out. Friends' games pick the release up by its build-<number>-<sha> tag.
# The browser build is retired: both download pages serve the Windows release, so nothing is
# exported for the web and no Pages deploy happens.
set -e
notes="${1:?say what changed: bash tools/release.sh \"notes\"}"
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(cd "$repo/../Arena PewPew builds" && pwd)"
tmp="/z/Temp/sw-release-tmp" # never beside the project: the top of Z:\GITHUB stays clean
cd "$repo"
git fetch -q origin
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "push or pull first: HEAD is not origin/main"; exit 1; }
number="$(git rev-list --count HEAD)"
tag="build-$number-$(git rev-parse --short HEAD)"
echo "releasing $tag"

rm -rf "$tmp"; mkdir -p "$tmp/src" "$tmp/zip/StoogeWars"
git archive HEAD | tar -x -C "$tmp/src"
cp -r .godot "$tmp/src/"
[ -d ut99_imported ] && cp -r ut99_imported "$tmp/src/"
# The baked big city is not in git either, and the game is broken without it.
[ -d metro/tiles/blocks ] || { echo "not publishing: metro/tiles is missing, run tools/metro_bake.gd and tools/metro_far.gd"; exit 1; }
cp -r metro/tiles "$tmp/src/metro/"
mkdir -p "$tmp/src/music"; cp -rn music/. "$tmp/src/music/" 2>/dev/null || true
echo "$number" > "$tmp/src/version.txt"

cd "$tmp/src"
godot --headless --path . --import >/dev/null 2>&1 || true
timeout 300 godot --headless --path . --script res://tools/load_check.gd 2>&1 | grep -E "CHECK FAIL|RESULT load_check" | tee ../load.txt
grep -q "failed=0" ../load.txt || { echo "not publishing: a script does not load"; exit 1; }
rm -f "$out/IonCircuit-candidate.exe"
godot --headless --path . --export-release "Windows Desktop" "$out/IonCircuit-candidate.exe" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" && exit 1
[ -s "$out/IonCircuit-candidate.exe" ] || { echo "Windows export failed"; exit 1; }
cd "$repo"

# A running copy can be renamed but not overwritten.
rm -f "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit.exe" "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit-candidate.exe" "$out/IonCircuit.exe"

cp "$out/IonCircuit.exe" "$tmp/zip/StoogeWars/StoogeWars.exe"
powershell -NoProfile -Command "Compress-Archive -Path '$(cygpath -w "$tmp/zip/StoogeWars")' -DestinationPath '$(cygpath -w "$tmp/StoogeWars-windows.zip")' -Force"
gh release create "$tag" "$tmp/StoogeWars-windows.zip" --target main --title "$tag" --notes "$notes"
rm -rf "$tmp"
echo "released $tag"
