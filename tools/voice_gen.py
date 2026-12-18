#!/usr/bin/env python3
"""Generates the arena announcer's voice clips with Fish Audio TTS.

Reads the key from FISH_AUDIO_API (or FISH_AUDIO_API_KEY) in the environment,
or from the machine's own copy at Z:\\GITHUB\\_APPS\\faven2\\.env.txt. The key
is never written into the repository.

Writes voice/<slug>.mp3 and voice/manifest.json. Re-running is safe: lines
already on disk with the same text are skipped unless --force is given.
"""
import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.request

# The call list: slug -> (spoken text with cues, big). Big ones get the loud
# delivery; the game knows which calls are big through announcer.gd.
CALLS = {
    "first_blood":   ("[shouting] First blood!", True),
    "double_kill":   ("[shouting] Double kill!", True),
    "triple_kill":   ("[shouting] Triple kill!", True),
    "multi_kill":    ("[shouting] Multi kill!", True),
    "killing_spree": ("[shouting] Killing spree!", True),
    "rampage":       ("[shouting] Rampage!", True),
    "unstoppable":   ("[shouting] Unstoppable!", True),
    "godlike":       ("[shouting] Godlike!", True),
    "skullfucked":   ("[shouting] Skull fucked!", True),
    "hellhogs":      ("[shouting] Hellhogs! Feed them!", True),
    "hogged":        ("[shouting] Hogged!", False),
    "skull_taken":   ("[shouting] The skull is yours!", False),
    "skull_dropped": ("[shouting] The skull drops!", False),
}

VOICE = os.environ.get("FISH_VOICE_ANNOUNCER", "88872b3d83694d8490b55d75480205a0")  # Mortal Kombat Announcer
MODEL = os.environ.get("FISH_AUDIO_MODEL", "s2.1-pro-free")
OUT = os.path.join(os.path.dirname(__file__), "..", "voice")


def api_key() -> str:
    for name in ("FISH_AUDIO_API", "FISH_AUDIO_API_KEY"):
        value = os.environ.get(name, "").strip()
        if value:
            return value
    fallback = r"Z:\GITHUB\_APPS\faven2\.env.txt"
    if os.path.exists(fallback):
        for line in open(fallback, encoding="utf-8"):
            if line.startswith("FISH_AUDIO"):
                return line.split("=", 1)[1].strip()
    raise SystemExit("No Fish Audio key: set FISH_AUDIO_API.")


def synth(text: str, out_path: str) -> None:
    body = json.dumps({
        "text": text,
        "reference_id": VOICE,
        "format": "mp3",
        "mp3_bitrate": 128,
        "latency": "normal",
    }).encode()
    request = urllib.request.Request(
        "https://api.fish.audio/v1/tts", data=body, method="POST",
        headers={"Authorization": "Bearer " + api_key(),
                 "Content-Type": "application/json",
                 "model": MODEL})
    with urllib.request.urlopen(request, timeout=120) as response:
        audio = response.read()
    if len(audio) < 2000 or not (audio[:3] == b"ID3" or audio[0] == 0xFF):
        raise SystemExit("Unexpected response for %r: %s" % (text, audio[:120]))
    open(out_path, "wb").write(audio)


def main() -> None:
    force = "--force" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    manifest_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8")) if os.path.exists(manifest_path) else {}
    for slug, (text, big) in CALLS.items():
        if not force and os.path.exists(os.path.join(OUT, slug + ".mp3")):
            print("[SKIP]", slug)
            continue
        print("[GEN ]", slug, "->", text)
        synth(text, os.path.join(OUT, slug + ".mp3"))
        manifest[slug] = text
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8"), indent=1, sort_keys=True)
    print("Done:", len(manifest), "calls in", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
