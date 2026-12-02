"""Static validation for the 5 experimental compositors (mango, sway, scroll, miracle-wm, labwc)."""
from __future__ import annotations

import configparser
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
DESKTOP = ROOT / "desktop"
SIBLING_DETECTION_JS = ROOT.parent / "shell" / "services" / "compositor" / "detection.js"

CORE_HORNERO_COMMANDS = (
    "exo-open --launch TerminalEmulator",
    "horneroctl apps launch",
    "horneroctl shell ipc -- call drawers toggle dashboard",
    "horneroctl shell ipc -- call drawers toggle layoutPicker",
    "horneroctl shell ipc -- call drawers toggle sidebar",
    "horneroctl shell ipc -- call drawers toggle session",
    "horneroctl shell ipc -- call controlCenter open appearance",
    "horneroctl apps terminal-file --new-window --last-dir",
    "hornero-clipboard",
    "horneroctl shell ipc -- call lock lock",
    "horneroctl capture screenshot --yes",
    "horneroctl capture screenshot --region --yes",
)


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _parse_ini(path: Path) -> configparser.ConfigParser:
    cp = configparser.ConfigParser(strict=True, interpolation=None)
    cp.optionxform = str
    cp.read_string(_read(path))
    return cp


def test_labwc_xml_autostart_and_environment() -> None:
    rc_xml = DESKTOP / "labwc" / "rc.xml"
    tree = ET.parse(rc_xml)
    root = tree.getroot()
    assert root.tag.endswith("openbox_config")

    if shutil.which("xmllint"):
        res = subprocess.run(
            ["xmllint", "--noout", str(rc_xml)],
            capture_output=True,
            text=True,
            check=False,
        )
        assert res.returncode == 0, f"xmllint failed on rc.xml: {res.stderr}"

    xml_text = _read(rc_xml)
    assert "<name>Hornero-Signal</name>" in xml_text
    assert "<borderColor>#F2AC52</borderColor>" in xml_text
    assert "<keyboard>" in xml_text
    assert "<windowRules>" in xml_text

    autostart = DESKTOP / "labwc" / "autostart"
    assert autostart.stat().st_mode & 0o111, "labwc/autostart must be executable"
    sh_res = subprocess.run(
        ["sh", "-n", str(autostart)],
        capture_output=True,
        text=True,
        check=False,
    )
    assert sh_res.returncode == 0, f"sh -n failed on labwc/autostart: {sh_res.stderr}"
    if shutil.which("shellcheck"):
        sc_res = subprocess.run(
            ["shellcheck", "-s", "sh", str(autostart)],
            capture_output=True,
            text=True,
            check=False,
        )
        assert sc_res.returncode == 0, f"shellcheck failed on labwc/autostart: {sc_res.stdout}{sc_res.stderr}"

    auto_text = _read(autostart)
    assert "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=labwc" in auto_text
    assert auto_text.index("dbus-update-activation-environment") < auto_text.index("horneroctl shell start --yes")
    assert "hornero-polkit-fallback" in auto_text

    env_lines = [
        line.strip()
        for line in _read(DESKTOP / "labwc" / "environment").splitlines()
        if line.strip() and not line.strip().startswith("#")
    ]
    env_map = {}
    for line in env_lines:
        assert "=" in line, f"labwc/environment invalid line: {line}"
        k, v = line.split("=", 1)
        env_map[k] = v
    assert env_map.get("XDG_CURRENT_DESKTOP") == "labwc"
    assert env_map.get("QT_QPA_PLATFORMTHEME") == "qt6ct"


def test_miracle_wm_yaml_startup_and_actions() -> None:
    yaml = pytest.importorskip("yaml")
    cfg_path = DESKTOP / "miracle-wm" / "config.yaml"
    data = yaml.safe_load(_read(cfg_path))
    assert isinstance(data, dict)

    assert data["border"]["size"] == 1
    assert data["border"]["radius"] == 5
    assert "F2AC52" in str(data["border"]["focus_color"]).upper()

    startup = data["startup_apps"]
    assert isinstance(startup, list) and len(startup) >= 3
    commands = [entry["command"] for entry in startup]
    assert "dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=miracle-wm" in commands
    assert "horneroctl shell start --yes" in commands
    assert "hornero-polkit-fallback" in commands
    assert commands.index("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=miracle-wm") < commands.index("horneroctl shell start --yes")
    for entry in startup:
        assert entry.get("restart_on_death") is False
        assert entry.get("in_systemd_scope") is False

    actions = data["custom_actions"]
    assert isinstance(actions, list) and len(actions) >= 12
    for item in actions:
        assert isinstance(item["modifiers"], list)
        assert str(item["key"]).startswith("KEY_")
        assert item["action"] == "command"
        assert isinstance(item["command"], str) and item["command"].strip()


