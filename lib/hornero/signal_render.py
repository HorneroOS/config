#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Render native application themes from one Hornero Signal theme.

Every renderer maps from schema-v2 roles only (RFC 0001 §3): no wallpaper
synthesis, no Material roles. The repository generator
(scripts/generate-appearance.py) uses these functions for the shipped
static files; the apply pipeline (apply-appearance.sh) uses the CLI below
to refresh the user's "Hornero Dynamic" copies when a theme is applied.

    python3 signal_render.py --theme <theme.json|scheme.json> \
        [--personality <id>] [--personalities-file P] \
        [--kitty-output P] [--alacritty-output P] [--ghostty-output P] \
        [--witty-output P] [--btop-output P] [--cava-output P] \
        [--hyprland-output P] [--hyprlock-output P] [--niri-output P] \
        [--hyprland-appearance-output P] [--gtk-personality-output P] \
        [--scheme-output P]

Input may be a theme pack (profiles/themes/<id>/theme.json) or the live
scheme document; both carry `id`, `mode`, `palette` and `terminal`.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import signal_theme as st  # noqa: E402

ANSI_NAMES = ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white")
FONT_SANS = "IBM Plex Sans"
FONT_MONO = "IBM Plex Mono"
FONT_DISPLAY = "IBM Plex Sans Condensed"


def _p(theme: dict, role: str) -> str:
    palette = theme["palette"]
    if role not in palette and role in st.OPTIONAL_ROLES:
        return palette[st.OPTIONAL_ROLES[role]]
    return palette[role]


def _t(theme: dict, index: int) -> str:
    return theme["terminal"][index]


def _header(theme: dict, comment: str = "#") -> str:
    return (
        f"{comment} Hornero Signal palette for {theme['id']} — GENERATED from schema-v2 roles\n"
        f"{comment} (lib/hornero/signal_render.py); do not hand-edit."
    )


def _rgba(hex_color: str, alpha: int) -> str:
    return f"rgba({hex_color.lstrip('#').lower()}{alpha:02x})"


def _css_rgba(hex_color: str, alpha: float) -> str:
    h = hex_color.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return f"rgba({r}, {g}, {b}, {alpha:.2f})"


def load_personalities(path: str | Path | None = None) -> dict:
    """Load canonical visual personalities JSON from explicit, XDG, system, or repo paths."""
    candidates: list[Path] = []
    if path is not None:
        candidates.append(Path(path))
    else:
        env_path = os.environ.get("HORNERO_PERSONALITIES_FILE")
        if env_path:
            candidates.append(Path(env_path))
        xdg_data = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local" / "share")
        candidates.append(Path(xdg_data) / "hornero" / "personalities" / "personalities.json")
        candidates.append(Path("/usr/share/hornero/personalities/personalities.json"))
        candidates.append(Path(__file__).resolve().parents[2] / "profiles" / "personalities" / "personalities.json")
    for candidate in candidates:
        if candidate.is_file():
            doc = json.loads(candidate.read_text(encoding="utf-8"))
            if isinstance(doc, dict) and isinstance(doc.get("personalities"), dict):
                return doc["personalities"]
            raise ValueError(f"malformed personalities document: {candidate}")
    raise FileNotFoundError("personalities.json not found")


def resolve_personality(personality_id: str, path: str | Path | None = None) -> dict:
    profiles = load_personalities(path)
    if personality_id not in profiles:
        raise ValueError(f"unknown personality: {personality_id}")
    return profiles[personality_id]


# --- terminals ------------------------------------------------------------------

def render_kitty(theme: dict, personality: dict | None = None) -> str:
    lines = [
        _header(theme),
        f"background {_p(theme, 'base')}",
        f"foreground {_p(theme, 'ink')}",
        f"cursor {_p(theme, 'signal')}",
        f"cursor_text_color {_p(theme, 'onSignal')}",
        f"selection_background {_p(theme, 'cueWell')}",
        f"selection_foreground {_p(theme, 'onCueWell')}",
        f"url_color {_p(theme, 'cue')}",
        f"active_border_color {_p(theme, 'signal')}",
        f"inactive_border_color {_p(theme, 'rule')}",
        f"active_tab_foreground {_p(theme, 'ink')}",
        f"active_tab_background {_p(theme, 'raised')}",
        f"inactive_tab_foreground {_p(theme, 'inkMuted')}",
        f"inactive_tab_background {_p(theme, 'base')}",
        f"tab_bar_background {_p(theme, 'ground')}",
        f"mark1_background {_p(theme, 'signal')}",
        f"mark1_foreground {_p(theme, 'onSignal')}",
    ]
    lines.extend(f"color{i} {_t(theme, i)}" for i in range(16))
    if personality is not None:
        pad = personality["kitty"]["window_padding_width"]
        lines.append(f"window_padding_width {pad}")
    return "\n".join(lines) + "\n"


