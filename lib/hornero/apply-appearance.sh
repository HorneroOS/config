# shellcheck shell=bash
# Shared appearance apply pipeline (QS-down / CLI fallback).
# A theme apply renders every native format from the theme's schema-v2
# roles (lib/hornero/signal_render.py) and writes the live Signal scheme the
# shell watches. Wallpaper changes only move the wallpaper; they never
# recolour anything (RFC 0001).

# All persisted appearance state uses the Hornero XDG roots.
HORNERO_THEMES_DIR="${HORNERO_THEMES_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/hornero/themes}"
HORNERO_SYSTEM_THEMES_DIR="${HORNERO_SYSTEM_THEMES_DIR:-/usr/share/hornero/themes}"
HORNERO_WALLPAPERS_DIR="${HORNERO_WALLPAPERS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/hornero/wallpapers}"
HORNERO_SYSTEM_WALLPAPERS_DIR="${HORNERO_SYSTEM_WALLPAPERS_DIR:-/usr/share/hornero/wallpapers}"
HORNERO_SYSTEM_LIB_DIR="${HORNERO_SYSTEM_LIB_DIR:-/usr/share/hornero/lib/hornero}"
HORNERO_SYSTEM_GTK_THEMES_DIR="${HORNERO_SYSTEM_GTK_THEMES_DIR:-/usr/share/themes}"
HORNERO_STATE_DIR="${HORNERO_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hornero}"
HORNERO_CACHE_DIR="${HORNERO_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/hornero}"
HORNERO_WALLPAPER_POINTER_FILE="${HORNERO_WALLPAPER_POINTER_FILE:-$HORNERO_STATE_DIR/wallpaper/path}"
HORNERO_SCHEME_STATE_FILE="${HORNERO_SCHEME_STATE_FILE:-$HORNERO_STATE_DIR/scheme/state.json}"
HORNERO_SIGNAL_SCHEME="${HORNERO_SIGNAL_SCHEME:-$HORNERO_STATE_DIR/signal/scheme.json}"
HORNERO_SMART_COLORS_DIR="${HORNERO_SMART_COLORS_DIR:-$HORNERO_CACHE_DIR/smart-colors}"
HORNERO_PICTURES_WALLPAPERS="${HORNERO_PICTURES_WALLPAPERS:-$HOME/Pictures/Wallpapers}"
HORNERO_HYPRLOCK_COLORS="${HORNERO_HYPRLOCK_COLORS:-$HORNERO_SMART_COLORS_DIR/colors-hyprlock.conf}"

_hornero_appearance_resolve_theme_json() {
  local id="${1:-}"
  if [[ -f "$HORNERO_THEMES_DIR/$id/theme.json" ]]; then
    printf '%s\n' "$HORNERO_THEMES_DIR/$id/theme.json"
  elif [[ -f "$HORNERO_SYSTEM_THEMES_DIR/$id/theme.json" ]]; then
    printf '%s\n' "$HORNERO_SYSTEM_THEMES_DIR/$id/theme.json"
  else
    printf '%s\n' "$HORNERO_THEMES_DIR/$id/theme.json"
  fi
}
_hornero_appearance_resolve_state_file() {
  printf '%s\n' "$HORNERO_SCHEME_STATE_FILE"
}
_hornero_appearance_pointer_for_write() {
  printf '%s\n' "$HORNERO_WALLPAPER_POINTER_FILE"
}
_hornero_appearance_resolve_lib_file() {
  local name="$1" dir
  for dir in "$HOME/.local/lib/hornero" "$HORNERO_SYSTEM_LIB_DIR" "/usr/share/hornero/lib/hornero"; do
    if [[ -f "$dir/$name" ]]; then
      printf '%s\n' "$dir/$name"
      return 0
    fi
  done
  return 1
}
_hornero_appearance_lib_dir() {
  local dir
  for dir in "$HOME/.local/lib/hornero" "$HORNERO_SYSTEM_LIB_DIR" "/usr/share/hornero/lib/hornero"; do
    if [[ -f "$dir/signal_render.py" ]]; then
      printf '%s\n' "$dir"
      return 0
    fi
  done
  return 1
}

