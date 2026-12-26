#!/usr/bin/env python3
"""Turn raw captures into the site's pictures and clips, the GitHub GIF and the release stamp.

    python tools/media/build.py <raw frames folder> [--gif <path>] [--only stills|video|gif|release]

Needs Pillow and ffmpeg; the release stamp needs `gh`. media.json says which capture goes where.
"""

from __future__ import annotations

import argparse
import html
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFont

HERE = Path(__file__).resolve().parent
SITE = HERE.parents[1] / "site"
PLAN = json.loads((HERE / "media.json").read_text(encoding="utf-8"))
FONT = SITE / "fonts" / "anton-400.woff2"
CREAM, BLAZE, INK, ACID = (255, 236, 203), (255, 106, 20), (8, 6, 10), (184, 255, 64)


def run(*args: str) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True, encoding="utf-8").stdout


def fit(image: Image.Image, width: int, height: int) -> Image.Image:
    """Cover-crop to width x height."""
    scale = max(width / image.width, height / image.height)
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    left, top = (image.width - width) // 2, (image.height - height) // 2
    return image.crop((left, top, left + width, top + height))


def picture(raw: Path, name: str) -> Image.Image:
    """A capture by name: a still, or frame N of a clip written as name:N.
    `repo:path#x,y,w,h` takes a picture the repository already has, or a part of it."""
    if name.startswith("repo:"):
        path, _, box = name[5:].partition("#")
        image = Image.open(HERE.parents[1] / path).convert("RGB")
        if box:
            x, y, w, h = map(int, box.split(","))
            image = image.crop((x, y, x + w, y + h))
        return image
    name, _, frame = name.partition(":")
    file = raw / (f"{name}_{int(frame):04d}.jpg" if frame else f"{name}.jpg")
    return Image.open(file).convert("RGB")


def webp(image: Image.Image, name: str, width: int, quality: int = 78) -> None:
    fit(image, width, round(width * 9 / 16)).save(SITE / "img" / f"{name}-{width}.webp", quality=quality, method=6)


def stamp(marker: str, body: str) -> None:
    page = SITE / "index.html"
    text = page.read_text(encoding="utf-8")
    open_tag, close_tag = f"<!--{marker}-->", f"<!--/{marker}-->"
    parts = text.split(open_tag)
    assert len(parts) > 1, f"no {open_tag} in index.html"
    rebuilt = parts[0]
    for part in parts[1:]:
        _, rest = part.split(close_tag, 1)
        rebuilt += open_tag + body + close_tag + rest
    page.write_text(rebuilt, encoding="utf-8", newline="\n")


def stills(raw: Path) -> None:
    for arena, name in PLAN["arenas"].items():
        image = picture(raw, name)
        for width in (640, 1280):
            webp(image, f"a-{arena}", width)

    items = []
    for i, entry in enumerate(PLAN["gallery"]):
        image, slug = picture(raw, entry["from"]), entry["id"]
        webp(image, f"g-{slug}", 640)
        webp(image, f"g-{slug}", 1920, 80)
        wide = ' class="wide"' if entry.get("wide") else ""
        caption, alt = html.escape(entry["caption"]), html.escape(entry["alt"])
        sizes = "(max-width:720px) 100vw, 660px" if wide else "(max-width:720px) 50vw, 330px"
        srcset = f"img/g-{slug}-640.webp 640w" + (f", img/g-{slug}-1920.webp 1920w" if wide else "")
        items.append(
            f'      <li{wide}><button type="button" data-full="img/g-{slug}-1920.webp" data-caption="{caption}">'
            f'<img src="img/g-{slug}-640.webp" srcset="{srcset}" sizes="{sizes}" alt="{alt}" width="640" height="360" loading="lazy">'
            f"<span>{caption}</span></button></li>"
        )
    stamp("gallery", "\n" + "\n".join(items) + "\n")

    guns = []
    for gun in PLAN["guns"]:
        image, slug = picture(raw, gun["from"]), gun["id"]
        # The weapon sits low and right: keep that side of the frame.
        w, h = image.size
        image.crop((round(w * 0.3), round(h * 0.28), w, h)).resize((720, 450), Image.LANCZOS).save(
            SITE / "img" / f"gun-{slug}.webp", quality=80, method=6)
        guns.append(
            f'      <figure class="gun"><img src="img/gun-{slug}.webp" alt="{html.escape(gun["name"])} firing in first person" '
            f'width="720" height="450" loading="lazy"><figcaption><b>{html.escape(gun["name"])}</b>'
            f"<span>{html.escape(gun['text'])}</span></figcaption></figure>"
        )
    stamp("guns", "\n" + "\n".join(guns) + "\n")

    for entry in PLAN["hogs"]:
        webp(picture(raw, entry["from"]), f"hog-{entry['id']}", 640, 80)

    hero = picture(raw, PLAN["hero_poster"])
    for width in (640, 1280, 1920):
        webp(hero, "hero", width, 72)
    share_card(raw)