def render_alacritty(theme: dict) -> str:
    lines = [
        _header(theme),
        "[colors.primary]",
        f'background = "{_p(theme, "base")}"',
        f'foreground = "{_p(theme, "ink")}"',
        "",
        "[colors.cursor]",
        f'cursor = "{_p(theme, "signal")}"',
        f'text = "{_p(theme, "onSignal")}"',
        "",
        "[colors.selection]",
        f'background = "{_p(theme, "cueWell")}"',
        f'text = "{_p(theme, "onCueWell")}"',
    ]
    for group, start in (("normal", 0), ("bright", 8)):
        lines.extend(("", f"[colors.{group}]"))
        lines.extend(f'{name} = "{_t(theme, start + i)}"' for i, name in enumerate(ANSI_NAMES))
    return "\n".join(lines) + "\n"


def render_ghostty(theme: dict) -> str:
    lines = [_header(theme)]
    lines.extend(f"palette = {i}={_t(theme, i)}" for i in range(16))
    lines.extend((
        f"background = {_p(theme, 'base')}",
        f"foreground = {_p(theme, 'ink')}",
        f"cursor-color = {_p(theme, 'signal')}",
        f"cursor-text = {_p(theme, 'onSignal')}",
        f"selection-background = {_p(theme, 'cueWell')}",
        f"selection-foreground = {_p(theme, 'onCueWell')}",
    ))
    return "\n".join(lines) + "\n"


def render_witty(theme: dict) -> str:
    return render_ghostty(theme)


def render_btop(theme: dict) -> str:
    """btop's 42 native theme keys from Signal roles (meters read as VU)."""
    p = lambda role: _p(theme, role)  # noqa: E731
    values = {
        "main_bg": "",
        "main_fg": p("ink"),
        "title": p("ink"),
        "hi_fg": p("signal"),
        "selected_bg": p("cueWell"),
        "selected_fg": p("onCueWell"),
        "inactive_fg": p("inkFaint"),
        "graph_text": p("inkMuted"),
        "meter_bg": p("sunken"),
        "proc_misc": p("cue"),
        "cpu_box": p("ruleStrong"),
        "mem_box": p("ruleStrong"),
        "net_box": p("ruleStrong"),
        "proc_box": p("ruleStrong"),
        "div_line": p("rule"),
        "temp_start": p("phosphor"),
        "temp_mid": p("signal"),
        "temp_end": p("alert"),
        "cpu_start": p("phosphor"),
        "cpu_mid": p("signal"),
        "cpu_end": p("alert"),
        "free_start": p("phosphorWell"),
        "free_mid": p("phosphor"),
        "free_end": p("phosphor"),
        "cached_start": p("cueWell"),
        "cached_mid": p("cue"),
        "cached_end": p("cue"),
        "available_start": p("phosphorWell"),
        "available_mid": p("phosphor"),
        "available_end": p("cue"),
        "used_start": p("signalWell"),
        "used_mid": p("signal"),
        "used_end": p("alert"),
        "download_start": p("cueWell"),
        "download_mid": p("cue"),
        "download_end": p("ink"),
        "upload_start": p("signalWell"),
        "upload_mid": p("signal"),
        "upload_end": p("ink"),
        "process_start": p("phosphor"),
        "process_mid": p("signal"),
        "process_end": p("alert"),
    }
    lines = [_header(theme)]
    lines.extend(f'theme[{name}]="{value}"' for name, value in values.items())
    return "\n".join(lines) + "\n"


def render_cava(theme: dict) -> str:
    values = (
        ("background", f"'{_p(theme, 'base')}'"),
        ("foreground", f"'{_p(theme, 'ink')}'"),
        ("gradient", "1"),
        ("gradient_count", "4"),
        ("gradient_color_1", f"'{_p(theme, 'phosphor')}'"),
        ("gradient_color_2", f"'{_p(theme, 'cue')}'"),
        ("gradient_color_3", f"'{_p(theme, 'signal')}'"),
        ("gradient_color_4", f"'{_p(theme, 'alert')}'"),
    )
    lines = [_header(theme), "[color]", *(f"{k} = {v}" for k, v in values)]
    return "\n".join(lines) + "\n"


