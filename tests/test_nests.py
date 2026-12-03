"""Contracts for Hornero Nests (profiles/nests/*.json and nest.schema.json)."""
from __future__ import annotations

import json
import re
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
NESTS_DIR = ROOT / "profiles" / "nests"
SCHEMA_PATH = NESTS_DIR / "nest.schema.json"
THEMES_DIR = ROOT / "profiles" / "themes"
PRESETS_DIR = ROOT / "profiles" / "shell-presets"
WALLPAPERS_DIR = ROOT / "assets" / "wallpapers"

SIBLING_SHELL_PRESETS = ROOT.parent / "shell" / "presets"
SIBLING_PLUGINS_CATALOG = ROOT.parent / "plugins" / "catalog.json"

EXPECTED_STARTER_NESTS = (
    "cozy-desktop",
    "kawaii-desktop",
    "signal-night",
    "professional-light",
    "studio",
    "gaming",
)

PERSONALITIES = ("cozy", "signal", "kawaii", "quiet", "neo", "arcade")
EXPERIENCE_MODES = ("focus", "everyday", "signal", "gaming", "studio")
WORKSPACE_FACES = ("plate", "morph", "trace", "cockpit", "minimal", "cozy", "pixel")
CHROMATIC_VARIANTS = (
    "balanced",
    "vibrant",
    "expressive",
    "faithful",
    "muted",
    "monochrome",
    "high-contrast",
    "neon",
)
KEBAB_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


def _load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _nest_files() -> list[Path]:
    return sorted(
        p for p in NESTS_DIR.glob("*.json") if p.name != "nest.schema.json"
    )


def test_schema_exists_and_declares_closed_enums() -> None:
    assert SCHEMA_PATH.is_file(), "missing profiles/nests/nest.schema.json"
    schema = _load_json(SCHEMA_PATH)
    assert schema["type"] == "object"
    assert schema["additionalProperties"] is False
    assert schema["properties"]["schemaVersion"]["const"] == 1
    assert tuple(schema["properties"]["personality"]["enum"]) == PERSONALITIES
    assert tuple(schema["properties"]["experienceMode"]["enum"]) == EXPERIENCE_MODES
    assert tuple(schema["properties"]["workspaceFace"]["enum"]) == WORKSPACE_FACES
    assert tuple(
        schema["properties"]["chromatic"]["properties"]["variant"]["enum"]
    ) == CHROMATIC_VARIANTS


def test_six_starter_nests_present() -> None:
    found = {p.stem for p in _nest_files()}
    assert set(EXPECTED_STARTER_NESTS).issubset(found), (
        f"missing starter nests: {sorted(set(EXPECTED_STARTER_NESTS) - found)}"
    )


def test_nests_validate_against_schema_and_cross_references() -> None:
    schema = _load_json(SCHEMA_PATH)
    try:
        import jsonschema  # type: ignore[import-not-found]
    except ImportError:
        jsonschema = None

    available_themes = {
        p.parent.name for p in THEMES_DIR.glob("*/theme.json")
    }
    available_presets = {p.stem for p in PRESETS_DIR.glob("*.json")}
    shell_presets = (
        {p.stem for p in SIBLING_SHELL_PRESETS.glob("*.json")}
        if SIBLING_SHELL_PRESETS.is_dir()
        else None
    )
    plugin_ids = (
        {p["id"] for p in _load_json(SIBLING_PLUGINS_CATALOG)["plugins"]}
        if SIBLING_PLUGINS_CATALOG.is_file()
        else None
    )

    files = _nest_files()
    assert files, "expected at least one nest json file"

    required_keys = set(schema["required"])
    allowed_keys = set(schema["properties"].keys())

    for path in files:
        raw = path.read_text(encoding="utf-8")
        assert "/home/" not in raw, f"{path.name}: must not contain personal /home/ paths"
        assert "http://" not in raw, f"{path.name}: must not contain insecure http:// URLs"

        data = json.loads(raw)
        if jsonschema is not None:
            jsonschema.validate(data, schema)

        keys = set(data.keys())
        assert required_keys.issubset(keys), f"{path.name}: missing {required_keys - keys}"
        assert keys.issubset(allowed_keys), f"{path.name}: unexpected {keys - allowed_keys}"

        assert data["schemaVersion"] == 1
        assert data["id"] == path.stem, f"{path.name}: id {data['id']!r} != filename stem"
        assert KEBAB_RE.fullmatch(data["id"])
        assert data["personality"] in PERSONALITIES
        assert data["experienceMode"] in EXPERIENCE_MODES
        assert data["workspaceFace"] in WORKSPACE_FACES

        # Theme exists and matches schema-v2 theme id
        assert data["theme"] in available_themes, (
            f"{path.name}: unknown theme {data['theme']!r}"
        )

        # Layout preset exists in config/profiles/shell-presets (and sibling shell/presets)
        assert data["layoutPreset"] in available_presets, (
            f"{path.name}: unknown layoutPreset {data['layoutPreset']!r}"
        )
        if shell_presets is not None:
            assert data["layoutPreset"] in shell_presets, (
                f"{path.name}: layoutPreset {data['layoutPreset']!r} missing from ../shell/presets"
            )

        # Wallpaper resolves safely inside assets/wallpapers/
        wp_rel = data["wallpaper"]
        assert not Path(wp_rel).is_absolute() and ".." not in Path(wp_rel).parts
        wp_path = (WALLPAPERS_DIR / wp_rel).resolve()
        assert wp_path.is_relative_to(WALLPAPERS_DIR.resolve())
        assert wp_path.is_file(), f"{path.name}: missing wallpaper {wp_rel!r}"

        # Recommended extensions are unique kebab-case ids (and in catalog when sibling plugins repo present)
        exts = data["recommendedExtensions"]
        assert len(exts) == len(set(exts)), f"{path.name}: duplicate recommendedExtensions"
        for ext in exts:
            assert KEBAB_RE.fullmatch(ext), f"{path.name}: invalid extension id {ext!r}"
            if plugin_ids is not None:
                assert ext in plugin_ids, f"{path.name}: unknown extension {ext!r}"


def test_schema_rejects_arbitrary_fields_and_invalid_values() -> None:
    jsonschema = pytest.importorskip("jsonschema")
    schema = _load_json(SCHEMA_PATH)
    base = _load_json(NESTS_DIR / "cozy-desktop.json")

    bad_extra = {**base, "exec": "rm -rf /"}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_extra, schema)

    bad_personality = {**base, "personality": "neon-slop"}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_personality, schema)

    bad_mode = {**base, "experienceMode": "turbo"}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_mode, schema)

    bad_face = {**base, "workspaceFace": "bubbles"}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_face, schema)

    bad_wallpaper = {**base, "wallpaper": "../../etc/passwd"}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_wallpaper, schema)

    bad_version = {**base, "schemaVersion": 2}
    with pytest.raises(jsonschema.ValidationError):
        jsonschema.validate(bad_version, schema)
