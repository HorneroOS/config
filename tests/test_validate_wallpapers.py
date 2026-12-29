#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Tests for scripts/validate-wallpapers.py provenance, reviewStatus & size budget audit."""

from __future__ import annotations

import importlib.util
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "validate-wallpapers.py"


def _load_module():
    spec = importlib.util.spec_from_file_location("validate_wallpapers", SCRIPT)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class WallpaperAuditTests(unittest.TestCase):
    def test_default_cli_output_unchanged(self) -> None:
        res = subprocess.run([sys.executable, str(SCRIPT)], capture_output=True, text=True)
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertRegex(
            res.stdout.strip(),
            r"^WALLPAPER-PASS: \d+ collection assets \(\d+ licensed\) and theme references validated$",
        )

    def test_audit_licenses_text_and_json(self) -> None:
        text_res = subprocess.run(
            [sys.executable, str(SCRIPT), "--audit-licenses"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(text_res.returncode, 0, text_res.stderr)
        self.assertIn("Wallpaper License Provenance & Size Budget Audit", text_res.stdout)
        self.assertIn("Verified CC/CC0", text_res.stdout)
        self.assertIn("AI-generated", text_res.stdout)
        self.assertIn("Pending review", text_res.stdout)
        self.assertIn("First-party SVG", text_res.stdout)

        json_res = subprocess.run(
            [sys.executable, str(SCRIPT), "--audit-licenses", "--json"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(json_res.returncode, 0, json_res.stderr)
        report = json.loads(json_res.stdout)
        summary = report["summary"]
        self.assertEqual(
            summary["verifiedAssets"] + summary["unverifiedAssets"],
            summary["totalCollectionAssets"],
        )
        self.assertEqual(
            summary["verifiedAssets"] + summary["aiGeneratedAssets"] + summary["pendingReviewAssets"],
            summary["totalCollectionAssets"],
        )
        self.assertEqual(
            summary["verifiedBytes"] + summary["unverifiedBytes"],
            summary["totalCollectionBytes"],
        )
        mod = _load_module()
        self.assertEqual(summary["totalCollectionAssets"], 49)
        self.assertEqual(summary["verifiedAssets"], 4)
        self.assertEqual(summary["aiGeneratedAssets"], 13)
        self.assertEqual(summary["pendingReviewAssets"], 32)
        self.assertGreaterEqual(summary["originalProceduralAssets"], 5)
        self.assertEqual(
            len(mod.discover_signal_generated(ROOT)[0]),
            5,
        )
        sizes = [row["bytes"] for row in report["unverifiedBySize"]]
        self.assertEqual(sizes, sorted(sizes, reverse=True))

    def test_budget_flags_and_defaults(self) -> None:
        mod = _load_module()
        self.assertIsNone(mod.DEFAULT_MAX_UNVERIFIED_BYTES)
        self.assertEqual(mod.DEFAULT_MAX_FILE_BYTES, 2 * 1024 * 1024)
        self.assertEqual(mod.DEFAULT_MAX_ANIMATED_FILE_BYTES, 5 * 1024 * 1024)

        fail_file = subprocess.run(
            [sys.executable, str(SCRIPT), "--max-file-bytes", "1024"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(fail_file.returncode, 1)
        self.assertIn("max-file-bytes", fail_file.stderr)

    def test_review_status_and_size_validation(self) -> None:
        mod = _load_module()
        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            shutil.copytree(ROOT / "profiles", tmp_root / "profiles")
            shutil.copytree(ROOT / "assets", tmp_root / "assets")

            coll_path = tmp_root / "profiles/themes/wallpaper-collection.json"
            coll = json.loads(coll_path.read_text(encoding="utf-8"))

            # 1. Verified entry with unknown license must fail
            orig_lic = coll["items"][0]["license"]
            coll["items"][0]["license"] = "unknown"
            coll_path.write_text(json.dumps(coll, indent=2), encoding="utf-8")
            errors, _ = mod.validate_all(tmp_root)
            self.assertTrue(
                any("unverified or unapproved license" in e for e in errors),
                errors,
            )

            # 2. Invalid reviewStatus must fail
            coll["items"][0]["license"] = orig_lic
            coll["items"][0]["reviewStatus"] = "bogus"
            coll_path.write_text(json.dumps(coll, indent=2), encoding="utf-8")
            errors, _ = mod.validate_all(tmp_root)
            self.assertTrue(
                any("invalid reviewStatus" in e for e in errors),
                errors,
            )
            coll["items"][0]["reviewStatus"] = "verified"

            # 3. Non-verified entry without reviewNotes / sourceHint must fail
            non_ver_idx = next(
                i for i, row in enumerate(coll["items"]) if row["reviewStatus"] != "verified"
            )
            saved_notes = coll["items"][non_ver_idx]["reviewNotes"]
            coll["items"][non_ver_idx]["reviewNotes"] = ""
            coll_path.write_text(json.dumps(coll, indent=2), encoding="utf-8")
            errors, _ = mod.validate_all(tmp_root)
            self.assertTrue(
                any("missing reviewNotes" in e for e in errors),
                errors,
            )
            coll["items"][non_ver_idx]["reviewNotes"] = saved_notes

            # 4. Oversized static file (> 2 MiB) must fail
            coll["items"][0]["bytes"] = mod.DEFAULT_MAX_FILE_BYTES + 1
            coll_path.write_text(json.dumps(coll, indent=2), encoding="utf-8")
            errors, _ = mod.validate_all(tmp_root)
            self.assertTrue(
                any("max-file-bytes" in e for e in errors),
                errors,
            )

    def test_approved_licenses_include_cc0_and_cc_by_sa(self) -> None:
        mod = _load_module()
        self.assertIn("CC0 1.0", mod.APPROVED_LICENSES)
        self.assertIn("CC BY 2.0", mod.APPROVED_LICENSES)
        self.assertIn("CC BY-SA 4.0", mod.APPROVED_LICENSES)

    def test_signal_generated_derived_from_recipes_and_rejects_missing_svg(self) -> None:
        mod = _load_module()
        targets, errors = mod.discover_signal_generated(ROOT)
        self.assertEqual(errors, [])
        self.assertEqual(
            targets,
            {
                ("hornero-signal-night", "hornero-signal-night-01.png"),
                ("hornero-signal-day", "hornero-signal-day-01.png"),
                ("hornero-signal-dusk", "hornero-signal-dusk-01.png"),
                ("hornero-signal-alabaster", "hornero-signal-alabaster-01.png"),
                ("hornero-signal-contrast", "hornero-signal-contrast-01.png"),
            },
        )

        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            shutil.copytree(ROOT / "profiles", tmp_root / "profiles")
            shutil.copytree(ROOT / "assets", tmp_root / "assets")
            (tmp_root / "assets/brand/wallpaper/hornero-signal-dusk.svg").unlink()
            errors, _ = mod.validate_all(tmp_root)
            self.assertTrue(
                any("hornero-signal-dusk" in e and "SVG source missing" in e for e in errors),
                errors,
            )


if __name__ == "__main__":
    unittest.main()