# --- Qt (qt6ct [ColorScheme]) --------------------------------------------------

# QPalette::ColorRole order (Qt 6): index == enum value, 22 roles.
QT_ROLES = (
    "WindowText", "Button", "Light", "Midlight", "Dark", "Mid",
    "Text", "BrightText", "ButtonText", "Base", "Window", "Shadow",
    "Highlight", "HighlightedText", "Link", "LinkVisited",
    "AlternateBase", "NoRole", "ToolTipBase", "ToolTipText",
    "PlaceholderText", "Accent",
)


def _argb(hex_color: str, alpha: int = 0xFF) -> str:
    return f"#{alpha:02x}{hex_color.lstrip('#').lower()}"


def render_qt6ct(theme: dict, toolkit: str = "qt6ct") -> str:
    """Selection is the celeste cue; Accent (checked/primary) is the signal.

    ``toolkit="qt5ct"`` drops the Qt 6.6+ Accent role (Qt 5 has 21 roles).
    """
    dark = theme["mode"] == "dark"
    p = lambda role: _p(theme, role)  # noqa: E731
    active = {
        "WindowText": p("ink"),
        "Button": p("raised"),
        "Light": p("lifted"),
        "Midlight": st.mix(p("raised"), p("lifted"), 0.5),
        "Dark": p("sunken"),
        "Mid": p("ruleStrong"),
        "Text": p("ink"),
        "BrightText": "#FFFFFF" if dark else "#000000",
        "ButtonText": p("ink"),
        "Base": p("sunken"),
        "Window": p("base"),
        "Shadow": p("shadow"),
        "Highlight": p("cue"),
        "HighlightedText": p("onCue"),
        "Link": p("cue"),
        "LinkVisited": p("inkMuted"),
        "AlternateBase": p("panel"),
        "NoRole": "#000000",
        "ToolTipBase": p("lifted"),
        "ToolTipText": p("ink"),
        "PlaceholderText": p("inkMuted"),
        "Accent": p("signal"),
    }
    disabled = dict(active)
    for role in ("WindowText", "Text", "ButtonText", "HighlightedText", "PlaceholderText"):
        disabled[role] = p("inkFaint")
    disabled["Highlight"] = p("cueWell")
    disabled["Accent"] = p("signalWell")

    roles = QT_ROLES if toolkit == "qt6ct" else QT_ROLES[:-1]

    def row(values: dict) -> str:
        return ", ".join(_argb(values[r]) for r in roles)

    lines = [
        f"; {toolkit} colour scheme for {theme['id']} — GENERATED from schema-v2 roles",
        "; (lib/hornero/signal_render.py via scripts/generate-appearance.py).",
        f"; Default wallpaper: {theme.get('defaultWallpaper', '')}.",
        "; Roles follow QPalette::ColorRole order. Selection = cue, Accent = signal.",
        "[ColorScheme]",
        f"active_colors={row(active)}",
        f"inactive_colors={row(active)}",
        f"disabled_colors={row(disabled)}",
    ]
    return "\n".join(lines) + "\n"


def render_qt5ct(theme: dict) -> str:
    return render_qt6ct(theme, "qt5ct")


# --- GTK ------------------------------------------------------------------------

def _snake(role: str) -> str:
    out = ""
    for ch in role:
        out += f"_{ch.lower()}" if ch.isupper() else ch
    return out


