#!/usr/bin/env bash
# One-off: the Windows half of tools/release.sh, for when the web deploy is not part of this
# release (the web pck is over Cloudflare's 25 MiB file cap; see the session notes).
# Same gates and the same tag scheme, so friends' self-updaters pick it up.
set -e
notes="${1:?say what changed}"
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(cd "$repo/../Arena PewPew builds" && pwd)"
tmp="$repo/../sw-release-tmp"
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

rm -f "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit.exe" "$out/IonCircuit-previous.exe" 2>/dev/null || true
mv "$out/IonCircuit-candidate.exe" "$out/IonCircuit.exe"

cp "$out/IonCircuit.exe" "$tmp/zip/StoogeWars/StoogeWars.exe"
powershell -NoProfile -Command "Compress-Archive -Path '$(cygpath -w "$tmp/zip/StoogeWars")' -DestinationPath '$(cygpath -w "$tmp/StoogeWars-windows.zip")' -Force"
gh release create "$tag" "$tmp/StoogeWars-windows.zip" --target main --title "$tag" --notes "$notes"
echo "released $tag"
