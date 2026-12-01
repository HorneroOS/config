"""PR-COMP-4 contracts: provided configs/portals/sessions for 7 compositors.

Hyprland and Niri are the supported sessions today. MangoWC, Sway, Scroll,
Miracle-WM and Labwc ship as experimental provided configs only; nothing
here asserts Hornero Shell parity on them (that belongs to PR-COMP-3/QA).
"""
from __future__ import annotations

import configparser
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DESKTOP = ROOT / "desktop"

# slug -> (config dir, main/autostart file, TryExec, DesktopNames)
EXPERIMENTAL = {
    "mango": ("mango", "config.conf", "mango", "mango"),
    "sway": ("sway", "config", "sway", "sway"),
    "scroll": ("scroll", "config", "scroll", "scroll"),
    "miracle-wm": ("miracle-wm", "config.yaml", "miracle-wm", "miracle-wm"),
    "labwc": ("labwc", "autostart", "labwc", "labwc"),
}
SUPPORTED = {
    "hyprland": ("Hyprland", "Hyprland"),
    "niri": ("niri-session", "niri"),
}
REQUIRED_PORTAL_INTERFACES = (
    "FileChooser",
    "OpenURI",
    "Notification",
    "ScreenCast",
    "Screenshot",
    "GlobalShortcuts",
    "Settings",
)
SIGNAL_FOCUS = "F2AC52"
FORBIDDEN_IDENTIFIERS = ("dms", "dux", "dank")


def _parse_ini(path: Path) -> configparser.ConfigParser:
    cp = configparser.ConfigParser(strict=True, interpolation=None)
    cp.optionxform = str
    cp.read_string(path.read_text(encoding="utf-8"))
    return cp


def test_experimental_configs_exist_and_start_shell() -> None:
    for slug, (dir_name, main_file, _tryexec, _names) in EXPERIMENTAL.items():
        main = DESKTOP / dir_name / main_file
        assert main.is_file(), f"missing {slug} entry config {main_file}"
        text = main.read_text(encoding="utf-8")
        assert "horneroctl shell start --yes" in text, f"{slug} does not start Hornero Shell"
        assert "hornero-polkit-fallback" in text, f"{slug} does not start the Polkit fallback"


def test_signal_colors_present() -> None:
    color_files = [
        DESKTOP / "mango" / "hornero-colors.conf",
        DESKTOP / "sway" / "hornero-colors.conf",
        DESKTOP / "scroll" / "hornero-colors.conf",
        DESKTOP / "miracle-wm" / "config.yaml",
        DESKTOP / "labwc" / "rc.xml",
    ]
    for path in color_files:
        assert path.is_file(), f"missing {path}"
        assert SIGNAL_FOCUS in path.read_text(encoding="utf-8").upper(), f"{path} lacks Signal focus color"


def test_labwc_rc_xml_parses() -> None:
    tree = ET.parse(DESKTOP / "labwc" / "rc.xml")
    assert tree.getroot() is not None
    autostart = DESKTOP / "labwc" / "autostart"
    assert autostart.stat().st_mode & 0o111, "labwc autostart must be executable"
    env = (DESKTOP / "labwc" / "environment").read_text(encoding="utf-8")
    assert "XDG_CURRENT_DESKTOP=labwc" in env


def test_miracle_yaml_parses_when_pyyaml_available() -> None:
    try:
        import yaml
    except ImportError:
        return  # yamllint in CI covers this host gap
    data = yaml.safe_load((DESKTOP / "miracle-wm" / "config.yaml").read_text(encoding="utf-8"))
    assert data["border"]["size"] == 1
    commands = [app["command"] for app in data["startup_apps"]]
    assert "horneroctl shell start --yes" in commands


