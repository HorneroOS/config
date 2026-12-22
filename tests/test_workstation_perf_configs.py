"""Workstation performance, sysctl audit, SCX profiles, and CachyOS pacman contracts."""
from __future__ import annotations

import re
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

CANONICAL_PERF_PROFILES = {
    "balanced",
    "performance",
    "development",
    "studio",
    "gaming",
    "competitive-gaming",
    "battery",
}


def test_sysctl_every_setting_documented_with_measurement_tradeoff_and_restore():
    sysctl_path = ROOT / "system/sysctl.d/99-hornero-workstation.conf"
    lines = sysctl_path.read_text(encoding="utf-8").splitlines()
    entries = []
    block_comments: list[str] = []
    for raw in lines:
        s = raw.strip()
        if not s:
            block_comments = []
            continue
        if s.startswith("#"):
            block_comments.append(s)
            continue
        m = re.fullmatch(r"([a-z0-9_.-]+)\s*=\s*(\S+)", s)
        assert m, f"unexpected sysctl syntax: {raw}"
        comment_blob = "\n".join(block_comments).lower()
        assert "measurement:" in comment_blob, f"{m.group(1)} missing Measurement comment"
        assert "tradeoff:" in comment_blob, f"{m.group(1)} missing Tradeoff comment"
        assert "restore" in comment_blob and "sysctl -w" in comment_blob, (
            f"{m.group(1)} missing runtime sysctl -w restore command"
        )
        entries.append((m.group(1), m.group(2)))
        block_comments = []
    assert len(entries) == 9


def test_scx_profiles_cover_seven_canonical_modes_without_conflicts():
    profiles_doc = tomllib.loads((ROOT / "system/scx/profiles.toml").read_text(encoding="utf-8"))
    loader_doc = tomllib.loads((ROOT / "system/scx/scx_loader.toml").read_text(encoding="utf-8"))

    assert profiles_doc["preferred_manager"] == "scx_loader.service"
    assert profiles_doc["native_fallback"] == "eevdf"
    assert "scx.service" in profiles_doc["mutually_exclusive_services"]
    assert "scx_loader.service" in profiles_doc["mutually_exclusive_services"]
    assert "ananicy-cpp.service" in profiles_doc["mutually_exclusive_services"]

    profiles = profiles_doc["profiles"]
    assert set(profiles) == CANONICAL_PERF_PROFILES
    defaults = [pid for pid, p in profiles.items() if p.get("default")]
    assert defaults == ["balanced"]

    for pid, p in profiles.items():
        sched = p["scx_scheduler"]
        assert sched in loader_doc["scheds"], f"{pid} references unknown scx_loader sched {sched}"
        assert p["scx_mode"] in {"Auto", "Gaming", "LowLatency", "PowerSave", "Server"}
        assert p["power_profile"] in {"balanced", "performance", "power-saver"}

    # Neither preset may enable conflicting scheduler services simultaneously.
    preset_text = (ROOT / "system/systemd-preset/90-hornero-workstation.preset").read_text(encoding="utf-8")
    assert "enable scx.service" not in preset_text
    assert "enable ananicy-cpp.service" not in preset_text


def test_cachyos_pacman_three_levels_preserve_siglevel_and_arch_userspace():
    pacman_dir = ROOT / "system/pacman"
    policy = tomllib.loads((pacman_dir / "cachyos-policy.toml").read_text(encoding="utf-8"))

    assert policy["sig_level"] == "Required DatabaseOptional"
    assert policy["keyring"]["package"] == "cachyos-keyring"
    assert len(policy["keyring"]["master_fingerprint"]) == 40
    assert "chaotic-aur" in policy["conflicting_repos"]

    levels = policy["levels"]
    assert set(levels) == {"level1", "level2", "level3"}
    assert levels["level1"]["replaces_arch_userspace"] is False
    assert levels["level2"]["replaces_arch_userspace"] is False
    assert levels["level3"]["replaces_arch_userspace"] is True
    assert levels["level3"]["requires_isa_probe"] is True
    assert levels["level3"]["requires_snapshot_plan"] is True

    for lvl_name, lvl in levels.items():
        assert lvl["default_enabled"] is False, f"{lvl_name} must not be enabled by default"
        assert lvl["requires_confirmation"] is True
        tmpl = (pacman_dir / lvl["template"]).read_text(encoding="utf-8")
        assert "SigLevel = Required DatabaseOptional" in tmpl
        assert "TrustAll" not in tmpl
        assert "SigLevel = Never" not in tmpl
        assert "SigLevel = Optional" not in tmpl
        if lvl_name in {"level1", "level2"}:
            assert "BELOW [core], [extra], and [multilib]" in tmpl
        else:
            assert "EXPLICIT OPT-IN ONLY" in tmpl


def test_hypridle_honors_wayland_dbus_and_systemd_inhibitors():
    hypridle = (ROOT / "desktop/hypr/hypridle.conf").read_text(encoding="utf-8")
    for key in ("ignore_dbus_inhibit", "ignore_systemd_inhibit", "ignore_wayland_inhibit"):
        assert re.search(rf"(?m)^\s*{key}\s*=\s*false\b", hypridle), (
            f"hypridle.conf missing {key} = false"
        )
    assert not re.search(r"(?m)^\s*ignore_inhibit\s*=\s*true\b", hypridle)
    autostart = (ROOT / "desktop/hypr/hyprland.lua.d/autostart.lua").read_text(encoding="utf-8")
    assert "hypridle" in autostart


def test_arch_python_pacman_hooks_are_guarded_and_non_failing():
    hooks_dir = ROOT / "system/pacman/hooks"
    for name, tool in (
        ("uv-tools-reinstall.hook", "uv"),
        ("pipx-reinstall.hook", "pipx"),
    ):
        text = (hooks_dir / name).read_text(encoding="utf-8")
        assert "[Trigger]" in text
        assert "[Action]" in text
        assert "Target = python" in text
        assert "When = PostTransaction" in text
        assert f"command -v {tool}" in text
        assert "|| true" in text
