#!/usr/bin/env python3
"""Refresh modules/home/zekurio/cli/agents/versions.json from upstream manifests.

Reads checksums directly from each upstream's release metadata without
downloading any binary tarballs.

Usage:
  update-versions.py                        # update all agents to latest
  update-versions.py codex claude-code      # update selected agents
  update-versions.py codex=0.178.0-alpha.3  # pin an explicit upstream version
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import re
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Callable

DEFAULT_FILE = Path(__file__).with_name("versions.json")

ANTIGRAVITY_MANIFEST_BASE = (
    "https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests"
)
ANTIGRAVITY_PLATFORMS = {
    "x86_64-linux": "linux_amd64",
    "aarch64-darwin": "darwin_arm64",
}

CLAUDE_BASE = (
    "https://storage.googleapis.com/"
    "claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases"
)
CLAUDE_PLATFORMS = {
    "x86_64-linux": "linux-x64",
    "aarch64-darwin": "darwin-arm64",
}

CODEX_REPO = "openai/codex"
CODEX_ASSETS = {
    "x86_64-linux": "codex-package-x86_64-unknown-linux-musl.tar.gz",
    "aarch64-darwin": "codex-package-aarch64-apple-darwin.tar.gz",
}

OPENCODE_NPM_BASE = "https://registry.npmjs.org/@opencode"
OPENCODE_PLATFORMS = {
    "x86_64-linux": "linux-x64",
    "aarch64-darwin": "darwin-arm64",
}

HASH_HEX_LENGTHS = {
    "sha256": 64,
    "sha512": 128,
}

RETRYABLE_HTTP_CODES = {408, 429, 500, 502, 503, 504}


def hex_to_sri(hex_digest: str, algo: str) -> str:
    """Convert a lowercase or uppercase hex digest to a Nix SRI hash."""
    expected_len = HASH_HEX_LENGTHS.get(algo)
    if expected_len is None:
        raise ValueError(f"unsupported hash algorithm: {algo}")
    cleaned = hex_digest.strip()
    if len(cleaned) != expected_len or not re.fullmatch(r"[0-9a-fA-F]+", cleaned):
        raise ValueError(f"invalid {algo} hex digest: {hex_digest!r}")
    b64 = base64.b64encode(bytes.fromhex(cleaned)).decode("ascii")
    return f"{algo}-{b64}"


def validate_sri(sri: str) -> str:
    """Validate an SRI hash string such as sha512-... from npm."""
    if "-" not in sri:
        raise ValueError(f"invalid SRI hash: {sri!r}")
    algo, b64 = sri.split("-", 1)
    expected_len = HASH_HEX_LENGTHS.get(algo)
    if expected_len is None:
        raise ValueError(f"unsupported SRI algorithm: {algo}")
    raw = base64.b64decode(b64, validate=True)
    if len(raw) * 2 != expected_len:
        raise ValueError(f"unexpected {algo} byte length in SRI hash: {sri!r}")
    return f"{algo}-{b64}"


def fetch_text(url: str, *, retries: int = 3, timeout: float = 30.0) -> str:
    """Fetch a URL as UTF-8 text with retries on transient failures."""
    headers = {"User-Agent": "zekurio-nix-agent-updater"}
    if url.startswith("https://api.github.com/"):
        headers["Accept"] = "application/vnd.github+json"
        token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
        if token:
            headers["Authorization"] = f"Bearer {token}"

    last_error: Exception | None = None
    for attempt in range(1, retries + 1):
        req = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.read().decode("utf-8")
        except urllib.error.HTTPError as err:
            last_error = err
            if err.code not in RETRYABLE_HTTP_CODES or attempt == retries:
                raise
        except (urllib.error.URLError, TimeoutError, OSError) as err:
            last_error = err
            if attempt == retries:
                raise
        time.sleep(attempt * 2)

    assert last_error is not None
    raise last_error


def fetch_json(url: str) -> dict[str, Any]:
    data = json.loads(fetch_text(url))
    if not isinstance(data, dict):
        raise ValueError(f"expected JSON object from {url}")
    return data


def parse_sha256sums(text: str) -> dict[str, str]:
    """Parse a standard SHA256SUMS file into {filename: hex_digest}."""
    sums: dict[str, str] = {}
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        match = re.match(r"^([0-9a-fA-F]{64})\s+\*?(.+)$", line)
        if not match:
            continue
        sums[match.group(2).strip()] = match.group(1).lower()
    return sums


def fetch_antigravity(
    requested_version: str | None = None,
    *,
    get_json: Callable[[str], dict[str, Any]] = fetch_json,
) -> dict[str, Any]:
    urls: dict[str, str] = {}
    hashes: dict[str, str] = {}
    version: str | None = None

    for system, platform in ANTIGRAVITY_PLATFORMS.items():
        manifest = get_json(f"{ANTIGRAVITY_MANIFEST_BASE}/{platform}.json")
        plat_version = str(manifest["version"]).strip()
        if version is None:
            version = plat_version
        elif plat_version != version:
            raise RuntimeError(
                f"antigravity-cli version mismatch: {system} has {plat_version}, expected {version}"
            )
        urls[system] = str(manifest["url"])
        hashes[system] = hex_to_sri(str(manifest["sha512"]), "sha512")

    assert version is not None
    if requested_version is not None and requested_version != version:
        raise ValueError(
            f"antigravity-cli manifests only publish latest ({version}), cannot pin {requested_version}"
        )
    return {
        "version": version,
        "urls": urls,
        "hashes": hashes,
    }


def fetch_claude_code(
    requested_version: str | None = None,
    *,
    get_text: Callable[[str], str] = fetch_text,
    get_json: Callable[[str], dict[str, Any]] = fetch_json,
) -> dict[str, Any]:
    version = (
        requested_version.strip()
        if requested_version is not None
        else get_text(f"{CLAUDE_BASE}/latest").strip()
    )
    if not version:
        raise RuntimeError("claude-code latest pointer returned empty version")

    manifest = get_json(f"{CLAUDE_BASE}/{version}/manifest.json")
    platforms = manifest.get("platforms")
    if not isinstance(platforms, dict):
        raise RuntimeError(f"claude-code {version} manifest missing platforms")

    hashes: dict[str, str] = {}
    for system, platform in CLAUDE_PLATFORMS.items():
        entry = platforms.get(platform)
        if not isinstance(entry, dict) or "checksum" not in entry:
            raise RuntimeError(
                f"claude-code {version} manifest missing checksum for {platform}"
            )
        hashes[system] = hex_to_sri(str(entry["checksum"]), "sha256")

    return {
        "version": version,
        "hashes": hashes,
    }


def fetch_codex(
    requested_version: str | None = None,
    *,
    get_text: Callable[[str], str] = fetch_text,
    get_json: Callable[[str], dict[str, Any]] = fetch_json,
) -> dict[str, Any]:
    if requested_version is not None:
        version = requested_version.strip().removeprefix("rust-v")
    else:
        release = get_json(f"https://api.github.com/repos/{CODEX_REPO}/releases/latest")
        tag = str(release["tag_name"]).strip()
        if not tag.startswith("rust-v"):
            raise RuntimeError(f"unexpected codex release tag: {tag!r}")
        version = tag.removeprefix("rust-v")

    sums_url = (
        f"https://github.com/{CODEX_REPO}/releases/download/"
        f"rust-v{version}/codex-package_SHA256SUMS"
    )
    sums = parse_sha256sums(get_text(sums_url))

    hashes: dict[str, str] = {}
    for system, asset in CODEX_ASSETS.items():
        if asset not in sums:
            raise RuntimeError(
                f"codex {version} codex-package_SHA256SUMS missing {asset}"
            )
        hashes[system] = hex_to_sri(sums[asset], "sha256")

    return {
        "version": version,
        "hashes": hashes,
    }


def fetch_opencode2(
    requested_version: str | None = None,
    *,
    get_json: Callable[[str], dict[str, Any]] = fetch_json,
) -> dict[str, Any]:
    if requested_version is not None:
        version = requested_version.strip()
    else:
        meta = get_json(f"{OPENCODE_NPM_BASE}/cli/latest")
        version = str(meta["version"]).strip()

    hashes: dict[str, str] = {}
    for system, platform in OPENCODE_PLATFORMS.items():
        meta = get_json(f"{OPENCODE_NPM_BASE}/cli-{platform}/{version}")
        dist = meta.get("dist")
        if not isinstance(dist, dict) or "integrity" not in dist:
            raise RuntimeError(
                f"opencode2 {version} npm metadata missing dist.integrity for {platform}"
            )
        hashes[system] = validate_sri(str(dist["integrity"]))

    return {
        "version": version,
        "hashes": hashes,
    }


FETCHERS: dict[str, Callable[[str | None], dict[str, Any]]] = {
    "antigravity-cli": fetch_antigravity,
    "claude-code": fetch_claude_code,
    "codex": fetch_codex,
    "opencode2": fetch_opencode2,
}


def parse_targets(specs: list[str]) -> list[tuple[str, str | None]]:
    if not specs:
        return [(name, None) for name in sorted(FETCHERS)]
    targets: list[tuple[str, str | None]] = []
    for spec in specs:
        if "=" in spec:
            name, version = spec.split("=", 1)
        else:
            name, version = spec, None
        if name not in FETCHERS:
            known = ", ".join(sorted(FETCHERS))
            raise ValueError(f"unknown agent {name!r}; expected one of: {known}")
        if version is not None and not version.strip():
            raise ValueError(f"empty version pin in {spec!r}")
        targets.append((name, version))
    return targets


def write_json_atomic(path: Path, data: dict[str, Any]) -> bool:
    """Write formatted JSON atomically; return True if content changed."""
    serialized = json.dumps(data, indent=2, sort_keys=True) + "\n"
    if path.exists() and path.read_text(encoding="utf-8") == serialized:
        return False
    fd, tmp_name = tempfile.mkstemp(dir=path.parent, prefix=f".{path.name}.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(serialized)
        os.replace(tmp_name, path)
    except BaseException:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return True


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--file",
        type=Path,
        default=DEFAULT_FILE,
        help="Path to versions.json (default: %(default)s)",
    )
    parser.add_argument(
        "--best-effort",
        action="store_true",
        help="Keep existing entries and warn if some upstreams fail; only fail if all fail.",
    )
    parser.add_argument(
        "targets",
        nargs="*",
        help="Optional agent names or agent=version pins (default: all agents).",
    )
    args = parser.parse_args(argv)

    try:
        targets = parse_targets(args.targets)
    except ValueError as err:
        print(f"update-versions: {err}", file=sys.stderr)
        return 2

    current: dict[str, Any] = {}
    if args.file.exists():
        current = json.loads(args.file.read_text(encoding="utf-8"))

    updated = dict(current)
    failures = 0

    for name, requested_version in targets:
        old_version = current.get(name, {}).get("version")
        try:
            entry = FETCHERS[name](requested_version)
        except Exception as err:
            failures += 1
            print(f"update-versions: {name}: failed: {err}", file=sys.stderr)
            if not args.best_effort:
                return 1
            continue

        updated[name] = entry
        new_version = entry["version"]
        if old_version == new_version and current.get(name) == entry:
            print(f"{name}: {new_version} (unchanged)")
        elif old_version is None:
            print(f"{name}: {new_version}")
        else:
            print(f"{name}: {old_version} -> {new_version}")

    if failures == len(targets):
        return 1

    write_json_atomic(args.file, updated)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
