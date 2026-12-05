#!/usr/bin/env python3
"""Unified streaming AI chat bridge for Quickshell: Antigravity CLI (agy) + Ollama."""

import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path


def emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False), flush=True)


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


def stream_agy(prompt: str, model: str, conv_id: str, unsynced_history_json: str) -> None:
    agy_bin = find_agy()
    if not agy_bin:
        emit({"type": "error", "error": "Binário 'agy' não encontrado (~/.local/bin/agy)."})
        return

    effective_prompt = prompt
    try:
        unsynced = json.loads(unsynced_history_json) if unsynced_history_json else []
        if isinstance(unsynced, list) and len(unsynced) > 0:
            ctx_lines = []
            for msg in unsynced[-12:]:
                role = msg.get("role", "")
                text = (msg.get("text") or "").strip()
                if role == "user" and text:
                    ctx_lines.append(f"Usuário: {text}")
                elif role == "assistant" and text:
                    ctx_lines.append(f"Assistente: {text}")
            if ctx_lines:
                effective_prompt = (
                    "Contexto anterior desta conversa (respondido em outro provedor):\n"
                    + "\n".join(ctx_lines)
                    + "\n\nNova mensagem do usuário (responda diretamente dando continuidade):\n"
                    + prompt
                )
    except Exception:
        pass

    cmd = [agy_bin, "-p", effective_prompt, "--output-format", "stream-json", "--sandbox"]
    if model:
        cmd.extend(["--model", model])
    if conv_id:
        cmd.extend(["--conversation", conv_id])

    start_ts = time.monotonic()
    emit({"type": "status", "text": "Conectando..."})

    try:
        proc = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            bufsize=1,
            cwd=str(Path.home()),
        )
    except Exception as exc:
        emit({"type": "error", "error": str(exc)})
        return

    final_conv_id = conv_id or ""
    final_response = ""
    final_duration = 0.0
    streamed_any = False

    assert proc.stdout is not None
    for raw_line in proc.stdout:
        line = raw_line.strip()
        if not line or not line.startswith("{"):
            continue
        try:
            ev = json.loads(line)
        except Exception:
            continue

        ev_type = ev.get("event", "")
        if ev_type == "init":
            cid = ev.get("conversation_id") or ""
            if cid:
                final_conv_id = cid
                emit({"type": "init", "conversation_id": cid})
            emit({"type": "status", "text": "Pensando..."})
        elif ev_type == "step_update":
            su = ev.get("step_update") or {}
            cid = su.get("conversation_id") or ""
            if cid and not final_conv_id:
                final_conv_id = cid
            step_type = su.get("step_type", "")
            delta = su.get("text_delta") or ""
            thinking_delta = su.get("thinking_delta") or ""
            if thinking_delta and not streamed_any:
                emit({"type": "status", "text": "Raciocinando..."})
            if delta:
                streamed_any = True
                emit({"type": "delta", "text": delta})
            elif step_type and step_type not in ("user_input", "agent_response"):
                emit({"type": "status", "text": "Executando: " + step_type})
        elif ev_type == "result":
            res = ev.get("result") or {}
            cid = res.get("conversation_id") or ""
            if cid:
                final_conv_id = cid
            final_response = str(res.get("response", "") or "")
            final_duration = float(res.get("duration_seconds", 0.0) or 0.0)
            if res.get("status") not in (None, "", "SUCCESS"):
                emit({"type": "error", "error": res.get("error") or str(res.get("status"))})
                proc.wait()
                return

    stderr_out = proc.stderr.read().strip() if proc.stderr else ""
    rc = proc.wait()

    if not streamed_any and not final_response and rc != 0:
        err = stderr_out or f"agy retornou código {rc}"
        emit({"type": "error", "error": err[:360]})
        return

    elapsed = round(final_duration or (time.monotonic() - start_ts), 1)
    emit(
        {
            "type": "done",
            "conversation_id": final_conv_id,
            "duration": elapsed,
            "final_text": final_response.strip() if not streamed_any else "",
        }
    )


def stream_ollama(prompt: str, model: str, history_json: str) -> None:
    if not model:
        emit(
            {
                "type": "error",
                "error": "Nenhum modelo selecionado no Ollama. Baixe um com: ollama pull gpt-oss",
            }
        )
        return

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

    body = json.dumps({"model": model, "messages": messages, "stream": True}).encode("utf-8")
    req = urllib.request.Request(
        "http://127.0.0.1:11434/api/chat",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )

    start_ts = time.monotonic()
    emit({"type": "status", "text": "Carregando modelo..."})
    streamed_any = False
    in_thinking = False

    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            for raw_line in resp:
                line = raw_line.decode("utf-8", errors="replace").strip()
                if not line:
                    continue
                try:
                    ev = json.loads(line)
                except Exception:
                    continue

                if ev.get("error"):
                    emit({"type": "error", "error": str(ev["error"])})
                    return

                msg = ev.get("message") or {}
                thinking = msg.get("thinking") or ""
                content = msg.get("content") or ""

                if thinking and not content:
                    if not in_thinking:
                        in_thinking = True
                        emit({"type": "status", "text": "Raciocinando..."})
                if content:
                    streamed_any = True
                    emit({"type": "delta", "text": content})

                if ev.get("done"):
                    elapsed = round(time.monotonic() - start_ts, 1)
                    emit(
                        {
                            "type": "done",
                            "conversation_id": "",
                            "duration": elapsed,
                            "final_text": "" if streamed_any else "(sem resposta)",
                        }
                    )
                    return
    except urllib.error.URLError:
        emit(
            {
                "type": "error",
                "error": "Ollama não está rodando em localhost:11434. Inicie com: ollama serve",
            }
        )
    except Exception as exc:
        emit({"type": "error", "error": str(exc)})


def main() -> int:
    if len(sys.argv) < 2:
        emit({"type": "error", "error": "Missing subcommand"})
        return 1

    action = sys.argv[1]
    if action == "models":
        emit(list_models())
        return 0

    if action == "send":
        provider = sys.argv[2] if len(sys.argv) > 2 else "agy"
        model = sys.argv[3] if len(sys.argv) > 3 else ""
        conv_id = sys.argv[4] if len(sys.argv) > 4 else ""
        history_json = sys.argv[5] if len(sys.argv) > 5 else "[]"
        prompt = sys.argv[6] if len(sys.argv) > 6 else ""

        if not prompt.strip():
            emit({"type": "error", "error": "Prompt vazio"})
            return 0

        if provider == "ollama":
            stream_ollama(prompt, model, history_json)
        else:
            stream_agy(prompt, model, conv_id, history_json)
        return 0

    emit({"type": "error", "error": f"Unknown subcommand: {action}"})
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