_hornero_appearance_json_get() {
	local file="$1" key="$2" default="${3:-}"
	python3 - "$file" "$key" "$default" << 'PY'
import json, sys
path, key, default = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
except Exception:
    print(default)
    raise SystemExit(0)
val = data.get(key, default)
if isinstance(val, bool):
    print("true" if val else "false")
elif val is None:
    print(default)
else:
    print(val)
PY
}

_hornero_appearance_write_pointer() {
	local path="$1"
	local target
	target="$(_hornero_appearance_pointer_for_write)"
	mkdir -p "$(dirname "$target")"
	printf '%s\n' "$path" > "$target"
}

# Resolve gtk-application-prefer-dark from the theme mode (schema v2 has no
# separate GTK flag; an explicit legacy gtkPreferDark is still honoured).
_hornero_appearance_resolve_gtk_prefer() {
	local config_json="${1:-}"
	local dark_mode="${2:-dark}"
	local gtk_theme="${3:-}"
	local explicit=""

	if [[ -n $config_json && -f $config_json ]]; then
		explicit="$(_hornero_appearance_json_get "$config_json" gtkPreferDark "")"
	fi
	case "$explicit" in
		true | false)
			printf '%s\n' "$explicit"
			return 0
			;;
	esac

	local gtk_lc
	gtk_lc=$(printf '%s' "$gtk_theme" | tr '[:upper:]' '[:lower:]')
	case "$gtk_lc" in
		*light*)
			printf 'false\n'
			;;
		*dark*)
			printf 'true\n'
			;;
		*)
			if [[ $dark_mode == "light" ]]; then
				printf 'false\n'
			else
				printf 'true\n'
			fi
			;;
	esac
}

_hornero_appearance_resolve_theme_wallpaper() {
	local theme_id="$1"
	local wallpaper_dir="$2"
	local default_name="$3"
	local override="${4:-}"
	local candidate=""

	if [[ -n $override ]]; then
		candidate="$(readlink -f "$override" 2> /dev/null || true)"
		[[ -n ${candidate:-} && -f $candidate ]] && {
			printf '%s\n' "$candidate"
			return 0
		}
	fi

	for base in "$HORNERO_PICTURES_WALLPAPERS/$wallpaper_dir" "$HORNERO_WALLPAPERS_DIR/$wallpaper_dir" "$HORNERO_SYSTEM_WALLPAPERS_DIR/$wallpaper_dir"; do
		if [[ -n $default_name && -f $base/$default_name ]]; then
			readlink -f "$base/$default_name"
			return 0
		fi
	done

	for base in "$HORNERO_PICTURES_WALLPAPERS/$wallpaper_dir" "$HORNERO_WALLPAPERS_DIR/$wallpaper_dir" "$HORNERO_SYSTEM_WALLPAPERS_DIR/$wallpaper_dir"; do
		[[ -d $base ]] || continue
		candidate="$(
			find -L "$base" -maxdepth 1 \( -type f -o -type l \) \
				\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \
				-o -iname "*.gif" -o -iname "*.bmp" \) 2> /dev/null | sort | head -n 1 || true
		)"
		[[ -n ${candidate:-} && -f $candidate ]] && {
			printf '%s\n' "$candidate"
			return 0
		}
	done
	return 1
}