def lettering(image: Image.Image, lines: list[tuple[str, int, tuple]], bottom: int, left: int) -> None:
    draw = ImageDraw.Draw(image)
    y = image.height - bottom
    for text, size, colour in reversed(lines):
        font = ImageFont.truetype(str(FONT), size)
        y -= round(size * 1.08)
        draw.text((left + size // 24, y + size // 20), text, font=font, fill=(44, 9, 7))
        draw.text((left, y), text, font=font, fill=colour)


def shade(image: Image.Image, strength: float = 0.9) -> Image.Image:
    """Darkens toward the bottom left, where the lettering goes."""
    ramp = Image.linear_gradient("L").resize(image.size)
    mask = ramp.point(lambda v: round(max(0, v - 60) / 195 * 255 * strength))
    return Image.composite(Image.new("RGB", image.size, INK), image, mask)


def share_card(raw: Path) -> None:
    image = shade(fit(picture(raw, PLAN["hero_poster"]), 1200, 630))
    lettering(image, [("STOOGE", 150, CREAM), ("WARS", 150, BLAZE), ("FREE FOR WINDOWS", 44, ACID)], 36, 56)
    image.save(SITE / "img" / "share.jpg", quality=86)


def segment(raw: Path, part: dict, width: int, height: int, out: Path, fps: int = 30) -> float:
    """One clip's frames as a video file; returns its length in seconds."""
    name, first, count = part["from"], part.get("start", 0), part["frames"]
    run("ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-start_number", str(first),
        "-i", str(raw / f"{name}_%04d.jpg"), "-frames:v", str(count),
        "-vf", f"scale={width}:{height}:force_original_aspect_ratio=increase,crop={width}:{height},format=yuv420p",
        "-c:v", "libx264", "-preset", "slow", "-crf", "17", str(out))
    return count / fps


def montage(raw: Path, parts: list[dict], out: Path, width: int, height: int, crf: int, fade: float = 0.3) -> None:
    with tempfile.TemporaryDirectory() as temp:
        files, lengths = [], []
        for i, part in enumerate(parts):
            files.append(Path(temp) / f"{i}.mp4")
            lengths.append(segment(raw, part, width, height, files[-1]))
        inputs = [a for f in files for a in ("-i", str(f))]
        chain, last, offset = [], "0:v", 0.0
        for i in range(1, len(files) if fade else 1):
            offset += lengths[i - 1] - fade
            chain.append(f"[{last}][{i}:v]xfade=transition=fade:duration={fade}:offset={offset:.3f}[v{i}]")
            last = f"v{i}"
        graph = ["-filter_complex", ";".join(chain), "-map", f"[{last}]"] if chain else []
        if not fade and len(files) > 1:  # hard cuts
            graph = ["-filter_complex", "".join(f"[{i}:v]" for i in range(len(files))) + f"concat=n={len(files)}:v=1[v]", "-map", "[v]"]
        run("ffmpeg", "-y", "-loglevel", "error", *inputs, *graph, "-an", "-c:v", "libx264", "-preset", "slow",
            "-crf", str(crf), "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out))


def videos(raw: Path) -> None:
    out = SITE / "video"
    out.mkdir(exist_ok=True)
    montage(raw, PLAN["hero"], out / "hero.mp4", 1280, 720, 30, fade=0)
    montage(raw, PLAN["hero"], out / "hero-small.mp4", 640, 360, 32, fade=0)
    # The page names the arena on screen: when each cut starts.
    at, cuts = 0, []
    for part in PLAN["hero"]:
        cuts.append(f'<li data-t="{at / 30:.2f}">{html.escape(part["arena"])}</li>')
        at += part["frames"]
    stamp("cuts", "".join(cuts))
    montage(raw, PLAN["intro"], out / "intro.mp4", 960, 540, 28, fade=0)
    first = PLAN["intro"][0]
    fit(picture(raw, f"{first['from']}:{first.get('start', 0)}"), 960, 540).save(SITE / "img" / "intro.webp", quality=72, method=6)
    montage(raw, PLAN["reel"], out / "reel.mp4", 1280, 720, 30)
    for name, parts in PLAN["clips"].items():
        montage(raw, parts, out / f"{name}.mp4", 1280, 720, 31)
        first = parts[0]
        webp_frame = picture(raw, f"{first['from']}:{first.get('start', 0)}")
        fit(webp_frame, 1280, 720).save(SITE / "img" / f"c-{name}.webp", quality=74, method=6)


def gif(raw: Path, target: Path) -> None:
    """Title, fly-over, fight, another place, vehicles and dinosaurs, and round again."""
    width, height, fps = 720, 405, 10
    with tempfile.TemporaryDirectory() as temp:
        frames = Path(temp)
        count = 0

        def keep(image: Image.Image) -> None:
            nonlocal count
            image.save(frames / f"{count:04d}.png")
            count += 1

        for step in PLAN["gif"]:
            title = step.get("title")
            for i in range(step["frames"]):
                source = step.get("start", 0) + i * step.get("every", 2)
                image = fit(picture(raw, f"{step['from']}:{source}"), width, height)
                image = ImageEnhance.Color(image).enhance(1.08)
                if title:
                    image = shade(image, 0.85)
                    lettering(image, [("STOOGE", 108, CREAM), ("WARS", 108, BLAZE)], 22, 30)
                elif step.get("label"):
                    lettering(image, [(step["label"], 44, CREAM)], height - 62 if step.get("top") else 14, 22)
                keep(image)
        target.parent.mkdir(parents=True, exist_ok=True)
        run("ffmpeg", "-y", "-loglevel", "error", "-framerate", str(fps), "-i", str(frames / "%04d.png"),
            "-vf", "hqdn3d=6:4:9:6,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle",
            "-loop", "0", str(target))
    print(f"{target.name}: {count / fps:.1f} s, {target.stat().st_size / 1e6:.1f} MB")


def release() -> None:
    """Stamps the newest release that really has a Windows download into the page and release.json."""
    listed = json.loads(run("gh", "api", "repos/Chimthuwu/stooge-wars/releases?per_page=30"))
    for found in listed:
        zips = [a for a in found["assets"] if a["name"] == "StoogeWars-windows.zip" and a["state"] == "uploaded"]
        if found["draft"] or found["prerelease"] or not zips:
            continue
        asset = zips[0]
        data = {
            "tag": found["tag_name"], "published": found["published_at"], "page": found["html_url"],
            "download": asset["browser_download_url"], "bytes": asset["size"], "digest": asset.get("digest"),
        }
        break
    else:
        raise SystemExit("No release has StoogeWars-windows.zip: not stamping anything.")
    (SITE / "release.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8", newline="\n")
    stamp("version", " ".join(data["tag"].split("-")[:2]))
    stamp("size", f"{round(data['bytes'] / 1048576)} MB")
    stamp("date", data["published"][:10])
    page = SITE / "index.html"
    text = page.read_text(encoding="utf-8")
    latest = "https://github.com/Chimthuwu/stooge-wars/releases/latest/download/StoogeWars-windows.zip"
    text = re.sub(r'(data-download href=")[^"]*(")', lambda m: m[1] + data["download"] + m[2], text)
    text = re.sub(r'(data-notes href=")[^"]*(")', lambda m: m[1] + data["page"] + m[2], text)
    assert latest not in text
    page.write_text(text, encoding="utf-8", newline="\n")
    print("release", data["tag"], data["bytes"])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", type=Path, nargs="?")
    parser.add_argument("--gif", type=Path, help="where to write StoogeWars.gif")
    parser.add_argument("--only", choices=["stills", "video", "gif", "release"])
    args = parser.parse_args()
    assert shutil.which("ffmpeg"), "ffmpeg is not on PATH"
    wanted = [args.only] if args.only else ["stills", "video", "gif", "release"]
    for step in wanted:
        if step == "stills":
            stills(args.raw)
        elif step == "video":
            videos(args.raw)
        elif step == "gif" and args.gif:
            gif(args.raw, args.gif)
        elif step == "release":
            release()


if __name__ == "__main__":
    main()
