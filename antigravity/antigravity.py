#!/usr/bin/env python3
"""Translate Antigravity hook events into the shared jplugin shell hooks."""

from __future__ import annotations

import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
from typing import Any

CHILD_TIMEOUT_SECONDS = 10


def plugin_root() -> Path:
    """Resolve the relocated bundle root, or the source tree during development."""
    here = Path(__file__).resolve().parent
    return here.parent if here.name == "hooks" else here.parent.parent


def select_project(payload: dict[str, Any]) -> Path:
    if "cwd" in payload:
        candidate = payload["cwd"]
        if not isinstance(candidate, str) or not Path(candidate).is_absolute():
            raise ValueError("cwd must be an absolute directory path")
        path = Path(candidate)
        if not path.is_dir():
            raise ValueError("cwd must name an existing directory")
    else:
        candidates = payload.get("workspacePaths")
        if not isinstance(candidates, list) or len(candidates) != 1:
            raise ValueError("cwd is absent and workspacePaths must contain exactly one directory")
        candidate = candidates[0]
        if not isinstance(candidate, str) or not Path(candidate).is_absolute():
            raise ValueError("workspacePaths entries must be absolute directory paths")
        path = Path(candidate)
        if not path.is_dir():
            raise ValueError("workspacePaths entry must name an existing directory")
    path = path.resolve()
    try:
        result = subprocess.run(
            ["git", "-C", str(path), "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=5, check=False,
        )
    except subprocess.TimeoutExpired as exc:
        raise ValueError("Git root lookup timed out") from exc
    except OSError:
        return path
    if result.returncode == 0:
        return Path(result.stdout.strip()).resolve()
    return path


def parse_event(raw: str) -> tuple[str, str, Path]:
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise ValueError("stdin must contain valid JSON") from exc
    if not isinstance(payload, dict):
        raise ValueError("stdin JSON must be an object")
    event = payload.get("hookEventName")
    if not isinstance(event, str) or event not in {"SessionStart", "Stop"}:
        raise ValueError("hookEventName must be SessionStart or Stop")
    conversation_id = payload.get("conversationId")
    if not isinstance(conversation_id, str) or not conversation_id.strip():
        raise ValueError("conversationId must be a nonempty string")
    return event, conversation_id, select_project(payload)



def workspace_owned(project: Path) -> tuple[bool, str | None]:
    bundle = project / ".agents" / "plugins" / "jplugin"
    try:
        record = json.loads((bundle / ".jplugin-install.json").read_text(encoding="utf-8"))
    except FileNotFoundError:
        return False, None
    except (OSError, json.JSONDecodeError) as exc:
        return False, f"invalid ownership record JSON: {exc}"
    try:
        manifest = json.loads((bundle / "plugin.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return False, None
    if (not isinstance(record, dict) or set(record) != {"schema", "plugin", "version", "files"}
            or record.get("schema") != "jplugin-antigravity/1" or record.get("plugin") != "jplugin"
            or not isinstance(record.get("version"), str) or not isinstance(record.get("files"), dict)
            or not isinstance(manifest, dict) or manifest.get("name") != "jplugin"
            or manifest.get("version") != record.get("version")):
        return False, None
    for relative, digest in record["files"].items():
        if (not isinstance(relative, str) or relative.startswith("/") or "\\" in relative or "\x00" in relative
                or any(part in {"", ".", ".."} for part in relative.split("/"))
                or not isinstance(digest, str) or len(digest) != 64
                or any(character not in "0123456789abcdef" for character in digest)):
            return False, None
    return True, None


def run_shared(event: str, conversation_id: str, project: Path) -> str:
    root = plugin_root()
    hook_name = "session-start.sh" if event == "SessionStart" else "session-stop.sh"
    hook = root / "hooks" / hook_name
    owned, record_error = workspace_owned(project)
    if record_error:
        print(f"antigravity hook: ignoring workspace ownership record: {record_error}", file=sys.stderr)
    env = os.environ.copy()
    env.update({
        "JPLUGIN_ROOT": root.as_posix(),
        "JPLUGIN_HARNESS": "antigravity",
        "JPLUGIN_AGY_WORKSPACE_OWNED": "1" if owned else "0",
    })
    input_text = (json.dumps({"source": "startup", "session_id": conversation_id}, separators=(",", ":"))
                  if event == "SessionStart" else "{}")
    try:
        result = subprocess.run(
            [shutil.which("bash") or "bash", str(hook)], input=input_text.encode("utf-8"), cwd=project,
            env=env, capture_output=True, timeout=CHILD_TIMEOUT_SECONDS, check=False,
        )
    except subprocess.TimeoutExpired as exc:
        raise RuntimeError(f"shared {event} hook timed out after {CHILD_TIMEOUT_SECONDS}s") from exc
    except OSError as exc:
        raise RuntimeError(f"cannot start shared {event} hook: {exc}") from exc
    if result.returncode != 0:
        detail = result.stderr.decode("utf-8", errors="replace").strip() or f"exit {result.returncode}"
        raise RuntimeError(f"shared {event} hook failed: {detail}")
    stdout = result.stdout.decode("utf-8", errors="strict")
    stderr = result.stderr.decode("utf-8", errors="strict")
    return stdout if event == "SessionStart" else stdout + stderr


def main() -> int:
    try:
        event, conversation_id, project = parse_event(sys.stdin.buffer.read().decode("utf-8", errors="strict"))
        output = run_shared(event, conversation_id, project)
        if event == "Stop":
            if output.strip():
                sys.stderr.buffer.write(output.rstrip().encode("utf-8") + b"\n")
            result = {"decision": ""}
        else:
            result = {"injectSteps": [{"systemMessage": {"systemMessage": output.rstrip("\r\n")}}]} if output else {"injectSteps": []}
        sys.stdout.buffer.write(json.dumps(result, ensure_ascii=False, separators=(",", ":")).encode("utf-8") + b"\n")
        return 0
    except (ValueError, RuntimeError) as exc:
        sys.stderr.buffer.write(f"antigravity hook: {exc}\n".encode("utf-8", errors="replace"))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
