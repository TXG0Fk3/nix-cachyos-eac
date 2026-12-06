#!/usr/bin/env python3
"""Update version.json with the latest CachyOS EAC artifacts and Epic EOS service."""

from __future__ import annotations

import base64
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path

V3_DB_URL = "https://cdn77.cachyos.org/repo/x86_64_v3/cachyos-v3/cachyos-v3.db"
V3_MIRRORS = [
    "https://cdn77.cachyos.org/repo/x86_64_v3/cachyos-v3",
    "https://mirror.cachyos.org/repo/x86_64_v3/cachyos-v3",
]

X64_DB_URL = "https://cdn77.cachyos.org/repo/x86_64/cachyos/cachyos.db"
X64_MIRRORS = [
    "https://cdn77.cachyos.org/repo/x86_64/cachyos",
    "https://mirror.cachyos.org/repo/x86_64/cachyos",
]

V3_PACKAGES = [
    "linux-cachyos-eac",
    "linux-cachyos-eac-headers",
]

X64_PACKAGES = [
    "cachyos-eac-signing-key",
    "systemd-boot-cachyos-signed",
]

EAC_SERVICE_URL = (
    "https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup"
)
USER_AGENT = "nix-cachyos-eac-updater/1.0 (+https://github.com/TXG0Fk3/nix-cachyos-eac)"


def download(url: str) -> bytes:
    """Download URL bytes with an explicit timeout and user-agent."""
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def sha256_sri_from_hex(hex_digest: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode("ascii")


def sha256_sri_from_bytes(data: bytes) -> str:
    digest = hashlib.sha256(data).digest()
    return "sha256-" + base64.b64encode(digest).decode("ascii")


def parse_desc(text: str) -> dict[str, list[str]]:
    fields: dict[str, list[str]] = {}
    key: str | None = None
    for line in text.splitlines():
        if line.startswith("%") and line.endswith("%"):
            key = line.strip("%")
            fields[key] = []
        elif not line:
            key = None
        elif key is not None:
            fields[key].append(line)
    return fields


def read_repo_db(db_bytes: bytes) -> dict[str, dict[str, str]]:
    """Decompress a pacman .db (.tar.zst) and index package metadata by name."""
    proc = subprocess.run(
        ["zstd", "-dc"],
        input=db_bytes,
        capture_output=True,
        check=True,
    )
    packages: dict[str, dict[str, str]] = {}
    with tarfile.open(fileobj=io.BytesIO(proc.stdout)) as tar:
        for member in tar.getmembers():
            if not member.name.endswith("/desc"):
                continue
            extracted = tar.extractfile(member)
            if extracted is None:
                continue
            fields = parse_desc(extracted.read().decode("utf-8"))
            name = fields["NAME"][0]
            packages[name] = {
                "version": fields["VERSION"][0],
                "filename": fields["FILENAME"][0],
                "sha256": fields["SHA256SUM"][0],
            }
    return packages


def extract_cachyos_entries(
    db_url: str,
    mirrors: list[str],
    wanted: list[str],
) -> dict[str, dict[str, object]]:
    packages = read_repo_db(download(db_url))
    out: dict[str, dict[str, object]] = {}
    for pkg in wanted:
        if pkg not in packages:
            raise RuntimeError(f"Package '{pkg}' missing from {db_url}")
        info = packages[pkg]
        out[pkg] = {
            "version": info["version"],
            "hash": sha256_sri_from_hex(info["sha256"]),
            "urls": [f"{base}/{info['filename']}" for base in mirrors],
        }
    return out


def fetch_eac_service() -> dict[str, object]:
    """Download Epic's service installer and extract its version from .note.eac.version."""
    data = download(EAC_SERVICE_URL)
    sri_hash = sha256_sri_from_bytes(data)

    with tempfile.NamedTemporaryFile(prefix="eac-setup-", delete=False) as tmp:
        tmp.write(data)
        tmp_path = Path(tmp.name)

    try:
        proc = subprocess.run(
            ["readelf", "-p", ".note.eac.version", str(tmp_path)],
            capture_output=True,
            text=True,
            check=True,
        )
    finally:
        tmp_path.unlink(missing_ok=True)

    # readelf outputs lines like: "[    10]  0.1.7"
    version_match = re.search(r"\]\s+(\d+(?:\.\d+)+)\s*$", proc.stdout, re.MULTILINE)
    if not version_match:
        raise RuntimeError(
            f"Could not parse version from .note.eac.version output:\n{proc.stdout}"
        )

    return {
        "version": version_match.group(1),
        "hash": sri_hash,
        "urls": [EAC_SERVICE_URL],
    }


def find_repo_root() -> Path:
    """Locate the repository root containing flake.nix."""
    for candidate in (Path.cwd(), *Path.cwd().parents):
        if (candidate / "flake.nix").is_file() and (candidate / "packages").is_dir():
            return candidate
    fallback = Path(__file__).resolve().parent.parent
    if (fallback / "flake.nix").is_file():
        return fallback
    raise RuntimeError("Could not locate repository root containing flake.nix")


def write_json_atomic(path: Path, payload: dict[str, object]) -> None:
    content = json.dumps(payload, indent=2, sort_keys=True) + "\n"
    with tempfile.NamedTemporaryFile(
        mode="w",
        encoding="utf-8",
        dir=path.parent,
        prefix=".version.",
        suffix=".tmp",
        delete=False,
    ) as tmp:
        tmp.write(content)
        tmp_path = Path(tmp.name)
    os.replace(tmp_path, path)


def set_github_output(name: str, value: str) -> None:
    gh_output = os.environ.get("GITHUB_OUTPUT")
    if not gh_output:
        return
    with open(gh_output, "a", encoding="utf-8") as fh:
        fh.write(f"{name}={value}\n")


def main() -> int:
    root = find_repo_root()
    version_file = root / "version.json"

    old_data: dict[str, dict[str, object]] = {}
    if version_file.is_file():
        old_data = json.loads(version_file.read_text(encoding="utf-8"))

    new_data: dict[str, dict[str, object]] = {}
    new_data.update(extract_cachyos_entries(V3_DB_URL, V3_MIRRORS, V3_PACKAGES))
    new_data.update(extract_cachyos_entries(X64_DB_URL, X64_MIRRORS, X64_PACKAGES))
    new_data["easyanticheat-eos-service"] = fetch_eac_service()

    changes: list[str] = []
    for name in sorted(new_data):
        old_entry = old_data.get(name, {})
        new_entry = new_data[name]
        old_ver = old_entry.get("version")
        new_ver = new_entry["version"]
        if old_entry != new_entry:
            if old_ver and old_ver != new_ver:
                changes.append(f"{name}: {old_ver} -> {new_ver}")
            elif not old_ver:
                changes.append(f"{name}: {new_ver}")
            else:
                changes.append(f"{name}: hash/url updated ({new_ver})")
        print(f"{name}: {new_ver}")

    if new_data != old_data:
        write_json_atomic(version_file, new_data)
        summary = "; ".join(changes)
        print(f"\nUpdated {version_file}: {summary}")
        set_github_output("changed", "true")
        set_github_output("message", summary)
    else:
        print(f"\nNo changes in {version_file}.")
        set_github_output("changed", "false")
        set_github_output("message", "no changes")

    return 0


if __name__ == "__main__":
    sys.exit(main())
