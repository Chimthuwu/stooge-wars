#!/usr/bin/env bash
# Publish a release: Windows build (which updates itself from here on), web build, GitHub release.
#   bash tools/release.sh "what changed"
# Run it from a committed and pushed main. It builds from a clean copy of HEAD, so uncommitted work
# stays out. Friends' games pick the release up by its build-<number>-<sha> tag.
set -e
notes="${1:?say what changed: bash tools/release.sh \"notes\"}"
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(cd "$repo/../Arena PewPew builds" && pwd)"
tmp="$repo/../sw-release-tmp"
cd "$repo"
git fetch -q origin
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "push or pull first: HEAD is not origin/main"; exit 1; }
number="$(git rev-list --count HEAD)"
tag="build-$number-$(git rev-parse --short HEAD)"

rm -rf "$tmp"; mkdir -p "$tmp/src" "$tmp/zip/StoogeWars"
git archive HEAD | tar -x -C "$tmp/src"
cp -r .godot ut99_imported "$tmp/src/"
mkdir -p "$tmp/src/music"; cp -rn music/. "$tmp/src/music/" 2>/dev/null || true
echo "$number" > "$tmp/src/version.txt"

cd "$tmp/src"
godot --headless --path . --import >/dev/null 2>&1 || true
timeout 300 godot --headless --path . --script res://tools/load_check.gd 2>&1 | grep -E "CHECK FAIL|RESULT load_check" | tee ../load.txt
grep -q "failed=0" ../load.txt || { echo "not publishing: a script does not load"; exit 1; }
rm -f "$out/IonCircuit-candidate.exe"
godot --headless --path . --export-release "Windows Desktop" "$out/IonCircuit-candidate.exe" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" && exit 1
[ -s "$out/IonCircuit-candidate.exe" ] || { echo "Windows export failed"; exit 1; }
godot --headless --path . --export-release "Web" "$out/web/index.html" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" && exit 1
cd "$repo"

# A running copy can be renamed but not overwritten.
rm -f "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit.exe" "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit-candidate.exe" "$out/IonCircuit.exe"

node server/publish-web.js "$(cygpath -m "$out/web")" | tail -1
npx --yes wrangler@4 pages deploy "$(cygpath -m "$out/web")" --project-name stooge-wars --branch main 2>&1 | grep -i "deployment complete"

cp "$out/IonCircuit.exe" "$tmp/zip/StoogeWars/StoogeWars.exe"
powershell -NoProfile -Command "Compress-Archive -Path '$(cygpath -w "$tmp/zip/StoogeWars")' -DestinationPath '$(cygpath -w "$tmp/StoogeWars-windows.zip")' -Force"
gh release create "$tag" "$tmp/StoogeWars-windows.zip" --target main --title "$tag" --notes "$notes"
rm -rf "$tmp"
echo "released $tag"
