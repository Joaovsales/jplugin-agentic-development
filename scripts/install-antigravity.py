#!/usr/bin/env python3
"""Build and install a relocatable native Antigravity bundle from jplugin's canonical runtime."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import sys
import tempfile
from typing import Any

VALIDATOR_TIMEOUT_SECONDS = 30
RECORD_NAME = ".jplugin-install.json"
RECORD_SCHEMA = "jplugin-antigravity/1"


class InstallError(Exception):
    """An expected packaging or validation failure with an operator-facing message."""


def parser() -> argparse.ArgumentParser:
    result = argparse.ArgumentParser(description=__doc__)
    result.add_argument("--package", metavar="NEW_DIRECTORY")
    result.add_argument("--workspace", metavar="REPOSITORY")
    result.add_argument("--preview", action="store_true")
    return result


def project_manifest(repo: Path) -> dict[str, Any]:
    try:
        manifest = json.loads((repo / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise InstallError(f"cannot read canonical plugin manifest: {exc}") from exc
    if not isinstance(manifest, dict) or manifest.get("name") != "jplugin" or not isinstance(manifest.get("version"), str):
        raise InstallError("canonical plugin manifest must name jplugin and carry a string version")
    manifest.pop("skills", None)
    return manifest


def payload_paths(repo: Path) -> dict[str, Path | bytes]:
    """Map bundle-relative files to canonical source files or projected bytes."""
    payload: dict[str, Path | bytes] = {}
    for name in ("skills", "references", "hooks", "git-hooks"):
        source = repo / ".agents" / name
        if not source.is_dir():
            raise InstallError(f"canonical runtime directory is missing: .agents/{name}")
        for path in source.rglob("*"):
            if path.is_symlink():
                raise InstallError(f"canonical runtime contains a symlink: {path.relative_to(repo).as_posix()}")
            if path.is_file():
                payload[(Path(name) / path.relative_to(source)).as_posix()] = path
    pin = repo / ".agents" / "graphify.pin"
    if not pin.is_file() or pin.is_symlink():
        raise InstallError("canonical .agents/graphify.pin is missing or unsafe")
    payload["graphify.pin"] = pin
    payload["hooks/graphify.pin"] = pin
    for relative, source in (("hooks/antigravity.py", repo / "antigravity/antigravity.py"),
                             ("hooks.json", repo / "antigravity/hooks.json")):
        if not source.is_file():
            raise InstallError(f"native source is missing: {source.relative_to(repo).as_posix()}")
        payload[relative] = source
    projected = json.dumps(project_manifest(repo), indent=2, ensure_ascii=False) + "\n"
    payload["plugin.json"] = projected.encode("utf-8")
    return payload


def expected_record(repo: Path) -> dict[str, Any]:
    files: dict[str, str] = {}
    for relative, source in payload_paths(repo).items():
        content = source if isinstance(source, bytes) else source.read_bytes()
        files[relative] = hashlib.sha256(content).hexdigest()
    manifest = project_manifest(repo)
    return {"schema": RECORD_SCHEMA, "plugin": "jplugin", "version": manifest["version"], "files": files}


def write_stage(repo: Path, root: Path) -> dict[str, Any]:
    expected = expected_record(repo)
    for relative, source in payload_paths(repo).items():
        destination = root / PurePosixPath(relative)
        destination.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(source, bytes):
            destination.write_bytes(source)
        else:
            shutil.copy2(source, destination)
    record = expected_record_from_payload(root)
    if record != expected:
        raise InstallError("staged package did not match its canonical source snapshot")
    (root / RECORD_NAME).write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    validate(root)
    return record


def expected_record_from_payload(root: Path) -> dict[str, Any]:
    manifest = json.loads((root / "plugin.json").read_text(encoding="utf-8"))
    files: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink():
            raise InstallError(f"package contains a symlink: {path.relative_to(root).as_posix()}")
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            if relative == RECORD_NAME:
                continue
            validate_relative_path(relative)
            files[relative] = hashlib.sha256(path.read_bytes()).hexdigest()
    return {"schema": RECORD_SCHEMA, "plugin": "jplugin", "version": manifest.get("version"), "files": files}


def validate_relative_path(value: str) -> None:
    parts = value.split("/")
    if (not value or value.startswith("/") or "\\" in value
            or any(part in {"", ".", ".."} for part in parts)):
        raise InstallError(f"unsafe ownership path: {value!r}")


def read_owned_record(root: Path, *, verify_files: bool) -> dict[str, Any]:
    if root.is_symlink() or not root.is_dir():
        raise InstallError(f"target is not an owned real directory: {root}")
    record_path = root / RECORD_NAME
    try:
        record = json.loads(record_path.read_text(encoding="utf-8"))
        manifest = json.loads((root / "plugin.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise InstallError(f"target is unowned or has malformed metadata: {root}") from exc
    if (not isinstance(record, dict) or set(record) != {"schema", "plugin", "version", "files"}
            or record.get("schema") != RECORD_SCHEMA or record.get("plugin") != "jplugin"
            or not isinstance(record.get("version"), str)
            or not isinstance(record.get("files"), dict)
            or not isinstance(manifest, dict) or manifest.get("name") != "jplugin"
            or manifest.get("version") != record.get("version")):
        raise InstallError(f"target has an unknown or invalid ownership record: {root}")
    for relative, digest in record["files"].items():
        if not isinstance(relative, str):
            raise InstallError(f"target ownership record has a non-string file path: {root}")
        validate_relative_path(relative)
        if not isinstance(digest, str) or len(digest) != 64 or any(ch not in "0123456789abcdef" for ch in digest):
            raise InstallError(f"target ownership record has an invalid hash for {relative}")
    if verify_files:
        actual = expected_record_from_payload(root)
        if actual != record:
            raise InstallError(f"owned snapshot has added, missing, symlinked or edited files: {root}")
    return record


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


def workspace_root(raw: str) -> Path:
    supplied = Path(raw).expanduser()
    if not supplied.is_dir() or supplied.is_symlink():
        raise InstallError(f"workspace must be an existing real Git worktree root: {supplied}")
    supplied = supplied.resolve()
    try:
        result = subprocess.run(["git", "-C", str(supplied), "rev-parse", "--show-toplevel"],
                                capture_output=True, text=True, timeout=5, check=False)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise InstallError(f"cannot resolve workspace Git root: {exc}") from exc
    if result.returncode != 0:
        raise InstallError(f"workspace is not a Git worktree root: {supplied}")
    root = Path(result.stdout.strip()).resolve()
    if root != supplied:
        raise InstallError(f"workspace argument must be the Git worktree root, not a nested directory: {supplied}")
    return root


def inventory() -> list[dict[str, Any]]:
    agy = shutil.which("agy")
    if not agy:
        raise InstallError("agy is required for scoped installation; install Antigravity CLI and retry")
    try:
        result = subprocess.run([agy, "plugin", "list", "--json"], capture_output=True, text=True,
                                timeout=VALIDATOR_TIMEOUT_SECONDS, check=False)
    except subprocess.TimeoutExpired as exc:
        raise InstallError("agy plugin list timed out after 30s") from exc
    except OSError as exc:
        raise InstallError(f"cannot start agy plugin list: {exc}") from exc
    if result.returncode != 0:
        raise InstallError(f"agy plugin list failed: {result.stderr.strip() or f'exit {result.returncode}'}")
    try:
        entries = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise InstallError("agy plugin list returned malformed JSON") from exc
    if not isinstance(entries, list) or any(
            not isinstance(item, dict) or not isinstance(item.get("name"), str)
            or not isinstance(item.get("path"), str) or not isinstance(item.get("enabled"), bool)
            for item in entries):
        raise InstallError("agy plugin list JSON must be an array of entries with string name/path and boolean enabled")
    return entries


def owned_path(path: Path) -> bool:
    try:
        read_owned_record(path, verify_files=True)
    except (InstallError, OSError):
        return False
    return True


def warn_unmanaged(entries: list[dict[str, Any]], target: Path) -> None:
    for entry in entries:
        if entry["name"] != "jplugin":
            continue
        other = Path(entry["path"]).expanduser()
        if other.resolve(strict=False) == target.resolve(strict=False) or owned_path(other):
            continue
        print(f"possible Claude-import or unmanaged jplugin at {entry['path']}; inspect agy plugin list and disable the unwanted copy before use", file=sys.stderr)


def scoped_target(repo: Path, workspace: str | None) -> Path:
    if workspace is not None:
        return workspace_root(workspace) / ".agents" / "plugins" / "jplugin"
    return Path.home() / ".gemini" / "config" / "plugins" / "jplugin"


def preview(repo: Path, target: Path) -> int:
    backup = target.parent / f".{target.name}.jplugin-backup"
    if backup.exists() or backup.is_symlink():
        raise InstallError(f"recovery backup exists: {backup}; preserve the target if present and restore the backup by rename before retrying")
    if target.exists() or target.is_symlink():
        current = read_owned_record(target, verify_files=True)
        status = "unchanged" if current == expected_record(repo) else "update"
    else:
        status = "create"
    print(f"preview: {status} {target}")
    if shutil.which("agy"):
        warn_unmanaged(inventory(), target)
    else:
        print("preview: agy unavailable; native validation and inventory not checked", file=sys.stderr)
    if not shutil.which("bash"):
        print("preview: bash unavailable; actual installation would fail", file=sys.stderr)
    return 0


def install_scoped(repo: Path, target: Path) -> None:
    if not shutil.which("bash"):
        raise InstallError("bash is required for scoped installation")
    entries = inventory()
    warn_unmanaged(entries, target)
    parent = target.parent
    backup = parent / f".{target.name}.jplugin-backup"
    if backup.exists() or backup.is_symlink():
        raise InstallError(f"recovery backup exists: {backup}; preserve the target if present and restore the backup by rename before retrying")
    if target.is_symlink():
        raise InstallError(f"refusing symlink target: {target}")
    old_record = None
    if target.exists():
        old_record = read_owned_record(target, verify_files=True)
    expected = expected_record(repo)
    if old_record == expected:
        print(f"unchanged: {target}")
        return
    parent.mkdir(parents=True, exist_ok=True)
    stage = Path(tempfile.mkdtemp(prefix=f".{target.name}.jplugin-stage-", dir=parent))
    moved_old = False
    try:
        staged = write_stage(repo, stage)
        if old_record is not None and old_record == staged:
            shutil.rmtree(stage)
            print(f"unchanged: {target}")
            return
        if old_record is not None:
            os.rename(target, backup)
            moved_old = True
        try:
            os.rename(stage, target)
        except OSError as exc:
            if moved_old:
                try:
                    os.rename(backup, target)
                    moved_old = False
                except OSError as restore_error:
                    raise InstallError(f"promotion failed ({exc}); restore failed ({restore_error}); target {target} and backup {backup} remain") from exc
            raise InstallError(f"promotion failed: {exc}") from exc
        if moved_old:
            try:
                shutil.rmtree(backup)
            except OSError as exc:
                raise InstallError(f"installed new snapshot at {target}, but could not remove recovery backup {backup}: {exc}") from exc
            moved_old = False
    except Exception:
        if stage.exists():
            shutil.rmtree(stage)
        raise
    print(f"installed: {target}")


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
    if not shutil.which("agy"):
        raise InstallError("agy is required for package validation; install Antigravity CLI and retry")
    stage = Path(tempfile.mkdtemp(prefix=f".{target.name}.jplugin-stage-", dir=parent))
    try:
        write_stage(Path(__file__).resolve().parent.parent, stage)
        if target.exists() or target.is_symlink():
            raise InstallError(f"package destination appeared during validation: {target}")
        os.rename(stage, target)
        return target
    except Exception:
        if stage.exists():
            shutil.rmtree(stage)
        raise


def preview_package(requested: str) -> int:
    target = Path(requested).expanduser()
    if not target.is_absolute():
        target = Path.cwd() / target
    if target.parent.is_symlink() or not target.parent.is_dir():
        raise InstallError(f"package parent must be an existing real directory: {target.parent}")
    if target.exists() or target.is_symlink():
        raise InstallError(f"package destination already exists: {target}")
    print(f"preview: create {target}")
    if not shutil.which("agy"):
        print("preview: agy unavailable; package will not be validated", file=sys.stderr)
    if not shutil.which("bash"):
        print("preview: bash unavailable; actual package creation would fail", file=sys.stderr)
    return 0


def main(argv: list[str] | None = None) -> int:
    args = parser().parse_args(argv)
    if args.package is not None and args.workspace is not None:
        parser().error("--package and --workspace cannot be combined")
    repo = Path(__file__).resolve().parent.parent
    try:
        if args.package is not None:
            if args.preview:
                return preview_package(args.package)
            target = package(repo, args.package)
            print(f"Antigravity package created: {target}")
        else:
            target = scoped_target(repo, args.workspace)
            if args.preview:
                return preview(repo, target)
            install_scoped(repo, target)
    except (InstallError, OSError) as exc:
        print(f"install-antigravity: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
