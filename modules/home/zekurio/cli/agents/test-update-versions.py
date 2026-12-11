#!/usr/bin/env python3
"""Unit tests for update-versions.py."""

from __future__ import annotations

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path
from unittest import mock

MODULE_PATH = Path(__file__).with_name("update-versions.py")
SPEC = importlib.util.spec_from_file_location("update_versions", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
update_versions = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(update_versions)


class UpdateVersionsTest(unittest.TestCase):
    def test_hex_to_sri_sha256_and_sha512(self) -> None:
        zero256 = "00" * 32
        self.assertEqual(
            update_versions.hex_to_sri(zero256, "sha256"),
            "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
        )
        zero512 = "00" * 64
        self.assertTrue(
            update_versions.hex_to_sri(zero512, "sha512").startswith("sha512-")
        )
        with self.assertRaises(ValueError):
            update_versions.hex_to_sri("abcd", "sha256")

    def test_parse_sha256sums(self) -> None:
        digest_a = "a" * 64
        digest_b = "b" * 64
        parsed = update_versions.parse_sha256sums(
            f"{digest_a}  codex-package-x86_64-unknown-linux-musl.tar.gz\n"
            f"{digest_b} *codex-package-aarch64-apple-darwin.tar.gz\n"
        )
        self.assertEqual(
            parsed["codex-package-x86_64-unknown-linux-musl.tar.gz"], digest_a
        )
        self.assertEqual(
            parsed["codex-package-aarch64-apple-darwin.tar.gz"], digest_b
        )

    def test_fetch_codex_latest_and_explicit(self) -> None:
        linux_hex = "11" * 32
        darwin_hex = "22" * 32
        sums = (
            f"{linux_hex}  codex-package-x86_64-unknown-linux-musl.tar.gz\n"
            f"{darwin_hex}  codex-package-aarch64-apple-darwin.tar.gz\n"
        )
        entry = update_versions.fetch_codex(
            get_json=lambda _: {"tag_name": "rust-v0.177.1"},
            get_text=lambda url: sums
            if "rust-v0.177.1/codex-package_SHA256SUMS" in url
            else "",
        )
        self.assertEqual(entry["version"], "0.177.1")
        self.assertEqual(
            entry["hashes"]["x86_64-linux"],
            update_versions.hex_to_sri(linux_hex, "sha256"),
        )
        self.assertEqual(
            entry["hashes"]["aarch64-darwin"],
            update_versions.hex_to_sri(darwin_hex, "sha256"),
        )

        alpha = update_versions.fetch_codex(
            "rust-v0.178.0-alpha.3",
            get_json=lambda _: self.fail("should not query latest when pinned"),
            get_text=lambda url: sums
            if "rust-v0.178.0-alpha.3/codex-package_SHA256SUMS" in url
            else "",
        )
        self.assertEqual(alpha["version"], "0.178.0-alpha.3")

    def test_fetch_claude_code(self) -> None:
        linux_hex = "33" * 32
        darwin_hex = "44" * 32
        entry = update_versions.fetch_claude_code(
            get_text=lambda _: "2.1.346\n",
            get_json=lambda _: {
                "platforms": {
                    "linux-x64": {"checksum": linux_hex},
                    "darwin-arm64": {"checksum": darwin_hex},
                }
            },
        )
        self.assertEqual(entry["version"], "2.1.346")
        self.assertEqual(
            entry["hashes"]["x86_64-linux"],
            update_versions.hex_to_sri(linux_hex, "sha256"),
        )

    def test_fetch_antigravity_rejects_mismatched_platforms(self) -> None:
        hex512 = "55" * 64

        def fake_json(url: str) -> dict[str, str]:
            if url.endswith("linux_amd64.json"):
                return {"version": "1.5.30", "url": "https://a", "sha512": hex512}
            return {"version": "1.5.29", "url": "https://b", "sha512": hex512}

        with self.assertRaises(RuntimeError):
            update_versions.fetch_antigravity(get_json=fake_json)

    def test_fetch_opencode2(self) -> None:
        sri = update_versions.hex_to_sri("66" * 64, "sha512")

        def fake_json(url: str) -> dict[str, object]:
            if url.endswith("/cli/latest"):
                return {"version": "2.5.2"}
            return {"dist": {"integrity": sri}}

        entry = update_versions.fetch_opencode2(get_json=fake_json)
        self.assertEqual(entry["version"], "2.5.2")
        self.assertEqual(entry["hashes"]["x86_64-linux"], sri)
        self.assertEqual(entry["hashes"]["aarch64-darwin"], sri)

    def test_best_effort_preserves_existing_on_partial_failure(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "versions.json"
            target.write_text(
                json.dumps(
                    {
                        "codex": {"version": "0.175.0", "hashes": {}},
                        "claude-code": {"version": "2.1.345", "hashes": {}},
                    }
                ),
                encoding="utf-8",
            )

            def ok_codex(_: str | None) -> dict[str, object]:
                return {"version": "0.177.1", "hashes": {}}

            def bad_claude(_: str | None) -> dict[str, object]:
                raise RuntimeError("boom")

            with mock.patch.dict(
                update_versions.FETCHERS,
                {"codex": ok_codex, "claude-code": bad_claude},
                clear=True,
            ):
                rc = update_versions.main(["--file", str(target), "--best-effort"])

            self.assertEqual(rc, 0)
            saved = json.loads(target.read_text(encoding="utf-8"))
            self.assertEqual(saved["codex"]["version"], "0.177.1")
            self.assertEqual(saved["claude-code"]["version"], "2.1.345")


if __name__ == "__main__":
    unittest.main()