# Re-apply persisted GTK color-scheme policy (follow tracks shell mode).
_hornero_appearance_sync_gtk_color_scheme() {
	local gtk_mgr=""
	if command -v hornero-gtk-theme > /dev/null 2>&1; then
		hornero-gtk-theme -q sync-color-scheme > /dev/null 2>&1 || true
	elif [[ -x /usr/share/hornero/bin/hornero-gtk-theme ]]; then
		/usr/share/hornero/bin/hornero-gtk-theme -q sync-color-scheme > /dev/null 2>&1 || true
	elif gtk_mgr="$(_hornero_appearance_resolve_lib_file gtk-theme-manager.sh 2>/dev/null || true)" && [[ -n $gtk_mgr ]]; then
		# shellcheck source=/dev/null
		source "$gtk_mgr" 2> /dev/null || true
		if declare -f sync_gtk_color_scheme > /dev/null 2>&1; then
			sync_gtk_color_scheme > /dev/null 2>&1 || true
		elif declare -f apply_gtk_color_scheme > /dev/null 2>&1; then
			apply_gtk_color_scheme follow > /dev/null 2>&1 || true
		fi
	fi
}

# Switch Kitty's runtime colors (hornero-colors.conf) and, when present, its
# kitty.conf include line to the theme variant so the terminal re-themes
# atomically with the rest (Preview 2 QA: light shell with a dark terminal is
# a half-applied desktop). Best-effort reload via SIGUSR1.
_hornero_appearance_sync_kitty() {
	local theme_id="${1:-}"
	[[ -n $theme_id ]] || return 0
	local kitty_dir="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
	local variant="$kitty_dir/${theme_id}.conf"
	local src_variant=""
	if [[ -f $variant ]]; then
		src_variant="$variant"
	elif [[ -f "/etc/xdg/kitty/${theme_id}.conf" ]]; then
		src_variant="/etc/xdg/kitty/${theme_id}.conf"
	fi
	# Always maintain ~/.config/kitty/hornero-colors.conf (loaded via
	# globinclude) even when ~/.config/kitty/kitty.conf does not exist.
	local theme_json lib personality=""
	theme_json="$(_hornero_appearance_resolve_theme_json "$theme_id")"
	lib="$(_hornero_appearance_lib_dir 2>/dev/null || true)"
	personality="$(_hornero_appearance_active_personality 2>/dev/null || true)"
	if [[ -n $lib && -f $theme_json ]]; then
		local -a extra_args=()
		[[ -n $personality ]] && extra_args+=(--personality "$personality")
		python3 "$lib/signal_render.py" --theme "$theme_json" \
			"${extra_args[@]}" \
			--kitty-output "$kitty_dir/hornero-colors.conf" > /dev/null 2>&1 || true
	elif [[ -n $src_variant ]]; then
		mkdir -p "$kitty_dir"
		cp -f "$src_variant" "$kitty_dir/hornero-colors.conf"
	fi
	if [[ -f $kitty_dir/kitty.conf && -f $variant ]]; then
		# Every theme ships a generated <id>.conf next to kitty.conf; swap the
		# one include line that names a shipped palette (user includes stay).
		local line name
		while IFS= read -r line; do
			name="${line#include }"
			name="${name%.conf}"
			if [[ -f $kitty_dir/$name.conf ]] && [[ -f "$(_hornero_appearance_resolve_theme_json "$name")" ]]; then
				sed -i "s#^include ${name}[.]conf\$#include ${theme_id}.conf#" "$kitty_dir/kitty.conf"
				break
			fi
		done < <(grep -E '^include [a-z0-9-]+\.conf$' "$kitty_dir/kitty.conf" || true)
	fi
	pkill -SIGUSR1 -x kitty > /dev/null 2>&1 || true
}

