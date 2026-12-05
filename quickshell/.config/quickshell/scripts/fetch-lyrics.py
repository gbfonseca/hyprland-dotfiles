#!/usr/bin/env python3
"""Fetch synced (LRC) or plain lyrics from lrclib.net with duration matching & local cache."""

import hashlib
import json
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "quickshell-lyrics"
LRC_RE = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)")
NOISE_RE = re.compile(
    r"\s*[\(\[](official\s*(music\s*)?video|official\s*audio|lyrics?|hd|4k|visualizer|mv|remaster(ed)?(\s*\d{4})?)[\)\]]",
    re.IGNORECASE,
)


def clean_title(title: str, artist: str) -> tuple[str, str]:
    t = NOISE_RE.sub("", title or "").strip()
    a = (artist or "").strip()
    if " - " in t and (not a or "youtube" in a.lower() or "topic" in a.lower() or "vevo" in a.lower()):
        parts = t.split(" - ", 1)
        a = parts[0].strip()
        t = parts[1].strip()
    a = re.sub(r"\s*-\s*Topic$", "", a, flags=re.IGNORECASE).strip()
    return t, a


def parse_lrc(lrc_text: str) -> list[dict]:
    lines = []
    for raw in lrc_text.splitlines():
        matches = list(LRC_RE.finditer(raw))
        if not matches:
            continue
        text = matches[-1].group(3).strip()
        for m in matches:
            mins = int(m.group(1))
            secs = float(m.group(2))
            lines.append({"t": round(mins * 60 + secs, 2), "text": text or "♪"})
    lines.sort(key=lambda x: x["t"])
    return lines


def http_get_json(url: str) -> dict | list | None:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "QuickshellDotfiles/1.0 (https://lrclib.net)"},
    )
    try:
        with urllib.request.urlopen(req, timeout=6) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except Exception:
        return None


def pick_best_candidate(items: list, duration: float | None) -> dict | None:
    valid = [it for it in items if isinstance(it, dict)]
    if not valid:
        return None
    synced = [it for it in valid if it.get("syncedLyrics")]
    pool = synced if synced else valid
    if duration and duration > 0:
        pool.sort(key=lambda it: abs(float(it.get("duration") or 0) - duration))
    return pool[0]


def fetch_lyrics(title: str, artist: str, duration: float | None = None) -> dict:
    clean_t, clean_a = clean_title(title, artist)
    if not clean_t:
        return {"synced": False, "duration": 0, "lines": []}

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    dur_key = str(int(round(duration))) if (duration and duration > 0) else "0"
    key = hashlib.sha256(f"v2::{clean_a.lower()}::{clean_t.lower()}::{dur_key}".encode()).hexdigest()[:24]
    cache_file = CACHE_DIR / f"{key}.json"
    if cache_file.is_file():
        try:
            return json.loads(cache_file.read_text(encoding="utf-8"))
        except Exception:
            pass

    result = None
    if clean_a:
        params = {"track_name": clean_t, "artist_name": clean_a}
        if duration and duration > 0:
            params["duration"] = int(round(duration))
        url = "https://lrclib.net/api/get?" + urllib.parse.urlencode(params)
        data = http_get_json(url)
        if isinstance(data, dict) and (data.get("syncedLyrics") or data.get("plainLyrics")):
            result = data

    if result is None:
        q = f"{clean_a} {clean_t}".strip() if clean_a else clean_t
        url = "https://lrclib.net/api/search?" + urllib.parse.urlencode({"q": q})
        items = http_get_json(url)
        if isinstance(items, list):
            result = pick_best_candidate(items, duration)

    payload = {"synced": False, "duration": 0, "lines": []}
    if isinstance(result, dict):
        track_dur = float(result.get("duration") or 0)
        if result.get("syncedLyrics"):
            parsed = parse_lrc(result["syncedLyrics"])
            if parsed:
                payload = {"synced": True, "duration": round(track_dur, 1), "lines": parsed}
        elif result.get("plainLyrics"):
            plain = [
                {"t": -1, "text": ln.strip()}
                for ln in result["plainLyrics"].splitlines()
                if ln.strip()
            ]
            if plain:
                payload = {"synced": False, "duration": round(track_dur, 1), "lines": plain}

    try:
        cache_file.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    except Exception:
        pass
    return payload


def main() -> int:
    title = sys.argv[1] if len(sys.argv) > 1 else ""
    artist = sys.argv[2] if len(sys.argv) > 2 else ""
    dur = None
    if len(sys.argv) > 3:
        try:
            dur = float(sys.argv[3])
        except ValueError:
            dur = None

    data = fetch_lyrics(title, artist, dur)
    print(json.dumps(data, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
