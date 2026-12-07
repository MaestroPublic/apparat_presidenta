"""Verified write-once archive artifacts on an existing shared OMV volume."""

import hashlib
import json
import os
import re
import tempfile
from pathlib import Path
from uuid import UUID

from .adapter_errors import AdapterConfigurationError, AdapterError

_SAFE_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,95}\Z")


def _encode(value):
    if isinstance(value, bytes):
        return value
    if isinstance(value, str):
        return value.encode("utf-8")
    return json.dumps(value, sort_keys=True, ensure_ascii=False, allow_nan=False,
                      separators=(",", ":")).encode("utf-8")


def _checksum(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def _sync_directory(path):
    if os.name == "posix":
        directory = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(directory)
        finally:
            os.close(directory)


def _put(root, relative, content, expected):
    target = root / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    if not target.resolve().is_relative_to(root):
        raise AdapterError("Archive path resolves outside the archive volume")
    if target.exists():
        if _checksum(target) != expected:
            raise AdapterError("Existing archive content failed checksum verification")
        return
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=target.parent, prefix=".pending-", delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        if _checksum(temporary) != expected:
            raise AdapterError("Temporary archive content failed checksum verification")
        # The target name includes its checksum, so concurrent writers use identical bytes.
        os.replace(temporary, target)
        if _checksum(target) != expected:
            raise AdapterError("Saved archive content failed checksum verification")
        for directory in target.parents:
            if not directory.is_relative_to(root):
                break
            _sync_directory(directory)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def write_archive(root, run_id, artifacts):
    if not root:
        raise AdapterConfigurationError("PA_ARCHIVE_ROOT is missing")
    root = Path(root).resolve()
    if not root.is_dir():
        raise AdapterConfigurationError("Archive volume root is unavailable")
    try:
        run_path = Path(str(UUID(str(run_id))))
        if not isinstance(artifacts, dict) or not artifacts:
            raise ValueError("Archive artifacts must be a nonempty mapping")
        files = {}
        for name, value in sorted(artifacts.items()):
            if not isinstance(name, str) or not _SAFE_NAME.fullmatch(name):
                raise ValueError("Archive artifact name is invalid")
            content = _encode(value)
            expected = hashlib.sha256(content).hexdigest()
            relative = run_path / "artifacts" / expected / name
            _put(root, relative, content, expected)
            files[name] = {"path": relative.as_posix(), "sha256": expected, "size": len(content)}
        manifest = {"run_id": str(run_path), "artifacts": files}
        content = _encode(manifest)
        expected = hashlib.sha256(content).hexdigest()
        relative = run_path / "manifests" / f"{expected}.json"
        _put(root, relative, content, expected)
        return {**manifest, "manifest": {"path": relative.as_posix(), "sha256": expected,
                                         "size": len(content)}}
    except (OSError, ValueError, TypeError):
        raise AdapterError("Archive write or verification failed") from None