# Swap the libadwaita recoloring to the theme variant. libadwaita apps
# ignore gtk.css theme trees (stock Adwaita blue accents) unless
# ~/.config/gtk-4.0/gtk.css redefines the public palette; the per-variant
# recolor.css files ship in the installed theme trees and are test-gated
# against theme.json (tests/test_gtk_theme.sh). The tree is the theme's
# gtkTheme, so every schema-v2 theme recolours libadwaita.
_hornero_appearance_sync_recolor() {
	local theme_id="${1:-}"
	local theme_json tree=""
	theme_json="$(_hornero_appearance_resolve_theme_json "$theme_id")"
	tree="$(_hornero_appearance_json_get "$theme_json" gtkTheme "")"
	[[ -n $tree ]] || return 0
	local src="" candidate
	for candidate in \
		"${XDG_DATA_HOME:-$HOME/.local/share}/themes/$tree/gtk-4.0/recolor.css" \
		"$HORNERO_SYSTEM_GTK_THEMES_DIR/$tree/gtk-4.0/recolor.css"; do
		if [[ -f $candidate ]]; then
			src="$candidate"
			break
		fi
	done
	local dest="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-4.0/gtk.css"
	[[ -n $src && -f $src ]] || return 0
	mkdir -p "$(dirname "$dest")"
	cp -f "$src" "$dest"
	if [[ -f "$(dirname "$dest")/hornero-personality.css" ]]; then
		printf '\n@import url("hornero-personality.css");\n' >> "$dest"
	fi
}

# Point qt6ct at the theme's generated palette. Qt6 Widgets apps read
# ~/.config/qt6ct/qt6ct.conf through QT_QPA_PLATFORMTHEME=qt6ct; the
# per-theme colors/<id>.conf files are generated from canonical tokens
# (scripts/generate-appearance.py) and materialized with the rest of
# desktop/qt6ct. Line-edit preserves the file's comments (no INI
# rewrite). Graceful no-op when the scheme is absent (uncurated theme).
_hornero_appearance_sync_qt() {
	local theme_id="${1:-}"
	# horneroctl owns the Qt consumer (live palette rendered into qt6ct/qt5ct,
	# stale-config migration with backup, per-toolkit opt-out). The script
	# below is only the fallback when horneroctl is not installed.
	if command -v horneroctl > /dev/null 2>&1 \
		&& horneroctl appearance sync-qt --yes > /dev/null 2>&1; then
		return 0
	fi
	local qt_dir="${XDG_CONFIG_HOME:-$HOME/.config}/qt6ct"
	local scheme="$qt_dir/colors/${theme_id}.conf"
	local conf="$qt_dir/qt6ct.conf"
	[[ -f $scheme && -f $conf ]] || return 0
	python3 - "$conf" "$scheme" <<'PY' || return 0
import sys
conf_path, scheme_path = sys.argv[1], sys.argv[2]
lines = open(conf_path, encoding="utf-8").read().splitlines(keepends=True)
out, in_appearance = [], False
seen_palette, seen_path = False, False
for line in lines:
    stripped = line.strip()
    if stripped.startswith("["):
        in_appearance = stripped == "[Appearance]"
    elif in_appearance:
        if stripped.startswith("custom_palette"):
            line = "custom_palette=true\n"
            seen_palette = True
        elif stripped.startswith("color_scheme_path"):
            line = f"color_scheme_path={scheme_path}\n"
            seen_path = True
    out.append(line)
# Ensure both keys exist even if the group had neither: insert right
# after the [Appearance] header (or append the group).
text = "".join(out)
if not seen_palette or not seen_path:
    header = "[Appearance]\n"
    extra = ""
    if not seen_palette:
        extra += "custom_palette=true\n"
    if not seen_path:
        extra += f"color_scheme_path={scheme_path}\n"
    if header in text:
        text = text.replace(header, header + extra, 1)
    else:
        text = text.rstrip("\n") + "\n" + header + extra
    out = text.splitlines(keepends=True)
open(conf_path, "w", encoding="utf-8").writelines(out)
PY
}

