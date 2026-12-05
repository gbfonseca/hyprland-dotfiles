#!/usr/bin/env python3
"""Unified lightweight AI chat bridge for Quickshell: Antigravity CLI (agy) + Ollama."""

import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path


def find_agy() -> str | None:
    candidates = [
        str(Path.home() / ".local" / "bin" / "agy"),
        shutil.which("agy") or "",
    ]
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return None


def list_models() -> dict:
    result = {"agy": [], "ollama": [], "agy_available": False, "ollama_available": False}

    agy_bin = find_agy()
    if agy_bin:
        result["agy_available"] = True
        try:
            proc = subprocess.run(
                [agy_bin, "models"],
                capture_output=True,
                text=True,
                timeout=10,
                check=False,
            )
            for line in proc.stdout.splitlines():
                if "\t" in line:
                    mid, label = line.split("\t", 1)
                    mid = mid.strip()
                    label = label.strip()
                    if mid:
                        result["agy"].append({"id": mid, "name": label or mid})
        except Exception:
            pass
        if not result["agy"]:
            result["agy"] = [
                {"id": "", "name": "Padrão (Antigravity)"},
                {"id": "gemini-4-neon-medium", "name": "Gemini 4 Neon (Medium)"},
                {"id": "gemini-4-neon-high", "name": "Gemini 4 Neon (High)"},
                {"id": "claude-sonnet-5-5-medium", "name": "Claude Sonnet 5.5"},
            ]

    # Query local Ollama daemon first, fallback to `ollama list`
    try:
        with urllib.request.urlopen("http://127.0.0.1:11434/api/tags", timeout=2) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            result["ollama_available"] = True
            for m in data.get("models", []):
                name = m.get("name", "")
                if name:
                    result["ollama"].append({"id": name, "name": name})
    except Exception:
        ollama_bin = shutil.which("ollama")
        if ollama_bin:
            result["ollama_available"] = True
            try:
                proc = subprocess.run(
                    [ollama_bin, "list"],
                    capture_output=True,
                    text=True,
                    timeout=4,
                    check=False,
                )
                for line in proc.stdout.splitlines()[1:]:
                    parts = line.split()
                    if parts:
                        result["ollama"].append({"id": parts[0], "name": parts[0]})
            except Exception:
                pass

    return result


def send_agy(prompt: str, model: str, conv_id: str) -> dict:
    agy_bin = find_agy()
    if not agy_bin:
        return {"ok": False, "error": "Binário 'agy' não encontrado (~/.local/bin/agy)."}

    cmd = [agy_bin, "-p", prompt, "--output-format", "json", "--sandbox"]
    if model:
        cmd.extend(["--model", model])
    if conv_id:
        cmd.extend(["--conversation", conv_id])

    try:
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=180,
            check=False,
            cwd=str(Path.home()),
        )
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "Tempo limite atingido aguardando resposta do Antigravity."}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}

    raw = (proc.stdout or "").strip()
    # agy --output-format json prints one JSON object (possibly after status lines)
    parsed = None
    for candidate in reversed(raw.splitlines()):
        candidate = candidate.strip()
        if candidate.startswith("{") and candidate.endswith("}"):
            try:
                parsed = json.loads(candidate)
                break
            except Exception:
                continue
    if parsed is None and raw.startswith("{"):
        try:
            parsed = json.loads(raw)
        except Exception:
            pass

    if isinstance(parsed, dict) and parsed.get("response") is not None:
        return {
            "ok": True,
            "response": str(parsed.get("response", "")).strip(),
            "conversation_id": str(parsed.get("conversation_id", conv_id or "")),
            "duration": round(float(parsed.get("duration_seconds", 0.0) or 0.0), 1),
        }

    err_msg = (proc.stderr or raw or f"agy retornou código {proc.returncode}").strip()
    if len(err_msg) > 360:
        err_msg = err_msg[:360] + "…"
    return {"ok": False, "error": err_msg}


def send_ollama(prompt: str, model: str, history_json: str) -> dict:
    if not model:
        return {
            "ok": False,
            "error": "Nenhum modelo selecionado no Ollama. Baixe um com: ollama pull qwen2.5:3b",
        }

    messages = []
    try:
        hist = json.loads(history_json) if history_json else []
        if isinstance(hist, list):
            for msg in hist[-12:]:
                role = msg.get("role", "")
                text = msg.get("text", "")
                if role in ("user", "assistant") and text:
                    messages.append({"role": role, "content": text})
    except Exception:
        pass
    messages.append({"role": "user", "content": prompt})

    body = json.dumps({"model": model, "messages": messages, "stream": False}).encode("utf-8")
    req = urllib.request.Request(
        "http://127.0.0.1:11434/api/chat",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            content = data.get("message", {}).get("content", "").strip()
            return {"ok": True, "response": content or "(sem resposta)", "conversation_id": ""}
    except urllib.error.URLError:
        return {
            "ok": False,
            "error": "Ollama não está rodando em localhost:11434. Inicie com: ollama serve",
        }
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


def main() -> int:
    if len(sys.argv) < 2:
        print(json.dumps({"ok": False, "error": "Missing subcommand"}))
        return 1

    action = sys.argv[1]
    if action == "models":
        print(json.dumps(list_models(), ensure_ascii=False))
        return 0

    if action == "send":
        provider = sys.argv[2] if len(sys.argv) > 2 else "agy"
        model = sys.argv[3] if len(sys.argv) > 3 else ""
        conv_id = sys.argv[4] if len(sys.argv) > 4 else ""
        history_json = sys.argv[5] if len(sys.argv) > 5 else "[]"
        prompt = sys.argv[6] if len(sys.argv) > 6 else ""

        if not prompt.strip():
            print(json.dumps({"ok": False, "error": "Prompt vazio"}))
            return 0

        if provider == "ollama":
            out = send_ollama(prompt, model, history_json)
        else:
            out = send_agy(prompt, model, conv_id)

        print(json.dumps(out, ensure_ascii=False))
        return 0

    print(json.dumps({"ok": False, "error": f"Unknown subcommand: {action}"}))
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
