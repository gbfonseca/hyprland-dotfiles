#!/usr/bin/env python3
"""Unified streaming AI chat bridge for Quickshell.

Providers are auto-detected: only the ones installed on this machine are
reported by `models`, so the UI shows exactly what is available.

  models                                         -> {"providers": [...]}
  send <provider> <model> <session> <history> <prompt>
                                                 -> JSON lines: init/status/delta/done/error

Supported: Antigravity (agy), Claude Code (claude), Codex (codex),
Gemini CLI (gemini), OpenCode (opencode) and Ollama (local HTTP API).
"""

import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HOME = Path.home()
OLLAMA_URL = "http://127.0.0.1:11434"

# Quickshell is usually started by the compositor with a minimal PATH, so look
# in the usual per-user install locations too.
EXTRA_BIN_DIRS = [
    HOME / ".local" / "bin",
    HOME / ".opencode" / "bin",
    HOME / ".bun" / "bin",
    HOME / ".npm-global" / "bin",
    HOME / ".cargo" / "bin",
    HOME / ".volta" / "bin",
    HOME / ".claude" / "local",
    Path("/usr/local/bin"),
]


def emit(obj: dict) -> None:
    print(json.dumps(obj, ensure_ascii=False), flush=True)


def child_env() -> dict:
    env = os.environ.copy()
    extra = [str(d) for d in EXTRA_BIN_DIRS if d.is_dir()]
    env["PATH"] = os.pathsep.join(extra + [env.get("PATH", "")])
    env.setdefault("NO_COLOR", "1")
    return env


def find_bin(name: str) -> str | None:
    for d in EXTRA_BIN_DIRS:
        p = d / name
        if p.is_file() and os.access(p, os.X_OK):
            return str(p)
    return shutil.which(name, path=child_env()["PATH"])


def run_quiet(cmd: list[str], timeout: float) -> str:
    try:
        proc = subprocess.run(
            cmd, capture_output=True, text=True, timeout=timeout, check=False, env=child_env()
        )
        return proc.stdout
    except Exception:
        return ""


# ---------------------------------------------------------------------------
# Model listing per provider
# ---------------------------------------------------------------------------

def models_agy(bin_path: str) -> list[dict]:
    models = []
    for line in run_quiet([bin_path, "models"], 10).splitlines():
        if "\t" in line:
            mid, label = (s.strip() for s in line.split("\t", 1))
            if mid:
                models.append({"id": mid, "name": label or mid})
    return models or [{"id": "", "name": "Padrão (Antigravity)"}]


def models_claude(_bin: str) -> list[dict]:
    return [
        {"id": "", "name": "Padrão (Claude Code)"},
        {"id": "opus", "name": "Claude Opus"},
        {"id": "sonnet", "name": "Claude Sonnet"},
        {"id": "haiku", "name": "Claude Haiku"},
    ]


def models_codex(_bin: str) -> list[dict]:
    return [{"id": "", "name": "Padrão (config do Codex)"}]


def models_gemini(_bin: str) -> list[dict]:
    return [{"id": "", "name": "Padrão (Gemini CLI)"}]


def models_opencode(bin_path: str) -> list[dict]:
    models = [{"id": "", "name": "Padrão (OpenCode)"}]
    for line in run_quiet([bin_path, "models"], 10).splitlines():
        mid = line.strip()
        if mid and "/" in mid and " " not in mid:
            models.append({"id": mid, "name": mid})
    return models


def ollama_api_models() -> list[dict] | None:
    try:
        with urllib.request.urlopen(OLLAMA_URL + "/api/tags", timeout=2) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except Exception:
        return None
    return [{"id": m["name"], "name": m["name"]} for m in data.get("models", []) if m.get("name")]


def models_ollama(bin_path: str | None) -> list[dict]:
    api = ollama_api_models()
    if api is not None:
        return api
    models = []
    if bin_path:
        for line in run_quiet([bin_path, "list"], 4).splitlines()[1:]:
            parts = line.split()
            if parts:
                models.append({"id": parts[0], "name": parts[0]})
    return models