def gtk_palette_block(theme: dict) -> str:
    p = lambda role: _p(theme, role)  # noqa: E731
    toward = "#FFFFFF" if theme["mode"] == "dark" else "#000000"
    derived = {
        "hs_signal_hover": st.mix(p("signal"), toward, 0.12),
        "hs_signal_active": st.mix(p("signal"), p("base"), 0.18),
        "hs_alert_hover": st.mix(p("alert"), toward, 0.12),
    }
    named = {
        # GTK 3 named colours many apps read directly.
        "theme_bg_color": p("base"),
        "theme_fg_color": p("ink"),
        "theme_base_color": p("panel"),
        "theme_text_color": p("ink"),
        "theme_selected_bg_color": p("cue"),
        "theme_selected_fg_color": p("onCue"),
        "theme_tooltip_bg_color": p("lifted"),
        "theme_tooltip_fg_color": p("ink"),
        "theme_unfocused_bg_color": p("base"),
        "theme_unfocused_fg_color": p("inkMuted"),
        "theme_unfocused_base_color": p("panel"),
        "theme_unfocused_text_color": p("inkMuted"),
        "theme_unfocused_selected_bg_color": p("cueWell"),
        "theme_unfocused_selected_fg_color": p("onCueWell"),
        "insensitive_bg_color": p("panel"),
        "insensitive_fg_color": p("inkFaint"),
        "insensitive_base_color": p("panel"),
        "borders": p("ruleStrong"),
        "unfocused_borders": p("rule"),
        "warning_color": p("signal"),
        "error_color": p("alert"),
        "success_color": p("phosphor"),
    }
    lines = [f"/* ---- Palette: profiles/themes/{theme['id']}/theme.json (schema v2) ---- */"]
    lines.extend(f"@define-color hs_{_snake(r)} {p(r)};" for r in (*st.ROLES, *st.OPTIONAL_ROLES))
    lines.extend(f"@define-color {k} {v};" for k, v in derived.items())
    lines.extend(f"@define-color {k} {v};" for k, v in named.items())
    return "\n".join(lines) + "\n"


def render_gtk_css(theme: dict, widget_css: str, tree: str) -> str:
    head = (
        f"/* {tree} — Hornero Signal GTK 3 + GTK 4 theme (MIT, HorneroOS).\n"
        " * GENERATED by scripts/generate-appearance.py from\n"
        f" * profiles/themes/{theme['id']}/theme.json and desktop/gtk-theme/src/signal.css;\n"
        " * do not hand-edit. */\n\n"
    )
    return head + gtk_palette_block(theme) + "\n" + widget_css


def render_recolor(theme: dict, tree: str) -> str:
    """libadwaita public-palette redefinition (no widget rules)."""
    p = lambda role: _p(theme, role)  # noqa: E731
    pairs = (
        ("accent_bg_color", p("signal")),
        ("accent_fg_color", p("onSignal")),
        ("accent_color", p("signal")),
        ("destructive_bg_color", p("alert")),
        ("destructive_fg_color", p("onAlert")),
        ("destructive_color", p("alert")),
        ("success_bg_color", p("phosphor")),
        ("success_fg_color", p("onPhosphor")),
        ("success_color", p("phosphor")),
        ("warning_bg_color", p("signal")),
        ("warning_fg_color", p("onSignal")),
        ("warning_color", p("signal")),
        ("error_bg_color", p("alert")),
        ("error_fg_color", p("onAlert")),
        ("error_color", p("alert")),
        ("window_bg_color", p("base")),
        ("window_fg_color", p("ink")),
        ("view_bg_color", p("panel")),
        ("view_fg_color", p("ink")),
        ("headerbar_bg_color", p("base")),
        ("headerbar_fg_color", p("ink")),
        ("headerbar_border_color", p("rule")),
        ("sidebar_bg_color", p("sunken")),
        ("sidebar_fg_color", p("ink")),
        ("card_bg_color", p("panel")),
        ("card_fg_color", p("ink")),
        ("dialog_bg_color", p("panel")),
        ("dialog_fg_color", p("ink")),
        ("popover_bg_color", p("panel")),
        ("popover_fg_color", p("ink")),
        ("thumbnail_bg_color", p("raised")),
        ("thumbnail_fg_color", p("ink")),
    )
    head = (
        f"/* {tree} libadwaita recolouring — GENERATED from schema-v2 roles of\n"
        f" * profiles/themes/{theme['id']}/theme.json (scripts/generate-appearance.py).\n"
        " * Installed as ~/.config/gtk-4.0/gtk.css; public named colours only. */\n"
    )
    return head + "\n".join(f"@define-color {k} {v};" for k, v in pairs) + "\n"


def render_index_theme(theme: dict, tree: str) -> str:
    return (
        "[Desktop Entry]\n"
        "Type=X-GNOME-Metatheme\n"
        f"Name={tree}\n"
        f"Comment=Hornero Signal GTK theme generated from {theme['id']}\n"
        "Encoding=UTF-8\n"
        "\n"
        "[X-GNOME-Metatheme]\n"
        f"GtkTheme={tree}\n"
        f"MetacityTheme={tree}\n"
        f"IconTheme={theme['iconTheme']}\n"
        "CursorTheme=elementary\n"
        "ButtonLayout=close,minimize,maximize:\n"
    )


