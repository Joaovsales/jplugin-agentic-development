#!/usr/bin/env python3
"""Build a relocatable native Antigravity bundle from the canonical jplugin runtime."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from typing import Any

VALIDATOR_TIMEOUT_SECONDS = 30


class InstallError(Exception):
    """An expected packaging or validation failure with an operator-facing message."""


def parser() -> argparse.ArgumentParser:
    result = argparse.ArgumentParser(description=__doc__)
    result.add_argument("--package", metavar="NEW_DIRECTORY", required=True)
    return result


def copy_runtime(repo: Path, root: Path) -> None:
    agents = repo / ".agents"
    for name in ("skills", "references", "hooks", "git-hooks"):
        source = agents / name
        destination = root / name
        if not source.is_dir():
            raise InstallError(f"canonical runtime directory is missing: {source}")
        shutil.copytree(source, destination, symlinks=False)
    pin = agents / "graphify.pin"
    if not pin.is_file():
        raise InstallError("canonical .agents/graphify.pin is missing")
    shutil.copyfile(pin, root / "graphify.pin")
    shutil.copyfile(pin, root / "hooks" / "graphify.pin")
    (root / "hooks").mkdir(exist_ok=True)
    shutil.copyfile(repo / "antigravity" / "antigravity.py", root / "hooks" / "antigravity.py")
    shutil.copyfile(repo / "antigravity" / "hooks.json", root / "hooks.json")

    manifest_path = repo / ".claude-plugin" / "plugin.json"
    try:
        manifest: Any = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise InstallError(f"cannot read canonical plugin manifest: {exc}") from exc
    if not isinstance(manifest, dict) or manifest.get("name") != "jplugin" or not isinstance(manifest.get("version"), str):
        raise InstallError("canonical plugin manifest must name jplugin and carry a string version")
    manifest.pop("skills", None)
    (root / "plugin.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def ownership_record(root: Path) -> dict[str, Any]:
    files: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink():
            raise InstallError(f"package contains a symlink: {path.relative_to(root).as_posix()}")
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            if relative.startswith("/") or "\\" in relative or any(part in {"", ".", ".."} for part in relative.split("/")):
                raise InstallError(f"unsafe package path: {relative}")
            files[relative] = hashlib.sha256(path.read_bytes()).hexdigest()
    manifest = json.loads((root / "plugin.json").read_text(encoding="utf-8"))
    return {"schema": "jplugin-antigravity/1", "plugin": "jplugin", "version": manifest["version"], "files": files}


def validate(root: Path) -> None:
    agy = shutil.which("agy")
    if not agy:
        raise InstallError("agy is required for package validation; install Antigravity CLI and retry")
    try:
        result = subprocess.run(
            [agy, "plugin", "validate", str(root), "--strict", "--json"],
            capture_output=True, text=True, timeout=VALIDATOR_TIMEOUT_SECONDS, check=False,
        )
    except subprocess.TimeoutExpired as exc:
        raise InstallError(f"agy plugin validate timed out after {VALIDATOR_TIMEOUT_SECONDS}s") from exc
    except OSError as exc:
        raise InstallError(f"cannot start agy plugin validate: {exc}") from exc
    if result.returncode != 0:
        detail = result.stderr.strip() or f"exit {result.returncode}"
        raise InstallError(f"agy plugin validate failed: {detail}")
    try:
        report = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise InstallError("agy plugin validate returned malformed JSON") from exc
    findings = report.get("findings") if isinstance(report, dict) else None
    if not isinstance(findings, list):
        raise InstallError("agy plugin validate JSON must contain a findings array")
    if any(not isinstance(finding, dict) or not isinstance(finding.get("severity"), str) for finding in findings):
        raise InstallError("agy plugin validate findings must be objects with string severity")
    rejected = [finding for finding in findings if finding["severity"].casefold() in {"error", "warning"}]
    if rejected:
        raise InstallError(f"agy plugin validate reported {len(rejected)} error or warning finding(s)")


def package(repo: Path, requested: str) -> Path:
    target = Path(requested).expanduser()
    if not target.is_absolute():
        target = Path.cwd() / target
    parent = target.parent
    if parent.is_symlink() or not parent.is_dir():
        raise InstallError(f"package parent must be an existing real directory: {parent}")
    if target.exists() or target.is_symlink():
        raise InstallError(f"package destination already exists: {target}")
    if not shutil.which("bash"):
        raise InstallError("bash is required for package creation")

    stage = Path(tempfile.mkdtemp(prefix=f".{target.name}.jplugin-stage-", dir=parent))
    try:
        copy_runtime(repo, stage)
        record = ownership_record(stage)
        (stage / ".jplugin-install.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        validate(stage)
        if target.exists() or target.is_symlink():
            raise InstallError(f"package destination appeared during validation: {target}")
        os.rename(stage, target)
        return target
    except Exception:
        if stage.exists():
            shutil.rmtree(stage)
        raise


def main(argv: list[str] | None = None) -> int:
    args = parser().parse_args(argv)
    repo = Path(__file__).resolve().parent.parent
    try:
        target = package(repo, args.package)
    except (InstallError, OSError) as exc:
        print(f"install-antigravity: {exc}", file=sys.stderr)
        return 1
    print(f"Antigravity package created: {target}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