# Sync Veasel's TUI/Desktop theme preference to hornero-signal-day /
# hornero-signal-night matching light/dark mode. Opt-out via
# HORNERO_SYNC_VEASEL=0. Strict no-op when Veasel's config dir does not exist;
# never fails if Veasel is not installed.
_hornero_appearance_sync_veasel() {
	local mode="${1:-dark}"
	[[ "${HORNERO_SYNC_VEASEL:-1}" == "0" ]] && return 0
	local veasel_dir="${HORNERO_VEASEL_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/veasel}"
	[[ -d $veasel_dir ]] || return 0
	local veasel_theme="hornero-signal-night"
	[[ $mode == "light" ]] && veasel_theme="hornero-signal-day"
	local tmp="${veasel_dir}/.tui-theme.tmp.$$"
	if printf '%s\n' "$veasel_theme" > "$tmp" 2> /dev/null; then
		mv -f "$tmp" "$veasel_dir/tui-theme" 2> /dev/null || rm -f "$tmp" 2> /dev/null || true
	fi
	return 0
}

# Pack recipe → canonical gtkColorScheme policy.
_hornero_appearance_resolve_gtk_color_scheme() {
	local config_json="${1:-}"
	local dark_mode="${2:-dark}"
	local gtk_theme="${3:-}"
	local explicit=""

	if [[ -n $config_json && -f $config_json ]]; then
		explicit="$(_hornero_appearance_json_get "$config_json" gtkColorScheme "")"
	fi
	case "$explicit" in
		follow | default | prefer-light | prefer-dark)
			printf '%s\n' "$explicit"
			return 0
			;;
		light)
			printf 'prefer-light\n'
			return 0
			;;
		dark)
			printf 'prefer-dark\n'
			return 0
			;;
		auto)
			printf 'default\n'
			return 0
			;;
	esac

	local prefer
	prefer="$(_hornero_appearance_resolve_gtk_prefer "$config_json" "$dark_mode" "$gtk_theme")"
	if [[ $prefer == "false" ]]; then
		printf 'prefer-light\n'
	else
		printf 'prefer-dark\n'
	fi
}

_hornero_appearance_active_personality() {
	if [[ -n ${HORNERO_PERSONALITY:-} ]]; then
		printf '%s\n' "$HORNERO_PERSONALITY"
		return 0
	fi
	local shell_json="${XDG_CONFIG_HOME:-$HOME/.config}/hornero/shell.json"
	[[ -f $shell_json ]] || return 0
	python3 - "$shell_json" <<'PY' 2>/dev/null || true
import json, sys
try:
    doc = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception:
    raise SystemExit(0)
val = (doc.get("appearance") or {}).get("personality") if isinstance(doc, dict) else None
if isinstance(val, str) and val:
    print(val)
PY
}

