#!/usr/bin/env python3
"""Unit tests for the Hornero Signal renderers (lib/hornero/signal_render.py)."""

from __future__ import annotations

import configparser
import copy
import json
import re
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "lib" / "hornero"))

import signal_render as sr  # noqa: E402
import signal_theme as st  # noqa: E402

NIGHT = ROOT / "profiles/themes/hornero-signal-night/theme.json"


def night() -> dict:
    return json.loads(NIGHT.read_text(encoding="utf-8"))


class SignalRenderTests(unittest.TestCase):
    def test_terminal_formats_map_from_signal_roles(self) -> None:
        theme = night()
        p, term = theme["palette"], theme["terminal"]
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            outputs = {
                "kitty": root / "kitty/colors.conf",
                "alacritty": root / "alacritty/hornero-colors.toml",
                "ghostty": root / "ghostty/themes/Hornero Dynamic",
                "witty": root / "witty/themes/Hornero Dynamic",
                "btop": root / "btop/themes/Hornero Dynamic.theme",
                "cava": root / "cava/themes/Hornero Dynamic",
            }
            written = sr.render_outputs(theme, outputs)
            self.assertEqual(set(written), {str(p_) for p_ in outputs.values()})

            kitty = outputs["kitty"].read_text(encoding="utf-8")
            self.assertIn(f"background {p['base']}", kitty)
            self.assertIn(f"foreground {p['ink']}", kitty)
            self.assertIn(f"cursor {p['signal']}", kitty)
            self.assertIn(f"selection_background {p['cueWell']}", kitty)
            self.assertEqual([f"color{i} {term[i]}" for i in range(16)],
                             [line for line in kitty.splitlines() if re.match(r"color\d+ ", line)])

            alacritty = tomllib.loads(outputs["alacritty"].read_text(encoding="utf-8"))
            self.assertEqual(alacritty["colors"]["primary"]["background"], p["base"])
            self.assertEqual(alacritty["colors"]["cursor"]["text"], p["onSignal"])
            self.assertEqual(list(alacritty["colors"]["bright"].values()), term[8:])

            ghostty = outputs["ghostty"].read_text(encoding="utf-8").splitlines()
            self.assertEqual(sum(line.startswith("palette = ") for line in ghostty), 16)
            self.assertIn(f"selection-background = {p['cueWell']}", ghostty)

            witty = outputs["witty"].read_text(encoding="utf-8").splitlines()
            self.assertEqual(witty, ghostty)

            btop = dict(re.findall(r'^theme\[([^]]+)\]="([^"]*)"$',
                                   outputs["btop"].read_text(encoding="utf-8"), re.M))
            self.assertEqual(len(btop), 42)
            self.assertEqual(btop["hi_fg"], p["signal"])
            self.assertEqual(btop["selected_bg"], p["cueWell"])

            cava = configparser.ConfigParser(interpolation=None)
            cava.read(outputs["cava"], encoding="utf-8")
            self.assertEqual(cava["color"]["gradient_count"], "4")
            self.assertEqual(cava["color"]["gradient_color_3"].strip("'"), p["signal"])

    def test_qt_gtk_hypr_and_lock_use_roles_only(self) -> None:
        theme = night()
        p = theme["palette"]
        qt = sr.render_qt6ct(theme)
        for key in ("active_colors", "inactive_colors", "disabled_colors"):
            row = re.search(rf"^{key}=(.*)$", qt, re.M).group(1).split(", ")
            self.assertEqual(len(row), 22)
        active = re.search(r"^active_colors=(.*)$", qt, re.M).group(1).split(", ")
        self.assertEqual(active[sr.QT_ROLES.index("Highlight")], "#ff" + p["cue"][1:].lower())
        self.assertEqual(active[sr.QT_ROLES.index("Accent")], "#ff" + p["signal"][1:].lower())

        # Qt 5 has no Accent role: 21 roles, otherwise identical to Qt 6.
        qt5 = sr.render_qt5ct(theme)
        for key in ("active_colors", "inactive_colors", "disabled_colors"):
            row5 = re.search(rf"^{key}=(.*)$", qt5, re.M).group(1).split(", ")
            row6 = re.search(rf"^{key}=(.*)$", qt, re.M).group(1).split(", ")
            self.assertEqual(len(row5), 21)
            self.assertEqual(row5, row6[:21])
        self.assertIn("qt5ct colour scheme", qt5)

        block = sr.gtk_palette_block(theme)
        for role in st.ROLES:
            self.assertIn(p[role], block)
        self.assertIn(f"@define-color hs_rule_strong {p['ruleStrong']};", block)
        recolor = sr.render_recolor(theme, "Hornero-Signal")
        self.assertIn(f"@define-color accent_bg_color {p['signal']};", recolor)

        hypr = sr.render_hyprland(theme)
        self.assertIn(f'active_border = "rgba({p["signal"][1:].lower()}ee)"', hypr)
        lock = sr.render_hyprlock_colors(theme)
        self.assertNotIn("{", lock)
        self.assertIn(f"$hs_ink = rgba({p['ink'][1:].lower()}ff)", lock)

    def test_live_scheme_round_trip(self) -> None:
        theme = night()
        with tempfile.TemporaryDirectory() as temporary:
            scheme = Path(temporary) / "signal/scheme.json"
            self.assertEqual(sr.main(["--theme", str(NIGHT), "--scheme-output", str(scheme)]), 0)
            doc = json.loads(scheme.read_text(encoding="utf-8"))
            self.assertEqual(doc, {"schemaVersion": 2, "id": theme["id"], "mode": "dark",
                                   "palette": theme["palette"], "terminal": theme["terminal"]})
            # The live scheme itself is valid renderer input (hyprlock refresh path).
            out = Path(temporary) / "lock.conf"
            self.assertEqual(sr.main(["--theme", str(scheme), "--hyprlock-output", str(out)]), 0)
            self.assertTrue(out.read_text(encoding="utf-8").strip())

    def test_invalid_theme_writes_no_partial_outputs(self) -> None:
        theme = night()
        broken = copy.deepcopy(theme)
        broken["palette"]["onSignal"] = broken["palette"]["signal"]
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "broken.json"
            source.write_text(json.dumps(broken), encoding="utf-8")
            kitty, alacritty = root / "kitty.conf", root / "alacritty.toml"
            rc = sr.main(["--theme", str(source), "--kitty-output", str(kitty),
                          "--alacritty-output", str(alacritty)])
            self.assertEqual(rc, 1)
            self.assertFalse(kitty.exists())
            self.assertFalse(alacritty.exists())

    def test_new_compositors_map_from_signal_roles(self) -> None:
        theme = night()
        p = theme["palette"]
        mango = sr.render_mango(theme)
        self.assertIn(f"focuscolor=0x{p['signal'][1:].lower()}ff", mango)
        self.assertIn(f"rootcolor=0x{p['ground'][1:].lower()}ff", mango)
        self.assertIn(f"urgentcolor=0x{p['alert'][1:].lower()}ff", mango)
        sway = sr.render_sway(theme)
        self.assertIn(f"client.focused {p['signal']} {p['panel']} {p['ink']}", sway)
        self.assertEqual(sr.render_scroll(theme), sway)
        # Miracle/labwc patches preserve non-colour content.
        yaml_in = 'border:\n  focus_color: "0x000000EE"\n  color: "0x111111CC"\nstartup_apps: []\n'
        patched = sr.patch_miracle_yaml(yaml_in, theme)
        self.assertIn(f'focus_color: "0x{p["signal"][1:].upper()}EE"', patched)
        self.assertIn("startup_apps", patched)
        rc_in = '<openbox_config><theme><window><active><borderColor>#000000</borderColor><titleColor>#111111</titleColor><titleBgColor>#222222</titleBgColor></active><inactive><borderColor>#000000</borderColor><titleColor>#111111</titleColor><titleBgColor>#222222</titleBgColor></inactive></window></theme><keyboard><keybind key="W-x"/></keyboard></openbox_config>'
        patched_rc = sr.patch_labwc_rc(rc_in, theme)
        self.assertIn(f"<borderColor>{p['signal']}</borderColor>", patched_rc)
        self.assertIn('key="W-x"', patched_rc)
        # CLI writes mango/sway/scroll/niri atomically via render_outputs.
        import tempfile as _tf
        with _tf.TemporaryDirectory() as td:
            root = Path(td)
            outs = {
                "mango": root / "mango.conf",
                "sway": root / "sway.conf",
                "scroll": root / "scroll.conf",
                "niri": root / "colors-niri.kdl",
            }
            sr.render_outputs(theme, outs)
            self.assertIn("focuscolor=", outs["mango"].read_text())
            niri = outs["niri"].read_text(encoding="utf-8")
            self.assertIn(f'active-color "{p["signal"]}"', niri)
            self.assertIn(f'inactive-color "{p["rule"]}"', niri)
            self.assertIn(f'urgent-color "{p["alert"]}"', niri)

    def test_personality_rendering_hyprland_hyprlock_kitty_and_gtk(self) -> None:
        import shutil
        import subprocess

        theme = night()
        personalities_file = ROOT / "profiles/personalities/personalities.json"
        kawaii = sr.resolve_personality("kawaii", personalities_file)
        arcade = sr.resolve_personality("arcade", personalities_file)

        lock_default = sr.render_hyprlock_colors(theme)
        self.assertIn("$hs_rounding = 3", lock_default)
        self.assertIn("$hs_border_size = 1", lock_default)

        lock_kawaii = sr.render_hyprlock_colors(theme, personality=kawaii)
        self.assertIn("$hs_rounding = 16", lock_kawaii)
        self.assertIn("$hs_border_size = 2", lock_kawaii)

        kitty_kawaii = sr.render_kitty(theme, personality=kawaii)
        self.assertIn("window_padding_width 18", kitty_kawaii)

        hypr_lua = sr.render_appearance_hyprland("kawaii", kawaii)
        self.assertIn("rounding = 18,", hypr_lua)
        self.assertIn("rounding_power = 2.4,", hypr_lua)
        self.assertIn('local anim_mod = "animations-kawaii.lua"', hypr_lua)

        gtk_css = sr.render_gtk_personality_css("kawaii", kawaii)
        self.assertIn("border-radius: 18px;", gtk_css)
        self.assertIn("border-radius: 999px;", gtk_css)
        self.assertIn("color-mix(in srgb, @accent_color 28%, transparent)", gtk_css)

        gtk_signal = sr.render_gtk_personality_css("signal", sr.resolve_personality("signal", personalities_file))
        self.assertNotIn("color-mix", gtk_signal)

        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            hypr_out = root / "appearance-hyprland.lua"
            gtk_out = root / "hornero-personality.css"
            lock_out = root / "colors-hyprlock.conf"
            kitty_out = root / "hornero-colors.conf"
            niri_out = root / "colors-niri.kdl"
            rc = sr.main([
                "--theme", str(NIGHT),
                "--personality", "arcade",
                "--personalities-file", str(personalities_file),
                "--hyprland-appearance-output", str(hypr_out),
                "--gtk-personality-output", str(gtk_out),
                "--hyprlock-output", str(lock_out),
                "--kitty-output", str(kitty_out),
                "--niri-output", str(niri_out),
            ])
            self.assertEqual(rc, 0)
            self.assertIn("rounding = 0,", hypr_out.read_text(encoding="utf-8"))
            self.assertIn('local anim_mod = "animations-cyberpunk.lua"', hypr_out.read_text(encoding="utf-8"))
            self.assertIn("$hs_rounding = 0", lock_out.read_text(encoding="utf-8"))
            self.assertIn("$hs_border_size = 2", lock_out.read_text(encoding="utf-8"))
            self.assertIn("window_padding_width 10", kitty_out.read_text(encoding="utf-8"))
            self.assertIn("border-width: 2px;", gtk_out.read_text(encoding="utf-8"))
            self.assertIn("focus-ring {", niri_out.read_text(encoding="utf-8"))
            luac = shutil.which("luac")
            if luac:
                res = subprocess.run([luac, "-p", str(hypr_out)], capture_output=True, text=True)
                self.assertEqual(res.returncode, 0, res.stderr)

            # Unknown personality fails atomically without writing outputs.
            bad_out = root / "bad-lock.conf"
            rc_bad = sr.main([
                "--theme", str(NIGHT),
                "--personality", "nonexistent",
                "--hyprlock-output", str(bad_out),
            ])
            self.assertEqual(rc_bad, 1)
            self.assertFalse(bad_out.exists())
        self.assertEqual(arcade["hyprlock"]["rounding"], 0)


if __name__ == "__main__":
    unittest.main()
