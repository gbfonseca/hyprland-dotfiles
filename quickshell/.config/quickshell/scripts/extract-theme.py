#!/usr/bin/env python3
"""Extract a harmonious dark Material-You-style UI palette from a static or video wallpaper."""

import colorsys
import io
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
from PIL import Image

VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}


def clamp(v: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, v))


def hls_to_hex(h: float, l: float, s: float) -> str:
    r, g, b = colorsys.hls_to_rgb(h % 1.0, clamp(l, 0.0, 1.0), clamp(s, 0.0, 1.0))
    return f"#{int(round(r * 255)):02x}{int(round(g * 255)):02x}{int(round(b * 255)):02x}"


def hue_dist(h1: float, h2: float) -> float:
    d = abs(h1 - h2) % 1.0
    return min(d, 1.0 - d)


def load_representative_image(media_path: str) -> Image.Image:
    ext = Path(media_path).suffix.lower()
    if ext in VIDEO_EXTS:
        if not shutil.which("ffmpeg"):
            raise RuntimeError("ffmpeg is required to extract colors from video wallpapers")
        for seek in ("00:00:01.500", "00:00:00"):
            proc = subprocess.run(
                [
                    "ffmpeg",
                    "-nostdin",
                    "-hide_banner",
                    "-loglevel",
                    "error",
                    "-ss",
                    seek,
                    "-i",
                    media_path,
                    "-frames:v",
                    "1",
                    "-vf",
                    "scale=240:-2",
                    "-f",
                    "image2pipe",
                    "-vcodec",
                    "png",
                    "-",
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                check=False,
            )
            if proc.returncode == 0 and proc.stdout:
                return Image.open(io.BytesIO(proc.stdout)).convert("RGB")
        raise RuntimeError(f"Failed to decode a video frame from {media_path}")
    return Image.open(media_path).convert("RGB")


def extract_palette(image_path: str, scheme: str = "tonal") -> dict:
    img = load_representative_image(image_path)
    img.thumbnail((140, 140), Image.Resampling.LANCZOS)

    quantized = img.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
    raw_palette = quantized.getpalette()
    counts = quantized.getcolors(maxcolors=32) or []

    clusters = []
    total_pixels = sum(c for c, _ in counts) or 1
    for count, idx in counts:
        r = raw_palette[idx * 3] / 255.0
        g = raw_palette[idx * 3 + 1] / 255.0
        b = raw_palette[idx * 3 + 2] / 255.0
        h, l, s = colorsys.rgb_to_hls(r, g, b)
        weight = count / total_pixels
        # Balance real visual area (dominance) with color richness (Material You style)
        lightness_ok = max(0.15, 1.0 - abs(l - 0.48) * 1.35)
        score = (weight ** 0.85) * (0.20 + s ** 1.15) * lightness_ok
        clusters.append((score, weight, h, l, s))

    clusters.sort(key=lambda x: x[0], reverse=True)

    # Primary accent: dominant colorful hue
    primary = next((c for c in clusters if c[4] >= 0.14 and 0.10 <= c[3] <= 0.90), None)
    if primary is None:
        primary = clusters[0] if clusters else (0, 1, 0.58, 0.50, 0.55)
    h1 = primary[2]

    # Secondary accent: distinct hue >= 36 deg away
    secondary = next(
        (c for c in clusters if c[4] >= 0.12 and hue_dist(c[2], h1) >= 0.10),
        None,
    )
    h2 = secondary[2] if secondary else (h1 + 0.12) % 1.0

    # Tertiary accent: distinct from both, or harmonious complement
    tertiary = next(
        (
            c
            for c in clusters
            if c[4] >= 0.12 and hue_dist(c[2], h1) >= 0.09 and hue_dist(c[2], h2) >= 0.09
        ),
        None,
    )
    h3 = tertiary[2] if tertiary else (h1 - 0.09) % 1.0

    # Scheme presets (Material You inspired)
    if scheme == "vibrant":
        s1 = clamp(max(primary[4], 0.72), 0.72, 0.92)
        s2 = clamp(max(secondary[4] if secondary else s1, 0.65), 0.65, 0.88)
        s3 = clamp(max(tertiary[4] if tertiary else s1, 0.68), 0.68, 0.88)
        bg_sat = clamp(s1 * 0.32, 0.16, 0.28)
        fg_sat = 0.22
        scheme_label = "Vibrante"
    elif scheme == "neutral":
        s1 = clamp(max(primary[4] * 0.75, 0.38), 0.38, 0.56)
        s2 = clamp(s1 * 0.9, 0.34, 0.52)
        s3 = clamp(s1 * 0.95, 0.36, 0.54)
        bg_sat = 0.08
        fg_sat = 0.08
        scheme_label = "Neutro"
    else:  # tonal (balanced default)
        s1 = clamp(max(primary[4], 0.58), 0.58, 0.82)
        s2 = clamp(max(secondary[4] if secondary else s1, 0.52), 0.52, 0.78)
        s3 = clamp(max(tertiary[4] if tertiary else s1, 0.55), 0.55, 0.78)
        bg_sat = clamp(s1 * 0.26, 0.13, 0.22)
        fg_sat = 0.16
        scheme_label = "Tonal"

    wall_name = Path(image_path).stem
    if len(wall_name) > 22:
        wall_name = wall_name[:21] + "…"

    return {
        "id": "wallpaper",
        "name": f"Wallpaper ({scheme_label})",
        "description": f"Gerado de {wall_name}",
        "bg": hls_to_hex(h1, 0.11, bg_sat),
        "bgDark": hls_to_hex(h1, 0.08, bg_sat),
        "bgAlt": hls_to_hex(h1, 0.15, bg_sat + 0.02),
        "surface": hls_to_hex(h1, 0.20, bg_sat + 0.04),
        "surfaceHi": hls_to_hex(h1, 0.26, bg_sat + 0.05),
        "border": hls_to_hex(h1, 0.33, bg_sat + 0.04),
        "fg": hls_to_hex(h1, 0.89, fg_sat),
        "fgMuted": hls_to_hex(h1, 0.75, fg_sat),
        "fgDim": hls_to_hex(h1, 0.49, fg_sat),
        "blue": hls_to_hex(h1, 0.68, s1),
        "purple": hls_to_hex(h2, 0.72, s2),
        "cyan": hls_to_hex(h3, 0.73, s3),
        "green": hls_to_hex(0.32, 0.65, 0.52),
        "yellow": hls_to_hex(0.11, 0.68, 0.68),
        "red": hls_to_hex(0.97, 0.68, 0.72),
    }


def to_hypr_rgba(hex_color: str) -> str:
    return f"rgba({hex_color.lstrip('#')}ff)"


def write_outputs(theme: dict, apply_now: bool) -> None:
    state_dir = Path.home() / ".local" / "state" / "dotfiles-theme"
    state_dir.mkdir(parents=True, exist_ok=True)

    wall_json = state_dir / "wallpaper-theme.json"
    wall_json.write_text(
        json.dumps(theme, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    if apply_now:
        apply_script = Path(__file__).resolve().parent / "apply-theme.py"
        if apply_script.is_file():
            subprocess.run(
                ["python3", str(apply_script), str(wall_json)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: extract-theme.py <wallpaper_path> [tonal|vibrant|neutral] [--no-apply]", file=sys.stderr)
        return 1

    img_path = sys.argv[1]
    scheme = "tonal"
    apply_now = True
    for arg in sys.argv[2:]:
        if arg == "--no-apply":
            apply_now = False
        elif arg in ("tonal", "vibrant", "neutral"):
            scheme = arg

    if not os.path.isfile(img_path):
        print(f"File not found: {img_path}", file=sys.stderr)
        return 2

    theme = extract_palette(img_path, scheme)
    write_outputs(theme, apply_now)
    print(json.dumps(theme, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