def test_wlr_portals_cover_all_interfaces() -> None:
    for slug in EXPERIMENTAL:
        conf = _parse_ini(DESKTOP / "xdg-desktop-portal" / f"{slug}-portals.conf")
        assert conf["preferred"]["default"] == "wlr;gtk;", slug
        for iface in REQUIRED_PORTAL_INTERFACES:
            key = f"org.freedesktop.impl.portal.{iface}"
            assert key in conf["preferred"], f"{slug} portals missing {key}"
            assert conf["preferred"][key].endswith(";"), f"{slug} {key} must end with ';'"
        # xdg-desktop-portal-wlr only implements these two.
        assert conf["preferred"]["org.freedesktop.impl.portal.ScreenCast"] == "wlr;"
        assert conf["preferred"]["org.freedesktop.impl.portal.Screenshot"] == "wlr;"
        assert conf["preferred"]["org.freedesktop.impl.portal.FileChooser"] == "gtk;"


def test_wayland_sessions_all_seven() -> None:
    sessions_dir = DESKTOP / "wayland-sessions"
    for slug, (exec_, names) in SUPPORTED.items():
        entry = _parse_ini(sessions_dir / f"hornero-{slug}.desktop")["Desktop Entry"]
        assert entry["Type"] == "Application"
        assert entry["Exec"] == exec_, slug
        assert entry["DesktopNames"].rstrip(";") == names, slug
        assert "TryExec" in entry, f"{slug} session needs TryExec so the greeter can hide it"
        assert "Experimental" not in entry["Name"], f"supported {slug} must not be labelled experimental"
    for slug, (_dir, _main, tryexec, names) in EXPERIMENTAL.items():
        entry = _parse_ini(sessions_dir / f"hornero-{slug}.desktop")["Desktop Entry"]
        assert entry["Type"] == "Application"
        assert entry["TryExec"] == tryexec, slug
        assert entry["DesktopNames"].rstrip(";") == names, slug
        # Honest maturity: unverified sessions say so (greeter also ranks
        # entries carrying "experimental" behind the supported ones).
        assert "Experimental" in entry["Name"], f"{slug} session must be labelled experimental"


def test_portal_filename_matches_desktop_names() -> None:
    # xdg-desktop-portal picks <desktop>-portals.conf from XDG_CURRENT_DESKTOP,
    # which the session entry sets via DesktopNames (lowercased).
    for slug in EXPERIMENTAL:
        entry = _parse_ini(DESKTOP / "wayland-sessions" / f"hornero-{slug}.desktop")["Desktop Entry"]
        portal = DESKTOP / "xdg-desktop-portal" / f"{entry['DesktopNames'].rstrip(';').lower()}-portals.conf"
        assert portal.is_file(), f"{slug}: DesktopNames has no matching portals.conf"


def test_clean_room_no_foreign_identifiers() -> None:
    new_trees = [DESKTOP / d for d in ("mango", "sway", "scroll", "miracle-wm", "labwc", "wayland-sessions")]
    for tree in new_trees:
        for path in tree.rglob("*"):
            if not path.is_file():
                continue
            lowered = path.read_text(encoding="utf-8").lower()
            for ident in FORBIDDEN_IDENTIFIERS:
                assert ident not in lowered, f"{path} carries foreign identifier {ident!r}"


def test_wiring_materialize_profile_pkgbuild() -> None:
    materialize = (ROOT / "scripts" / "materialize.sh").read_text(encoding="utf-8")
    profile = (ROOT / "profiles" / "base" / "profile.toml").read_text(encoding="utf-8")
    pkgbuild = (ROOT / "packaging" / "PKGBUILD").read_text(encoding="utf-8")
    for slug, (dir_name, _main, _tryexec, _names) in EXPERIMENTAL.items():
        assert f'install_dir "desktop/{dir_name}"' in materialize, slug
        assert f'desktop/xdg-desktop-portal/{slug}-portals.conf' in materialize, slug
        assert f'source = "desktop/{dir_name}"' in profile, slug
    assert 'install_dir "desktop/wayland-sessions"' in materialize
    assert "usr/share/wayland-sessions" in pkgbuild
    assert "xdg-desktop-portal-wlr" in pkgbuild
