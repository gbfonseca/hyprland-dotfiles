#!/usr/bin/env python3
"""Scan static & live wallpapers and maintain cached poster thumbnails for videos."""

import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}
GIF_EXTS = {".gif"}
VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}
ALL_EXTS = IMAGE_EXTS | GIF_EXTS | VIDEO_EXTS

CACHE_DIR = Path.home() / ".cache" / "dotfiles-theme" / "wall-thumbs"


def classify_ext(path: Path) -> str:
    ext = path.suffix.lower()
    if ext in VIDEO_EXTS:
        return "video"
    if ext in GIF_EXTS:
        return "gif"
    if ext in IMAGE_EXTS:
        return "image"
    return ""


def ensure_video_poster(video_path: Path) -> str:
    try:
        st = video_path.stat()
    except OSError:
        return ""

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    key = hashlib.sha1(
        f"{video_path.resolve()}:{st.st_mtime_ns}:{st.st_size}".encode("utf-8", "surrogateescape")
    ).hexdigest()[:20]
    out_file = CACHE_DIR / f"{key}.jpg"

    if out_file.is_file() and out_file.stat().st_size > 0:
        return str(out_file)

    if not shutil.which("ffmpeg"):
        return ""

    tmp_file = CACHE_DIR / f".{key}.{os.getpid()}.tmp.jpg"
    for seek in ("00:00:01", "00:00:00"):
        cmd = [
            "ffmpeg",
            "-nostdin",
            "-hide_banner",
            "-loglevel",
            "error",
            "-y",
            "-ss",
            seek,
            "-i",
            str(video_path),
            "-frames:v",
            "1",
            "-vf",
            "scale=640:-2",
            "-q:v",
            "4",
            "-f",
            "image2",
            str(tmp_file),
        ]
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        if tmp_file.is_file() and tmp_file.stat().st_size > 0:
            os.replace(tmp_file, out_file)
            return str(out_file)

    if tmp_file.exists():
        try:
            tmp_file.unlink()
        except OSError:
            pass
    return ""


def poster_for(path_str: str) -> str:
    p = Path(path_str).expanduser()
    if not p.is_file():
        return ""
    kind = classify_ext(p)
    if kind == "video":
        return ensure_video_poster(p)
    if kind in ("image", "gif"):
        return str(p)
    return ""


def iter_dir_files(base: Path, max_depth: int = 2):
    if not base.is_dir():
        return
    base_parts = len(base.parts)
    for root, dirs, files in os.walk(base):
        rel_depth = len(Path(root).parts) - base_parts
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        if rel_depth >= max_depth:
            dirs[:] = []
        for fname in files:
            if fname.startswith("."):
                continue
            fpath = Path(root) / fname
            if fpath.suffix.lower() in ALL_EXTS and fpath.is_file():
                yield fpath


def scan_wallpapers(limit: int = 48) -> list[dict]:
    home = Path.home()
    priority_dirs = [
        (0, home / ".local" / "share" / "wallpapers"),
        (0, home / "Pictures" / "Wallpapers"),
        (1, home / "Pictures"),
        (2, home / "Downloads"),
        (2, home / "Transferências"),
    ]

    candidates = []
    seen_real = set()
    seen_sig = set()

    for tier, folder in priority_dirs:
        tier_items = []
        for fpath in iter_dir_files(folder, max_depth=2):
            try:
                real = str(fpath.resolve())
                st = fpath.stat()
            except OSError:
                continue
            if real in seen_real:
                continue
            sig = (fpath.name.lower(), st.st_size)
            if sig in seen_sig:
                continue
            seen_real.add(real)
            seen_sig.add(sig)
            tier_items.append((tier, -st.st_mtime, fpath))
        tier_items.sort(key=lambda x: (x[0], x[1]))
        candidates.extend(tier_items)

    results = []
    for _, _, fpath in candidates[:limit]:
        kind = classify_ext(fpath)
        if not kind:
            continue
        thumb = ensure_video_poster(fpath) if kind == "video" else str(fpath)
        results.append(
            {
                "path": str(fpath),
                "kind": kind,
                "live": kind in ("video", "gif"),
                "thumb": thumb,
            }
        )
    return results


def main() -> int:
    if len(sys.argv) >= 3 and sys.argv[1] == "--poster":
        sys.stdout.write(poster_for(sys.argv[2]))
        return 0

    items = scan_wallpapers()
    print(json.dumps(items, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