# --- Hyprland + hyprlock --------------------------------------------------------

def hyprland_table(theme: dict) -> str:
    """Lua table literal for hl.config(): 1 px matte borders, signal = active."""
    p = lambda role: _p(theme, role)  # noqa: E731
    return (
        "{\n"
        "\tgeneral = {\n"
        "\t\tcol = {\n"
        f'\t\t\tactive_border = "{_rgba(p("signal"), 0xEE)}",\n'
        f'\t\t\tinactive_border = "{_rgba(p("rule"), 0xCC)}",\n'
        "\t\t},\n"
        "\t},\n"
        "\tgroup = {\n"
        "\t\tcol = {\n"
        f'\t\t\tborder_active = "{_rgba(p("signal"), 0xEE)}",\n'
        f'\t\t\tborder_inactive = "{_rgba(p("ruleStrong"), 0xAA)}",\n'
        f'\t\t\tborder_locked_active = "{_rgba(p("cue"), 0xEE)}",\n'
        f'\t\t\tborder_locked_inactive = "{_rgba(p("cueWell"), 0xAA)}",\n'
        "\t\t},\n"
        "\t\tgroupbar = {\n"
        "\t\t\tcol = {\n"
        f'\t\t\t\tactive = "{_rgba(p("signal"), 0xEE)}",\n'
        f'\t\t\t\tinactive = "{_rgba(p("raised"), 0xEE)}",\n'
        f'\t\t\t\tlocked_active = "{_rgba(p("cue"), 0xEE)}",\n'
        f'\t\t\t\tlocked_inactive = "{_rgba(p("cueWell"), 0xEE)}",\n'
        "\t\t\t},\n"
        "\t\t},\n"
        "\t},\n"
        "\tdecoration = {\n"
        "\t\tshadow = {\n"
        f'\t\t\tcolor = "{_rgba(p("shadow"), 0x59)}",\n'
        "\t\t},\n"
        "\t},\n"
        "}"
    )


def render_hyprland(theme: dict) -> str:
    """Generated cache module loaded by smart-colors.lua on every reload."""
    return (
        _header(theme, "--") + "\n"
        "-- luacheck: globals hl\n"
        f"hl.config({hyprland_table(theme)})\n"
    )


HYPRLOCK_VARS = (
    ("hs_ground", "ground"), ("hs_sunken", "sunken"), ("hs_panel", "panel"),
    ("hs_ink", "ink"), ("hs_ink_muted", "inkMuted"), ("hs_rule_strong", "ruleStrong"),
    ("hs_signal", "signal"), ("hs_glow", "glow"), ("hs_cue", "cue"), ("hs_alert", "alert"),
)


def render_hyprlock_colors(theme: dict, personality: dict | None = None) -> str:
    """hyprlang variables only; desktop/hypr/hyprlock.conf sources this file
    before declaring its widgets, so a refresh never duplicates widgets."""
    rounding = 3
    border_size = 1
    if personality is not None:
        rounding = int(personality["hyprlock"]["rounding"])
        border_size = int(personality["hyprlock"]["border_size"])
    lines = [_header(theme)]
    lines.extend(f"${name} = {_rgba(_p(theme, role), 0xFF)}" for name, role in HYPRLOCK_VARS)
    lines.append(f"$hs_rounding = {rounding}")
    lines.append(f"$hs_border_size = {border_size}")
    return "\n".join(lines) + "\n"


