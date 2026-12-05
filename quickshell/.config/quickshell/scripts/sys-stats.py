#!/usr/bin/env python3
"""Lightweight Linux sysfs telemetry collector for Quickshell SystemMonitor."""

import glob
import json
import os
import re
import shutil
import subprocess
import time
from pathlib import Path


def read_text(path: str) -> str:
    try:
        return Path(path).read_text(encoding="utf-8", errors="ignore").strip()
    except Exception:
        return ""


def read_int(path: str, default: int = 0) -> int:
    try:
        return int(read_text(path))
    except Exception:
        return default


def sample_cpu_pct() -> int:
    def read_stat():
        line = read_text("/proc/stat").splitlines()[0]
        parts = [int(x) for x in line.split()[1:8]]
        idle = parts[3] + parts[4]
        total = sum(parts)
        return idle, total

    try:
        i1, t1 = read_stat()
        time.sleep(0.12)
        i2, t2 = read_stat()
        dt = t2 - t1
        if dt <= 0:
            return 0
        return max(0, min(100, round(((dt - (i2 - i1)) / dt) * 100)))
    except Exception:
        return 0


def get_cpu_info() -> dict:
    model = "CPU"
    for line in read_text("/proc/cpuinfo").splitlines():
        if line.startswith("model name"):
            model = line.split(":", 1)[1].strip()
            model = re.sub(r"\s+\d+-Core Processor$", "", model)
            for junk in ("AMD ", "Intel(R) Core(TM) ", " with Radeon Graphics"):
                model = model.replace(junk, "")
            model = model.strip()
            break

    freqs = []
    for f in glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq"):
        v = read_int(f, 0)
        if v > 0:
            freqs.append(v)
    freq_ghz = round((sum(freqs) / len(freqs)) / 1_000_000.0, 2) if freqs else 0.0

    load_raw = read_text("/proc/loadavg").split()
    load1 = load_raw[0] if load_raw else "0.00"

    temp_main = None
    temp_ccd = None
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        name = read_text(f"{hw}/name")
        if name in ("k10temp", "zenpower", "coretemp", "acpitz"):
            for tpath in sorted(glob.glob(f"{hw}/temp*_input")):
                val = read_int(tpath, 0)
                if val <= 0:
                    continue
                c = round(val / 1000.0)
                lbl = read_text(tpath.replace("_input", "_label")).lower()
                if lbl in ("tctl", "package id 0", "tdie") or temp_main is None:
                    if lbl in ("tctl", "package id 0", "tdie"):
                        temp_main = c
                    elif temp_main is None:
                        temp_main = c
                if "tccd" in lbl and temp_ccd is None:
                    temp_ccd = c
            if temp_main is not None and name != "acpitz":
                break

    return {
        "model": model,
        "pct": sample_cpu_pct(),
        "freq_ghz": freq_ghz,
        "temp": temp_main,
        "temp_ccd": temp_ccd,
        "load": load1,
    }


