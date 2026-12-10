#!/usr/bin/env python3
"""Contracts for Hornero Visual Personalities (profiles/personalities/)."""
from __future__ import annotations

import copy
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PERSONALITIES_DIR = ROOT / "profiles" / "personalities"
DATA_PATH = PERSONALITIES_DIR / "personalities.json"
SCHEMA_PATH = PERSONALITIES_DIR / "personalities.schema.json"
HYPR_DIR = ROOT / "desktop" / "hypr" / "hyprland.lua.d"

EXPECTED_PERSONALITIES = ("cozy", "signal", "kawaii", "quiet", "neo", "arcade")


def _load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


class PersonalitiesContractTests(unittest.TestCase):
    def test_files_exist_and_carry_no_personal_data(self) -> None:
        self.assertTrue(DATA_PATH.is_file(), "missing profiles/personalities/personalities.json")
        self.assertTrue(SCHEMA_PATH.is_file(), "missing profiles/personalities/personalities.schema.json")
        raw = DATA_PATH.read_text(encoding="utf-8")
        self.assertNotIn("/home/", raw)
        self.assertNotIn("http://", raw)

    def test_schema_validates_personalities_json(self) -> None:
        data = _load_json(DATA_PATH)
        schema = _load_json(SCHEMA_PATH)
        self.assertEqual(data["schemaVersion"], 1)
        self.assertEqual(set(data["personalities"].keys()), set(EXPECTED_PERSONALITIES))
        try:
            import jsonschema
        except ImportError:
            self.skipTest("python jsonschema not installed")
        jsonschema.validate(data, schema)

    def test_animation_profiles_resolve_to_shipped_lua_modules(self) -> None:
        data = _load_json(DATA_PATH)
        for pid, profile in data["personalities"].items():
            anim = profile["hyprland"]["animation_profile"]
            lua_file = "animations.lua" if anim == "default" else f"animations-{anim}.lua"
            self.assertTrue(
                (HYPR_DIR / lua_file).is_file(),
                f"{pid}: animation_profile {anim!r} missing {lua_file}",
            )

    def test_signal_personality_matches_factory_static_defaults(self) -> None:
        data = _load_json(DATA_PATH)
        sig = data["personalities"]["signal"]
        self.assertEqual(sig["hyprland"]["rounding"], 5)
        self.assertEqual(sig["hyprland"]["border_size"], 1)
        self.assertEqual(sig["hyprland"]["gaps_in"], 6)
        self.assertEqual(sig["hyprland"]["gaps_out"], 18)
        self.assertFalse(sig["hyprland"]["blur"]["enabled"])
        self.assertEqual(sig["hyprlock"]["rounding"], 3)
        self.assertEqual(sig["hyprlock"]["border_size"], 1)
        self.assertEqual(sig["kitty"]["window_padding_width"], 15)
        self.assertEqual(sig["shell"]["workspace_face"], "plate")

    def test_kawaii_and_arcade_extremes(self) -> None:
        data = _load_json(DATA_PATH)
        kawaii = data["personalities"]["kawaii"]
        self.assertEqual(kawaii["hyprland"]["rounding"], 18)
        self.assertEqual(kawaii["hyprland"]["animation_profile"], "kawaii")
        self.assertEqual(kawaii["gtk"]["button_radius"], 999)
        self.assertEqual(kawaii["shell"]["anim_curve_style"], "lively")

        arcade = data["personalities"]["arcade"]
        self.assertEqual(arcade["hyprland"]["rounding"], 0)
        self.assertFalse(arcade["hyprland"]["shadow"]["enabled"])
        self.assertEqual(arcade["gtk"]["border_width"], 2)
        self.assertEqual(arcade["kitty"]["window_padding_width"], 10)
        self.assertEqual(arcade["shell"]["workspace_face"], "pixel")

    def test_schema_rejects_invalid_documents(self) -> None:
        try:
            import jsonschema
        except ImportError:
            self.skipTest("python jsonschema not installed")
        schema = _load_json(SCHEMA_PATH)
        base = _load_json(DATA_PATH)

        bad_extra = copy.deepcopy(base)
        bad_extra["personalities"]["cozy"]["exec"] = "id"
        with self.assertRaises(jsonschema.ValidationError):
            jsonschema.validate(bad_extra, schema)

        bad_anim = copy.deepcopy(base)
        bad_anim["personalities"]["cozy"]["hyprland"]["animation_profile"] = "turbo"
        with self.assertRaises(jsonschema.ValidationError):
            jsonschema.validate(bad_anim, schema)

        bad_offset = copy.deepcopy(base)
        bad_offset["personalities"]["cozy"]["hyprland"]["shadow"]["offset"] = "0,4"
        with self.assertRaises(jsonschema.ValidationError):
            jsonschema.validate(bad_offset, schema)

        bad_version = copy.deepcopy(base)
        bad_version["schemaVersion"] = 2
        with self.assertRaises(jsonschema.ValidationError):
            jsonschema.validate(bad_version, schema)


if __name__ == "__main__":
    unittest.main()