def render_appearance_hyprland(personality_id: str, personality: dict) -> str:
    """Generated cache module loaded last by appearance-runtime.lua on every reload."""
    h = personality["hyprland"]
    blur = h["blur"]
    shadow = h["shadow"]
    anim = h["animation_profile"]
    anim_mod = "animations.lua" if anim == "default" else f"animations-{anim}.lua"

    def _lua_bool(val: bool) -> str:
        return "true" if val else "false"

    return (
        f"-- Hornero Visual Personality ({personality_id}) — GENERATED by lib/hornero/signal_render.py;\n"
        "-- do not hand-edit. Loaded by appearance-runtime.lua on every Hyprland reload.\n"
        "-- luacheck: globals hl\n\n"
        "hl.config({\n"
        "\tgeneral = {\n"
        f"\t\tgaps_in = {int(h['gaps_in'])},\n"
        f"\t\tgaps_out = {int(h['gaps_out'])},\n"
        f"\t\tborder_size = {int(h['border_size'])},\n"
        "\t},\n"
        "\tdecoration = {\n"
        f"\t\trounding = {int(h['rounding'])},\n"
        f"\t\trounding_power = {h['rounding_power']},\n"
        f"\t\tactive_opacity = {h['active_opacity']},\n"
        f"\t\tinactive_opacity = {h['inactive_opacity']},\n"
        f"\t\tdim_inactive = {_lua_bool(bool(h['dim_inactive']))},\n"
        f"\t\tdim_strength = {h['dim_strength']},\n"
        "\t\tblur = {\n"
        f"\t\t\tenabled = {_lua_bool(bool(blur['enabled']))},\n"
        f"\t\t\tsize = {int(blur['size'])},\n"
        f"\t\t\tpasses = {int(blur['passes'])},\n"
        f"\t\t\tvibrancy = {blur['vibrancy']},\n"
        "\t\t},\n"
        "\t\tshadow = {\n"
        f"\t\t\tenabled = {_lua_bool(bool(shadow['enabled']))},\n"
        f"\t\t\trange = {int(shadow['range'])},\n"
        f"\t\t\trender_power = {int(shadow['render_power'])},\n"
        f'\t\t\toffset = "{shadow["offset"]}",\n'
        "\t\t},\n"
        "\t},\n"
        "})\n\n"
        "do\n"
        f'\tlocal anim_mod = "{anim_mod}"\n'
        '\tlocal factory_dir = os.getenv("HORNERO_HYPR_FACTORY_DIR")\n'
        '\tlocal config_home = os.getenv("XDG_CONFIG_HOME")\n'
        '\tif not config_home or config_home == "" then\n'
        '\t\tconfig_home = (os.getenv("HOME") or "") .. "/.config"\n'
        "\tend\n"
        "\tlocal candidates = {}\n"
        '\tif factory_dir and factory_dir ~= "" then\n'
        '\t\tif factory_dir:sub(-1) ~= "/" then\n'
        '\t\t\tfactory_dir = factory_dir .. "/"\n'
        "\t\tend\n"
        "\t\ttable.insert(candidates, factory_dir .. anim_mod)\n"
        "\tend\n"
        '\ttable.insert(candidates, "/etc/xdg/hypr/hyprland.lua.d/" .. anim_mod)\n'
        '\ttable.insert(candidates, config_home .. "/hypr/hyprland.lua.d/" .. anim_mod)\n'
        "\tfor _, path in ipairs(candidates) do\n"
        "\t\tlocal chunk = loadfile(path)\n"
        "\t\tif chunk then\n"
        "\t\t\tpcall(chunk)\n"
        "\t\t\tbreak\n"
        "\t\tend\n"
        "\tend\n"
        "end\n"
    )


def render_gtk_personality_css(personality_id: str, personality: dict) -> str:
    """GTK4/libadwaita geometry overrides derived from a visual personality."""
    g = personality["gtk"]
    mix = int(g["accent_border_mix"])
    border_color = (
        f"  border-color: color-mix(in srgb, @accent_color {mix}%, transparent);\n"
        if mix > 0
        else ""
    )
    return (
        f"/* Hornero Visual Personality ({personality_id}) GTK geometry overrides —\n"
        " * GENERATED by lib/hornero/signal_render.py; do not hand-edit. */\n"
        "window,\n"
        "window.csd,\n"
        "dialog,\n"
        "messagedialog {\n"
        f"  border-radius: {int(g['window_radius'])}px;\n"
        "}\n\n"
        ".card,\n"
        "frame > border,\n"
        "popover > contents,\n"
        "menu {\n"
        f"  border-radius: {int(g['card_radius'])}px;\n"
        f"  border-width: {int(g['border_width'])}px;\n"
        f"{border_color}"
        "}\n\n"
        "entry,\n"
        "spinbutton,\n"
        "combobox,\n"
        "dropdown,\n"
        "scale trough,\n"
        "progressbar trough {\n"
        f"  border-radius: {int(g['control_radius'])}px;\n"
        f"  border-width: {int(g['border_width'])}px;\n"
        "}\n\n"
        "button {\n"
        f"  border-radius: {int(g['button_radius'])}px;\n"
        f"  border-width: {int(g['border_width'])}px;\n"
        "}\n"
    )