# Render the theme's native formats and the live scheme. Every output is
# rendered and validated before any file is replaced (signal_render.py).
_hornero_appearance_render_theme() {
	local config_json="$1"
	local lib
	lib="$(_hornero_appearance_lib_dir)" || {
		echo "apply-appearance: signal_render.py not found" >&2
		return 1
	}
	local config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
	local personality=""
	personality="$(_hornero_appearance_active_personality 2>/dev/null || true)"
	local -a personality_args=()
	if [[ -n $personality ]]; then
		personality_args+=(
			--personality "$personality"
			--hyprland-appearance-output "$HORNERO_SMART_COLORS_DIR/appearance-hyprland.lua"
			--gtk-personality-output "$config_home/gtk-4.0/hornero-personality.css"
		)
	fi
	python3 "$lib/signal_render.py" --theme "$config_json" \
		"${personality_args[@]}" \
		--scheme-output "$HORNERO_SIGNAL_SCHEME" \
		--kitty-output "$config_home/kitty/hornero-colors.conf" \
		--alacritty-output "${XDG_CONFIG_HOME:-$HOME/.config}/alacritty/hornero-colors.toml" \
		--ghostty-output "${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/themes/Hornero Dynamic" \
		--witty-output "${XDG_CONFIG_HOME:-$HOME/.config}/witty/themes/Hornero Dynamic" \
		--btop-output "${XDG_CONFIG_HOME:-$HOME/.config}/btop/themes/Hornero Dynamic.theme" \
		--cava-output "${XDG_CONFIG_HOME:-$HOME/.config}/cava/themes/Hornero Dynamic" \
		--hyprland-output "$HORNERO_SMART_COLORS_DIR/colors-hyprland.lua" \
		--hyprlock-output "$HORNERO_HYPRLOCK_COLORS" \
		--niri-output "$config_home/niri/colors-niri.kdl" \
		--mango-output "$config_home/mango/hornero-colors.conf" \
		--sway-output "$config_home/sway/hornero-colors.conf" \
		--scroll-output "$config_home/scroll/hornero-colors.conf" > /dev/null || return 1
	# Miracle/labwc colours live inside full user configs: patch in place
	# with a .pre-signal-rerender backup and atomic write, preserving the rest.
	python3 - "$lib" "$config_json" "$config_home" <<'PY' || true
import shutil, sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import signal_render as sr, signal_theme as st
theme = sr.load_theme_or_scheme(sys.argv[2])
cfg = Path(sys.argv[3])
for rel, patch in (("miracle-wm/config.yaml", sr.patch_miracle_yaml),
                   ("labwc/rc.xml", sr.patch_labwc_rc)):
    target = cfg / rel
    if not target.is_file():
        continue
    original = target.read_text(encoding="utf-8")
    updated = patch(original, theme)
    if updated != original:
        shutil.copy2(target, target.with_name(target.name + ".pre-signal-rerender"))
        st.atomic_write(target, updated)
PY
	[[ -d $config_home ]] || return 0
	# Alacritty live-reloads its imports. Ghostty's GTK app needs SIGUSR2 to
	# reload a rewritten named theme; prefer its user service when active.
	if command -v systemctl > /dev/null 2>&1 && \
		systemctl --user is-active --quiet app-com.mitchellh.ghostty.service; then
		systemctl --user reload app-com.mitchellh.ghostty.service > /dev/null 2>&1 || true
	else
		pkill -USR2 -x ghostty > /dev/null 2>&1 || true
	fi
	pkill -USR2 -x witty > /dev/null 2>&1 || true
	if command -v hyprctl > /dev/null 2>&1; then
		hyprctl reload > /dev/null 2>&1 || true
	fi
	# Best-effort live reloads for the new compositors (no-op when absent).
	command -v swaymsg > /dev/null 2>&1 && swaymsg reload > /dev/null 2>&1 || true
	command -v scrollmsg > /dev/null 2>&1 && scrollmsg reload > /dev/null 2>&1 || true
	command -v mmsg > /dev/null 2>&1 && mmsg dispatch reload_config > /dev/null 2>&1 || true
	command -v labwc > /dev/null 2>&1 && labwc --reconfigure > /dev/null 2>&1 || true
	return 0
}