def get_gpu_info() -> dict:
    # 1. AMD / sysfs DRM
    for busy_path in sorted(glob.glob("/sys/class/drm/card*/device/gpu_busy_percent")):
        dev_dir = os.path.dirname(busy_path)
        busy = read_int(busy_path, 0)
        vram_used = read_int(f"{dev_dir}/mem_info_vram_used", 0)
        vram_total = read_int(f"{dev_dir}/mem_info_vram_total", 0)
        vram_used_gb = round(vram_used / (1024 ** 3), 1)
        vram_total_gb = round(vram_total / (1024 ** 3), 1)
        vram_pct = round((vram_used / vram_total) * 100) if vram_total > 0 else 0

        # GPU marketing name via lspci
        gpu_name = "AMD Radeon"
        try:
            pci_slot = os.path.basename(os.path.realpath(dev_dir))
            out = subprocess.check_output(["lspci", "-s", pci_slot], text=True, timeout=2)
            if "[" in out and "]" in out:
                brackets = [seg.split("]")[0] for seg in out.split("[")[1:]]
                if brackets:
                    gpu_name = brackets[-1]
        except Exception:
            pass

        temp_edge = None
        temp_junc = None
        temp_mem = None
        power_w = None
        fan_rpm = None

        for hw in sorted(glob.glob(f"{dev_dir}/hwmon/hwmon*")):
            for tpath in sorted(glob.glob(f"{hw}/temp*_input")):
                val = read_int(tpath, 0)
                if val <= 0:
                    continue
                c = round(val / 1000.0)
                lbl = read_text(tpath.replace("_input", "_label")).lower()
                if lbl == "edge" or (not lbl and temp_edge is None):
                    temp_edge = c
                elif lbl in ("junction", "hotspot"):
                    temp_junc = c
                elif lbl == "mem":
                    temp_mem = c
            pw = read_int(f"{hw}/power1_average", 0) or read_int(f"{hw}/power1_input", 0)
            if pw > 0:
                power_w = round(pw / 1_000_000.0)
            if os.path.isfile(f"{hw}/fan1_input"):
                fan_rpm = read_int(f"{hw}/fan1_input", 0)

        return {
            "available": True,
            "name": gpu_name,
            "pct": busy,
            "vram_used_gb": vram_used_gb,
            "vram_total_gb": vram_total_gb,
            "vram_pct": vram_pct,
            "temp_edge": temp_edge,
            "temp_junction": temp_junc,
            "temp_mem": temp_mem,
            "power_w": power_w,
            "fan_rpm": fan_rpm,
        }

    # 2. NVIDIA fallback
    if shutil.which("nvidia-smi"):
        try:
            out = subprocess.check_output(
                [
                    "nvidia-smi",
                    "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw",
                    "--format=csv,noheader,nounits",
                ],
                text=True,
                timeout=2,
            ).splitlines()[0]
            p = [x.strip() for x in out.split(",")]
            used_gb = round(float(p[2]) / 1024.0, 1)
            tot_gb = round(float(p[3]) / 1024.0, 1)
            return {
                "available": True,
                "name": p[0],
                "pct": int(float(p[1])),
                "vram_used_gb": used_gb,
                "vram_total_gb": tot_gb,
                "vram_pct": round((used_gb / tot_gb) * 100) if tot_gb > 0 else 0,
                "temp_edge": int(float(p[4])),
                "temp_junction": None,
                "temp_mem": None,
                "power_w": round(float(p[5])) if p[5] not in ("", "[N/A]") else None,
                "fan_rpm": None,
            }
        except Exception:
            pass

    return {"available": False}


def get_mem_info() -> dict:
    kv = {}
    for line in read_text("/proc/meminfo").splitlines():
        if ":" in line:
            k, v = line.split(":", 1)
            parts = v.strip().split()
            if parts:
                try:
                    kv[k] = int(parts[0])  # KiB
                except ValueError:
                    pass
    total_kb = kv.get("MemTotal", 1)
    avail_kb = kv.get("MemAvailable", 0)
    used_kb = max(0, total_kb - avail_kb)
    swap_total = kv.get("SwapTotal", 0)
    swap_free = kv.get("SwapFree", 0)
    swap_used = max(0, swap_total - swap_free)

    return {
        "used_gb": round(used_kb / (1024 ** 2), 1),
        "total_gb": round(total_kb / (1024 ** 2), 1),
        "pct": round((used_kb / total_kb) * 100) if total_kb > 0 else 0,
        "swap_used_gb": round(swap_used / (1024 ** 2), 1),
        "swap_total_gb": round(swap_total / (1024 ** 2), 1),
    }


def get_nvme_temps() -> list:
    res = []
    idx = 1
    for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        if read_text(f"{hw}/name") == "nvme":
            val = read_int(f"{hw}/temp1_input", 0)
            if val > 0:
                res.append({"name": f"NVMe {idx}", "temp": round(val / 1000.0)})
                idx += 1
    return res


def get_top_procs() -> list:
    procs = []
    try:
        out = subprocess.check_output(
            ["ps", "-eo", "comm,%cpu,%mem", "--sort=-%cpu", "--no-headers"],
            text=True,
            timeout=2,
        )
        for line in out.splitlines()[:5]:
            parts = line.split()
            if len(parts) >= 3:
                name = parts[0]
                if name in ("ps", "python3"):
                    continue
                procs.append({"name": name, "cpu": parts[1], "mem": parts[2]})
                if len(procs) >= 4:
                    break
    except Exception:
        pass
    return procs


def main() -> int:
    payload = {
        "cpu": get_cpu_info(),
        "gpu": get_gpu_info(),
        "mem": get_mem_info(),
        "nvme": get_nvme_temps(),
        "top_procs": get_top_procs(),
    }
    print(json.dumps(payload, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