def render_niri(theme: dict, personality: dict | None = None) -> str:
    """Niri KDL colour fragment included optionally by desktop/niri/config.kdl."""
    p = lambda role: _p(theme, role)  # noqa: E731
    lines = [
        _header(theme, "//"),
        "layout {",
        "    focus-ring {",
        f'        active-color "{p("signal")}"',
        f'        inactive-color "{p("rule")}"',
        f'        urgent-color "{p("alert")}"',
        "    }",
        "    border {",
        f'        active-color "{p("signal")}"',
        f'        inactive-color "{p("rule")}"',
        f'        urgent-color "{p("alert")}"',
        "    }",
        "    shadow {",
        f'        color "{_css_rgba(p("ground"), 0.45)}"',
        "    }",
        "}",
    ]
    return "\n".join(lines) + "\n"


# --- New compositors (PR-COMP-4b) -------------------------------------------
# Same contract as Hyprland: schema-v2 roles only, generated header, atomic
# write via render_outputs/atomic_write. Mango/Sway/Scroll fragments are
# whole-file generated (safe to replace); Miracle/labwc live inside a full
# user config, so they use patch_* helpers that preserve non-colour content.

def _mango_hex(hex_color: str, alpha: int = 0xFF) -> str:
    return f"0x{hex_color.lstrip('#').lower()}{alpha:02x}"

def render_mango(theme: dict) -> str:
    p = lambda role: _p(theme, role)  # noqa: E731
    lines = [_header(theme),
        f"rootcolor={_mango_hex(p('ground'))}",
        f"bordercolor={_mango_hex(p('rule'))}",
        f"focuscolor={_mango_hex(p('signal'))}",
        f"maximizescreencolor={_mango_hex(p('cue'))}",
        f"urgentcolor={_mango_hex(p('alert'))}",
        f"scratchpadcolor={_mango_hex(p('cue'))}",
        f"globalcolor={_mango_hex(p('signal'))}",
        f"overlaycolor={_mango_hex(p('panel'))}"]
    return "\n".join(lines) + "\n"

def render_sway(theme: dict) -> str:
    p = lambda role: _p(theme, role)  # noqa: E731
    rows = [
        ("client.focused", p("signal"), p("panel"), p("ink"), p("signal"), p("cue")),
        ("client.focused_inactive", p("rule"), p("base"), p("inkMuted"), p("rule"), p("rule")),
        ("client.unfocused", p("rule"), p("sunken"), p("inkFaint"), p("rule"), p("rule")),
        ("client.urgent", p("alert"), p("panel"), p("ink"), p("alert"), p("alert")),
        ("client.placeholder", p("ground"), p("ground"), p("ink"), p("ground"), p("ground")),
    ]
    lines = [_header(theme), "# client.<class> <border> <background> <text> <indicator> <child_border>"]
    lines.extend(f"{cls} {b} {bg} {t} {i} {c}" for cls, b, bg, t, i, c in rows)
    lines.append(f"client.background {p('ground')}")
    return "\n".join(lines) + "\n"

def render_scroll(theme: dict) -> str:
    return render_sway(theme)

def render_miracle(theme: dict) -> str:
    """Border-only YAML fragment values (for patching, not a full config)."""
    p = lambda role: _p(theme, role)  # noqa: E731
    return (f'  focus_color: "0x{p("signal").lstrip("#").upper()}EE"\n'
            f'  color: "0x{p("rule").lstrip("#").upper()}CC"\n')

def patch_miracle_yaml(text: str, theme: dict) -> str:
    import re
    p = lambda role: _p(theme, role)  # noqa: E731
    text = re.sub(r'(?m)^(\s*focus_color:\s*)"[^"]*"', rf'\g<1>"0x{p("signal").lstrip("#").upper()}EE"', text)
    text = re.sub(r'(?m)^(\s*color:\s*)"[^"]*"', rf'\g<1>"0x{p("rule").lstrip("#").upper()}CC"', text)
    return text

def patch_labwc_rc(text: str, theme: dict) -> str:
    import re
    p = lambda role: _p(theme, role)  # noqa: E731
    # Replace only inside <window><active|inactive> blocks, preserving keybinds/rules.
    def _block(m):
        tag, body = m.group(1), m.group(2)
        vals = {"active": (p("signal"), p("ink"), p("panel")),
                "inactive": (p("rule"), p("inkFaint"), p("sunken"))}[tag]
        for tagname, val in zip(("borderColor", "titleColor", "titleBgColor"), vals):
            body = re.sub(rf"(<{tagname}>)[^<]*(</{tagname}>)", rf"\g<1>{val}\g<2>", body)
        return f"<{tag}>{body}</{tag}>"
    return re.sub(r"<(active|inactive)>(.*?)</\1>", _block, text, flags=re.S)