# Apply a theme pack once (no persistent current-theme state).
hornero_apply_theme() {
	local theme_id="${1:-}"
	local wallpaper_override="${2:-}"

	[[ -n $theme_id ]] || {
		echo "hornero_apply_theme: theme id required" >&2
		return 1
	}
	local config_json
	config_json="$(_hornero_appearance_resolve_theme_json "$theme_id")"
	[[ -f $config_json ]] || {
		echo "hornero_apply_theme: theme not found: $theme_id" >&2
		return 1
	}

	local mode gtk_theme icon_theme theme_name wallpaper_dir default_wp wallpaper color_only
	mode="$(_hornero_appearance_json_get "$config_json" mode dark)"
	[[ $mode == "light" ]] || mode="dark"
	gtk_theme="$(_hornero_appearance_json_get "$config_json" gtkTheme "")"
	icon_theme="$(_hornero_appearance_json_get "$config_json" iconTheme Papirus-Dark)"
	theme_name="$(_hornero_appearance_json_get "$config_json" name "$theme_id")"
	wallpaper_dir="$(_hornero_appearance_json_get "$config_json" wallpaperDir "$theme_id")"
	default_wp="$(_hornero_appearance_json_get "$config_json" defaultWallpaper "")"
	color_only="$(_hornero_appearance_json_get "$config_json" colorOnly false)"

	wallpaper="$(_hornero_appearance_resolve_theme_wallpaper "$theme_id" "$wallpaper_dir" "$default_wp" "$wallpaper_override" || true)"
	if [[ -z ${wallpaper:-} || ! -f $wallpaper ]] && [[ $color_only != "true" ]]; then
		echo "hornero_apply_theme: no wallpaper for theme $theme_id" >&2
		return 1
	fi

	_hornero_appearance_render_theme "$config_json" || return 1
	[[ -n ${wallpaper:-} && -f $wallpaper ]] && _hornero_appearance_write_pointer "$wallpaper"
	local dark_mode="$mode"

	local gtk_policy
	gtk_policy="$(_hornero_appearance_resolve_gtk_color_scheme "$config_json" "$dark_mode" "$gtk_theme")"
	_hornero_appearance_sync_gtk_color_scheme

	if command -v hornero-gtk-theme > /dev/null 2>&1; then
		if [[ -n $gtk_theme && $gtk_theme != "auto" ]]; then
			hornero-gtk-theme -q apply "$gtk_theme" "${icon_theme:-Numix-Circle}" "$gtk_policy" > /dev/null 2>&1 || true
		elif [[ $gtk_theme == "auto" ]]; then
			hornero-gtk-theme -q theme "$theme_id" > /dev/null 2>&1 || true
			hornero-gtk-theme -q color-scheme "$gtk_policy" > /dev/null 2>&1 || true
		elif [[ -n $icon_theme ]]; then
			hornero-gtk-theme -q set-icons "$icon_theme" > /dev/null 2>&1 || true
			hornero-gtk-theme -q color-scheme "$gtk_policy" > /dev/null 2>&1 || true
		else
			hornero-gtk-theme -q color-scheme "$gtk_policy" > /dev/null 2>&1 || true
		fi
	elif [[ -n $icon_theme ]] && command -v gsettings > /dev/null 2>&1; then
		gsettings set org.gnome.desktop.interface icon-theme "$icon_theme" > /dev/null 2>&1 || true
		_hornero_appearance_sync_gtk_color_scheme
	else
		_hornero_appearance_sync_gtk_color_scheme
	fi

	_hornero_appearance_sync_kitty "$theme_id"
	_hornero_appearance_sync_recolor "$theme_id"
	_hornero_appearance_sync_qt "$theme_id"
	_hornero_appearance_sync_veasel "$mode" || true

	local snappy_mgr=""
	if snappy_mgr="$(_hornero_appearance_resolve_lib_file snappy-switcher-manager.sh 2>/dev/null || true)" && [[ -n $snappy_mgr ]]; then
		# shellcheck source=/dev/null
		source "$snappy_mgr" 2> /dev/null || true
		if declare -f apply_theme_snappy_switcher_theme > /dev/null 2>&1; then
			apply_theme_snappy_switcher_theme "$theme_id" > /dev/null 2>&1 || true
		fi
	fi

	if command -v notify-send > /dev/null 2>&1; then
		notify-send "Hornero" "${theme_name} theme applied" > /dev/null 2>&1 || true
	fi
	return 0
}

# Wallpaper-only: move the wallpaper pointer. The palette stays the applied
# theme's (Hornero Signal never derives colours from the wallpaper).
hornero_apply_wallpaper_only() {
	local wallpaper="${1:-}"
	wallpaper="$(readlink -f "$wallpaper" 2> /dev/null || true)"
	[[ -n ${wallpaper:-} && -f $wallpaper ]] || {
		echo "hornero_apply_wallpaper_only: wallpaper not found" >&2
		return 1
	}
	_hornero_appearance_write_pointer "$wallpaper"
	if command -v hornero-hyprlock-theme > /dev/null 2>&1; then
		hornero-hyprlock-theme > /dev/null 2>&1 || true
	fi
}