# id, display name, binary, icon (Nerd Font), Theme color, subtitle, supports sessions
PROVIDERS = [
    {"id": "claude", "name": "Claude", "bin": "claude", "icon": "\U000F09D1", "color": "yellow",
     "subtitle": "Claude Code · sua assinatura/API", "sessions": True, "models": models_claude},
    {"id": "codex", "name": "Codex", "bin": "codex", "icon": "\U000F0169", "color": "green",
     "subtitle": "OpenAI Codex CLI", "sessions": False, "models": models_codex},
    {"id": "gemini", "name": "Gemini", "bin": "gemini", "icon": "\U000F0674", "color": "blue",
     "subtitle": "Gemini CLI", "sessions": False, "models": models_gemini},
    {"id": "agy", "name": "Antigravity", "bin": "agy", "icon": "\U000F06A9", "color": "blue",
     "subtitle": "Streaming direto pelo agy · sem API key", "sessions": True, "models": models_agy},
    {"id": "opencode", "name": "OpenCode", "bin": "opencode", "icon": "\U000F018D", "color": "purple",
     "subtitle": "OpenCode CLI · vários provedores", "sessions": True, "models": models_opencode},
    {"id": "ollama", "name": "Ollama", "bin": "ollama", "icon": "\U000F0CC6", "color": "cyan",
     "subtitle": "Streaming local via localhost:11434", "sessions": False, "models": models_ollama},
]
PROVIDER_BY_ID = {p["id"]: p for p in PROVIDERS}


def detect(p: dict) -> dict | None:
    bin_path = find_bin(p["bin"])
    if p["id"] == "ollama":
        # Ollama may run as a service/container without the CLI on PATH
        if not bin_path and ollama_api_models() is None:
            return None
    elif not bin_path:
        return None
    return {
        "id": p["id"],
        "name": p["name"],
        "icon": p["icon"],
        "color": p["color"],
        "subtitle": p["subtitle"],
        "sessions": p["sessions"],
        "models": p["models"](bin_path),
    }


def list_providers() -> dict:
    with ThreadPoolExecutor(max_workers=len(PROVIDERS)) as pool:
        found = list(pool.map(detect, PROVIDERS))
    return {"providers": [p for p in found if p]}


# ---------------------------------------------------------------------------
# Streaming
# ---------------------------------------------------------------------------

def load_history(history_json: str) -> list[dict]:
    try:
        hist = json.loads(history_json) if history_json else []
    except Exception:
        return []
    if not isinstance(hist, list):
        return []
    return [
        {"role": m.get("role"), "text": (m.get("text") or "").strip()}
        for m in hist
        if isinstance(m, dict) and m.get("role") in ("user", "assistant") and (m.get("text") or "").strip()
    ]


def prompt_with_context(prompt: str, history: list[dict]) -> str:
    """CLIs take a single prompt: prepend earlier turns they have not seen."""
    if not history:
        return prompt
    lines = [
        ("Usuário: " if m["role"] == "user" else "Assistente: ") + m["text"]
        for m in history[-12:]
    ]
    return (
        "Contexto anterior desta conversa:\n"
        + "\n".join(lines)
        + "\n\nNova mensagem do usuário (responda diretamente dando continuidade):\n"
        + prompt
    )


class StreamState:
    def __init__(self, session: str):
        self.session = session
        self.streamed = False
        self.final_text = ""
        self.duration = 0.0
        self.error = ""

    def set_session(self, sid: str) -> None:
        if sid and sid != self.session:
            self.session = sid
            emit({"type": "init", "conversation_id": sid})

    def delta(self, text: str) -> None:
        if text:
            self.streamed = True
            emit({"type": "delta", "text": text})


def parse_agy(ev: dict, st: StreamState) -> None:
    kind = ev.get("event", "")
    if kind == "init":
        st.set_session(ev.get("conversation_id") or "")
        emit({"type": "status", "text": "Pensando..."})
    elif kind == "step_update":
        su = ev.get("step_update") or {}
        if not st.session:
            st.set_session(su.get("conversation_id") or "")
        step_type = su.get("step_type", "")
        if su.get("thinking_delta") and not st.streamed:
            emit({"type": "status", "text": "Raciocinando..."})
        if su.get("text_delta"):
            st.delta(su["text_delta"])
        elif step_type and step_type not in ("user_input", "agent_response"):
            emit({"type": "status", "text": "Executando: " + step_type})
    elif kind == "result":
        res = ev.get("result") or {}
        st.set_session(res.get("conversation_id") or "")
        st.final_text = str(res.get("response", "") or "")
        st.duration = float(res.get("duration_seconds", 0.0) or 0.0)
        if res.get("status") not in (None, "", "SUCCESS"):
            st.error = str(res.get("error") or res.get("status"))