# --- CLI ------------------------------------------------------------------------

RENDERERS = {
    "kitty": render_kitty,
    "alacritty": render_alacritty,
    "ghostty": render_ghostty,
    "witty": render_witty,
    "btop": render_btop,
    "cava": render_cava,
    "hyprland": render_hyprland,
    "hyprlock": render_hyprlock_colors,
    "niri": render_niri,
    "mango": render_mango,
    "sway": render_sway,
    "scroll": render_scroll,
}
PERSONALITY_AWARE_RENDERERS = {"kitty", "hyprlock", "niri"}


def load_theme_or_scheme(path: str | Path) -> dict:
    doc = st.load(path)
    if "gtkTheme" in doc:
        errors = st.validate(doc)
    else:
        # A live scheme carries only id/mode/palette/terminal; validate it
        # against the same role and contrast rules.
        probe = dict(doc)
        probe.update({k: "x" for k in ("name", "gtkTheme", "iconTheme", "defaultWallpaper", "wallpaperDir")})
        probe.pop("$schema", None)
        errors = st.validate(probe)
    if errors:
        raise ValueError("; ".join(errors))
    return doc


def render_outputs(
    theme: dict,
    outputs: dict[str, str | Path | None],
    personality: dict | None = None,
) -> dict[str, str]:
    """Render every requested format first, then write all atomically."""
    written: dict[str, str] = {}
    for name, path in outputs.items():
        if path is None:
            continue
        fn = RENDERERS[name]
        if personality is not None and name in PERSONALITY_AWARE_RENDERERS:
            written[str(path)] = fn(theme, personality=personality)
        else:
            written[str(path)] = fn(theme)
    for path, contents in written.items():
        st.atomic_write(path, contents)
    return written


def main(argv: list[str]) -> int:
    import argparse

    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--theme", required=True, help="schema-v2 theme.json or live scheme.json")
    parser.add_argument("--personality", help="optional visual personality id (cozy|signal|kawaii|quiet|neo|arcade)")
    parser.add_argument("--personalities-file", help="override path to personalities.json")
    for name in RENDERERS:
        parser.add_argument(f"--{name}-output")
    parser.add_argument("--hyprland-appearance-output", help="write personality appearance-hyprland.lua")
    parser.add_argument("--gtk-personality-output", help="write personality hornero-personality.css")
    parser.add_argument("--scheme-output", help="also write the live scheme document")
    args = parser.parse_args(argv)
    outputs = {name: getattr(args, f"{name}_output") for name in RENDERERS}
    has_personality_outputs = bool(args.hyprland_appearance_output or args.gtk_personality_output)
    if not any(outputs.values()) and not args.scheme_output and not has_personality_outputs:
        parser.error("at least one output path is required")
    if has_personality_outputs and not args.personality:
        parser.error("--hyprland-appearance-output and --gtk-personality-output require --personality")
    try:
        theme = load_theme_or_scheme(args.theme)
        personality = (
            resolve_personality(args.personality, args.personalities_file)
            if args.personality
            else None
        )
        # Pre-render personality outputs before writing anything so failures stay atomic.
        extra_writes: dict[str, str] = {}
        if args.hyprland_appearance_output and personality is not None:
            extra_writes[args.hyprland_appearance_output] = render_appearance_hyprland(args.personality, personality)
        if args.gtk_personality_output and personality is not None:
            extra_writes[args.gtk_personality_output] = render_gtk_personality_css(args.personality, personality)
        written = render_outputs(theme, outputs, personality=personality)
        for path, contents in extra_writes.items():
            st.atomic_write(path, contents)
            written[path] = contents
        if args.scheme_output:
            st.atomic_write(args.scheme_output, json.dumps(st.live_scheme(theme), indent=2) + "\n")
            written[args.scheme_output] = ""
    except (OSError, ValueError, KeyError, json.JSONDecodeError) as error:
        print(f"signal-render: {error}", file=sys.stderr)
        return 1
    for path in written:
        print(f"wrote {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