@pytest.mark.parametrize("slug", ("sway", "scroll"))
def test_sway_and_scroll_configs_includes_rules_and_outputs(slug: str) -> None:
    comp_dir = DESKTOP / slug
    cfg_text = _read(comp_dir / "config")

    includes = [
        line.split(None, 1)[1].strip()
        for line in cfg_text.splitlines()
        if line.strip().startswith("include ")
    ]
    assert includes == ["hornero-colors.conf", "hornero-outputs.conf", "hornero-keybinds.conf"]
    for inc in includes:
        assert (comp_dir / inc).is_file(), f"{slug}: missing included file {inc}"

    dbus_line = f"exec dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP={slug}"
    assert dbus_line in cfg_text
    assert cfg_text.index(dbus_line) < cfg_text.index("exec horneroctl shell start --yes")
    assert "exec hornero-polkit-fallback" in cfg_text

    # Window rules must keep balanced brackets and an effect
    for line in cfg_text.splitlines():
        s = line.strip()
        if s.startswith("for_window "):
            assert re.match(r"^for_window\s+\[.+\]\s+\S+", s), f"{slug}: malformed rule: {s}"

    # Outputs must stay generic (no machine-specific DP-1 / HDMI-A-1 / eDP-1)
    outputs_text = _read(comp_dir / "hornero-outputs.conf")
    assert "output *" in outputs_text
    assert not re.search(r"output\s+(?:e?DP|HDMI|VGA|DVI)-", outputs_text)

    # Keybinds use compositor-specific exit command
    kb_text = _read(comp_dir / "hornero-keybinds.conf")
    assert "set $mod Mod4" in kb_text
    expected_exit = "swaymsg exit" if slug == "sway" else "scrollmsg exit"
    assert expected_exit in kb_text

    if slug == "scroll":
        assert "layout_default_width" in cfg_text
        assert "layout_width cycle" in cfg_text


def test_mango_configs_sources_colors_and_rules() -> None:
    mango_dir = DESKTOP / "mango"
    cfg_text = _read(mango_dir / "config.conf")

    sources = [
        line.split("=", 1)[1].strip()
        for line in cfg_text.splitlines()
        if line.strip().startswith("source=")
    ]
    assert len(sources) == 4
    for src in sources:
        assert src.startswith("~/.config/mango/"), f"unexpected mango source path: {src}"
        assert (mango_dir / Path(src).name).is_file(), f"missing mango source target: {src}"

    dbus_line = "exec-once=dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP=mango"
    assert dbus_line in cfg_text
    assert cfg_text.index(dbus_line) < cfg_text.index("exec-once=horneroctl shell start --yes")
    assert "exec-once=hornero-polkit-fallback" in cfg_text

    colors_text = _read(mango_dir / "hornero-colors.conf")
    for line in colors_text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        assert re.fullmatch(r"[a-z]+color=0x[0-9a-fA-F]{8}", s), f"bad mango color line: {s}"

    rules_text = _read(mango_dir / "hornero-windowrules.conf")
    for line in rules_text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        assert re.match(r"^windowrule=[^,]+,[^,]+", s), f"bad mango windowrule: {s}"

    kb_text = _read(mango_dir / "hornero-keybinds.conf")
    for line in kb_text.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        assert re.match(r"^bind=[^,]+,[^,]+,[^,]+", s), f"bad mango bind: {s}"


def test_core_hornero_keybind_parity_across_all_five() -> None:
    config_blobs = {
        "mango": _read(DESKTOP / "mango" / "hornero-keybinds.conf"),
        "sway": _read(DESKTOP / "sway" / "hornero-keybinds.conf"),
        "scroll": _read(DESKTOP / "scroll" / "hornero-keybinds.conf"),
        "labwc": _read(DESKTOP / "labwc" / "rc.xml"),
        "miracle-wm": _read(DESKTOP / "miracle-wm" / "config.yaml"),
    }
    for slug, blob in config_blobs.items():
        for cmd in CORE_HORNERO_COMMANDS:
            assert cmd in blob, f"{slug}: missing Hornero keybind command {cmd!r}"


def test_desktop_names_portals_and_shell_detection_parity() -> None:
    expected_desktop_names = {
        "mango": "mango",
        "sway": "sway",
        "scroll": "scroll",
        "miracle-wm": "miracle-wm",
        "labwc": "labwc",
    }
    for slug, expected_name in expected_desktop_names.items():
        entry = _parse_ini(DESKTOP / "wayland-sessions" / f"hornero-{slug}.desktop")["Desktop Entry"]
        desktop_name = entry["DesktopNames"].rstrip(";")
        assert desktop_name == expected_name

        portal_path = DESKTOP / "xdg-desktop-portal" / f"{desktop_name.lower()}-portals.conf"
        assert portal_path.is_file()

        if slug == "labwc":
            assert f"XDG_CURRENT_DESKTOP={expected_name}" in _read(DESKTOP / "labwc" / "environment")
            assert f"XDG_CURRENT_DESKTOP={expected_name}" in _read(DESKTOP / "labwc" / "autostart")
        elif slug == "miracle-wm":
            assert f"XDG_CURRENT_DESKTOP={expected_name}" in _read(DESKTOP / "miracle-wm" / "config.yaml")
        elif slug == "mango":
            assert f"XDG_CURRENT_DESKTOP={expected_name}" in _read(DESKTOP / "mango" / "config.conf")
        else:
            assert f"XDG_CURRENT_DESKTOP={expected_name}" in _read(DESKTOP / slug / "config")

    if SIBLING_DETECTION_JS.is_file():
        det = _read(SIBLING_DETECTION_JS)
        for slug in expected_desktop_names:
            entry = _parse_ini(DESKTOP / "wayland-sessions" / f"hornero-{slug}.desktop")["Desktop Entry"]
            try_exec = entry["TryExec"].lower()
            assert f'"{try_exec}"' in det, f"detection.js missing TryExec {try_exec!r}"
        assert 'desktop.indexOf("scroll")' in det
        assert 'desktop.indexOf("miracle")' in det