def parse_claude(ev: dict, st: StreamState) -> None:
    kind = ev.get("type")
    if kind == "system" and ev.get("subtype") == "init":
        st.set_session(ev.get("session_id") or "")
        emit({"type": "status", "text": "Pensando..."})
    elif kind == "stream_event":
        inner = ev.get("event") or {}
        if inner.get("type") == "content_block_start":
            block = inner.get("content_block") or {}
            if block.get("type") == "thinking" and not st.streamed:
                emit({"type": "status", "text": "Raciocinando..."})
            elif block.get("type") == "tool_use":
                emit({"type": "status", "text": "Executando: " + str(block.get("name", "ferramenta"))})
        elif inner.get("type") == "content_block_delta":
            delta = inner.get("delta") or {}
            if delta.get("type") == "text_delta":
                st.delta(delta.get("text") or "")
    elif kind == "result":
        st.set_session(ev.get("session_id") or "")
        st.final_text = str(ev.get("result") or "")
        st.duration = float(ev.get("duration_ms") or 0) / 1000.0
        if ev.get("is_error"):
            st.error = st.final_text or str(ev.get("subtype") or "Erro no Claude Code")


def parse_codex(ev: dict, st: StreamState) -> None:
    kind = ev.get("type", "")
    if kind == "thread.started":
        emit({"type": "status", "text": "Pensando..."})
    elif kind in ("item.started", "item.updated", "item.completed"):
        item = ev.get("item") or {}
        itype = item.get("type") or item.get("item_type") or ""
        if itype == "reasoning" and not st.streamed:
            emit({"type": "status", "text": "Raciocinando..."})
        elif itype == "command_execution" and kind == "item.started":
            emit({"type": "status", "text": "Executando: " + str(item.get("command", ""))[:60]})
        elif itype in ("agent_message", "assistant_message") and kind == "item.completed":
            text = item.get("text") or ""
            if text:
                st.delta(("\n\n" if st.streamed else "") + text)
    elif kind in ("turn.failed", "error"):
        err = ev.get("error") or {}
        st.error = (err.get("message") if isinstance(err, dict) else str(err)) or ev.get("message") or "Erro no Codex"


def parse_gemini(ev: dict, st: StreamState) -> None:
    kind = ev.get("type", "")
    if kind == "init":
        emit({"type": "status", "text": "Pensando..."})
    elif kind == "message" and ev.get("role") == "assistant":
        st.delta(ev.get("content") or "")
    elif kind == "tool_use":
        emit({"type": "status", "text": "Executando: " + str(ev.get("tool_name", "ferramenta"))})
    elif kind == "result":
        stats = ev.get("stats") or {}
        st.duration = float(stats.get("duration_ms") or 0) / 1000.0
        if ev.get("status") not in (None, "", "success"):
            err = ev.get("error") or {}
            st.error = (err.get("message") if isinstance(err, dict) else str(err)) or "Erro no Gemini CLI"
    elif kind == "error":
        st.error = str(ev.get("message") or "Erro no Gemini CLI")


def parse_opencode(ev: dict, st: StreamState) -> None:
    st.set_session(ev.get("sessionID") or "")
    kind = ev.get("type", "")
    part = ev.get("part") or {}
    if kind == "step_start" and not st.streamed:
        emit({"type": "status", "text": "Pensando..."})
    elif kind == "text":
        text = part.get("text") or ""
        if text:
            st.delta(("\n\n" if st.streamed else "") + text)
    elif kind == "tool_use":
        emit({"type": "status", "text": "Executando: " + str(part.get("tool", "ferramenta"))})
    elif kind == "error":
        err = ev.get("error") or {}
        msg = str(err)
        if isinstance(err, dict):
            data = err.get("data")
            msg = (data.get("message") if isinstance(data, dict) else "") or err.get("name") or ""
        st.error = msg or "Erro no OpenCode"


def build_command(provider: str, bin_path: str, model: str, session: str, prompt: str) -> list[str]:
    if provider == "agy":
        cmd = [bin_path, "-p", prompt, "--output-format", "stream-json", "--sandbox"]
        if model:
            cmd += ["--model", model]
        if session:
            cmd += ["--conversation", session]
        return cmd
    if provider == "claude":
        # Pure chat: no tools, so it never edits files or runs commands from the sidebar
        cmd = [bin_path, "-p", prompt, "--output-format", "stream-json", "--verbose",
               "--include-partial-messages", "--tools", ""]
        if model:
            cmd += ["--model", model]
        if session:
            cmd += ["--resume", session]
        return cmd
    if provider == "codex":
        cmd = [bin_path, "exec", "--json", "--skip-git-repo-check", "--sandbox", "read-only"]
        if model:
            cmd += ["-m", model]
        return cmd + [prompt]
    if provider == "gemini":
        cmd = [bin_path, "-p", prompt, "--output-format", "stream-json"]
        if model:
            cmd += ["-m", model]
        return cmd
    if provider == "opencode":
        cmd = [bin_path, "run", "--format", "json"]
        if model:
            cmd += ["-m", model]
        cmd += ["-s", session] if session else ["--archived", "--title", "Quickshell chat"]
        return cmd + [prompt]
    raise ValueError(provider)


PARSERS = {
    "agy": parse_agy,
    "claude": parse_claude,
    "codex": parse_codex,
    "gemini": parse_gemini,
    "opencode": parse_opencode,
}


def stream_cli(provider: str, prompt: str, model: str, session: str, history_json: str) -> None:
    meta = PROVIDER_BY_ID[provider]
    bin_path = find_bin(meta["bin"])
    if not bin_path:
        emit({"type": "error", "error": f"Binário '{meta['bin']}' não encontrado."})
        return

    # Session-capable CLIs already remember earlier turns; `history` then only
    # holds turns answered by another provider since the last sync.
    effective_prompt = prompt_with_context(prompt, load_history(history_json))
    cmd = build_command(provider, bin_path, model, session, effective_prompt)
    parse = PARSERS[provider]
    st = StreamState(session if meta["sessions"] else "")

    start_ts = time.monotonic()
    emit({"type": "status", "text": "Conectando..."})
    try:
        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            bufsize=1,
            cwd=str(HOME),
            env=child_env(),
        )
    except Exception as exc:
        emit({"type": "error", "error": str(exc)})
        return

    assert proc.stdout is not None
    for raw_line in proc.stdout:
        line = raw_line.strip()
        if not line.startswith("{"):
            continue
        try:
            ev = json.loads(line)
        except Exception:
            continue
        if isinstance(ev, dict):
            parse(ev, st)
        if st.error:
            proc.kill()
            break

    stderr_out = proc.stderr.read().strip() if proc.stderr else ""
    rc = proc.wait()

    if st.error:
        emit({"type": "error", "error": st.error[:360]})
        return
    if not st.streamed and not st.final_text and rc != 0:
        emit({"type": "error", "error": (stderr_out or f"{meta['bin']} retornou código {rc}")[-360:]})
        return

    emit({
        "type": "done",
        "conversation_id": st.session,
        "duration": round(st.duration or (time.monotonic() - start_ts), 1),
        "final_text": st.final_text.strip() if not st.streamed else "",
    })


def stream_ollama(prompt: str, model: str, history_json: str) -> None:
    if not model:
        emit({"type": "error", "error": "Nenhum modelo selecionado no Ollama. Baixe um com: ollama pull gpt-oss"})
        return

    messages = [{"role": m["role"], "content": m["text"]} for m in load_history(history_json)[-12:]]
    messages.append({"role": "user", "content": prompt})

    body = json.dumps({"model": model, "messages": messages, "stream": True}).encode("utf-8")
    req = urllib.request.Request(
        OLLAMA_URL + "/api/chat",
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

                if thinking and not content and not in_thinking:
                    in_thinking = True
                    emit({"type": "status", "text": "Raciocinando..."})
                if content:
                    streamed_any = True
                    emit({"type": "delta", "text": content})

                if ev.get("done"):
                    emit({
                        "type": "done",
                        "conversation_id": "",
                        "duration": round(time.monotonic() - start_ts, 1),
                        "final_text": "" if streamed_any else "(sem resposta)",
                    })
                    return
    except urllib.error.URLError:
        emit({"type": "error", "error": "Ollama não está rodando em localhost:11434. Inicie com: ollama serve"})
    except Exception as exc:
        emit({"type": "error", "error": str(exc)})


def main() -> int:
    if len(sys.argv) < 2:
        emit({"type": "error", "error": "Missing subcommand"})
        return 1

    action = sys.argv[1]
    if action == "models":
        emit(list_providers())
        return 0

    if action == "send":
        provider = sys.argv[2] if len(sys.argv) > 2 else ""
        model = sys.argv[3] if len(sys.argv) > 3 else ""
        session = sys.argv[4] if len(sys.argv) > 4 else ""
        history_json = sys.argv[5] if len(sys.argv) > 5 else "[]"
        prompt = sys.argv[6] if len(sys.argv) > 6 else ""

        if not prompt.strip():
            emit({"type": "error", "error": "Prompt vazio"})
        elif provider == "ollama":
            stream_ollama(prompt, model, history_json)
        elif provider in PARSERS:
            stream_cli(provider, prompt, model, session, history_json)
        else:
            emit({"type": "error", "error": f"Provedor desconhecido: {provider}"})
        return 0

    emit({"type": "error", "error": f"Unknown subcommand: {action}"})
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
