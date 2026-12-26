#!/usr/bin/env bash
# test_desktop_integration.sh - desktop integration: Hyprland Signal
# colours, Kitty per-theme palettes, Qt artifacts, and Hornero Signal Night
# factory defaults. Materializes into a temp HOME; no system mutation.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT

"$REPO_ROOT/scripts/materialize.sh" --dest "$TMP_HOME" >/dev/null

pass() { echo "TEST-PASS: $1"; }
fail() { echo "TEST-FAIL: $1" >&2; exit 1; }

# --- (1) Hyprland Signal integration ------------------------------------------
# Factory borders/groups come from Signal Night roles (generated): amber
# signal = active, rule = inactive, celeste cue = locked groups.
python3 - "$REPO_ROOT" "$TMP_HOME/.config/hypr/hyprland.lua.d" <<'PY' || fail "Hyprland factory colours drift from Signal Night"
import json, sys
from pathlib import Path
root, hypr = Path(sys.argv[1]), Path(sys.argv[2])
p = json.loads((root / "profiles/themes/hornero-signal-night/theme.json").read_text())["palette"]
lua = (hypr / "smart-colors.lua").read_text().lower()
for role in ("signal", "rule", "ruleStrong", "cue", "cueWell", "raised", "shadow"):
    assert p[role].lstrip("#").lower() in lua, role
static = (hypr / "static.lua").read_text()
assert "border_size = 1," in static and "rounding = 5," in static, "Signal geometry"
assert "rgba(" not in static, "static.lua must not override generated colours"
day = json.loads((root / "profiles/themes/hornero-signal-day/theme.json").read_text())["palette"]
assert day["signal"].lstrip("#").lower() in (hypr / "signal-day.lua").read_text().lower()
PY
pass "hyprland factory borders/groups/shadow are Signal Night roles; day fragment ships"
grep -q "source = ~/.cache/hornero/smart-colors/colors-hyprlock.conf" \
  "$TMP_HOME/.config/hypr/hyprlock.conf" \
  || fail "hyprlock.conf does not source the canonical Smart Colors override"
python3 - "$TMP_HOME/.config/hypr/hyprlock.conf" <<'PY' || fail "hyprlock.conf variable order"
import sys
text = open(sys.argv[1]).read()
src = text.index("source = ~/.cache/hornero/smart-colors/colors-hyprlock.conf")
assert text.index("$hs_ground =") < src < text.index("background {"), "vars, then source, then widgets"
assert text.index("$hs_rounding =") < src and text.index("$hs_border_size =") < src, "geometry vars before source"
assert "rounding = $hs_rounding" in text and "outline_thickness = $hs_border_size" in text, "input-field uses vars"
assert "IBM Plex" in text and "blur_passes" not in text
PY
pass "hyprlock: fallback vars, then the Smart Colors source, then matte Plex widgets"
if grep -q 'text = \$DATE\|text = cmd' "$TMP_HOME/.config/hypr/hyprlock.conf"; then
  fail "hyprlock.conf carries a dead date label"
fi
pass "hyprlock carries no dead date label"

# --- (2) Kitty palettes --------------------------------------------------------
for tid in $(python3 -c "import glob,os;print(' '.join(sorted(os.path.basename(os.path.dirname(p)) for p in glob.glob('$REPO_ROOT/profiles/themes/*/theme.json'))))"); do
  [[ -f "$TMP_HOME/.config/kitty/$tid.conf" ]] || fail "kitty $tid.conf not materialized"
done
grep -qx "include hornero-signal-night.conf" "$TMP_HOME/.config/kitty/kitty.conf" \
  || fail "kitty.conf does not include the Signal Night factory palette"
grep -qx "include ~/.config/kitty/hornero-colors.conf" "$TMP_HOME/.config/kitty/kitty.conf" \
  || fail "kitty.conf does not include ~/.config/kitty/hornero-colors.conf"
if grep -q "smart-colors/colors-kitty.conf" "$TMP_HOME/.config/kitty/kitty.conf"; then
  fail "kitty.conf still includes the retired wallpaper palette cache"
fi
grep -qx "font_family IBM Plex Mono" "$TMP_HOME/.config/kitty/kitty.conf" \
  || fail "kitty.conf font is not IBM Plex Mono"
pass "kitty ships every theme palette, includes Signal Night, uses IBM Plex Mono"

# --- (3) Qt decision -----------------------------------------------------------
[[ -f "$TMP_HOME/.config/qt6ct/qt6ct.conf" ]] \
  || fail "qt6ct.conf not materialized"
grep -q "^style=Fusion" "$TMP_HOME/.config/qt6ct/qt6ct.conf" \
  || fail "qt6ct.conf does not pin Fusion style"
grep -q "Papirus-Dark" "$TMP_HOME/.config/qt6ct/qt6ct.conf" \
  || fail "qt6ct.conf missing factory icon theme"
grep -q "^general=IBM Plex Sans," "$TMP_HOME/.config/qt6ct/qt6ct.conf" \
  && grep -q "^fixed=IBM Plex Mono," "$TMP_HOME/.config/qt6ct/qt6ct.conf" \
  || fail "qt6ct.conf fonts are not IBM Plex"
grep -q '"QT_QPA_PLATFORMTHEME", "qt6ct:qt5ct"' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/environment.lua" \
  || fail "hypr environment no longer pins the qt6ct:qt5ct platformtheme list"
[[ -f "$TMP_HOME/.config/qt5ct/qt5ct.conf" ]] \
  || fail "qt5ct.conf not materialized"
grep -q "^custom_palette=true" "$TMP_HOME/.config/qt5ct/qt5ct.conf" \
  || fail "qt5ct.conf does not enable the Signal palette"
# Upgrade safety: re-materializing must not clobber a user-edited qt6ct.conf.
printf '[Appearance]\nstyle=Breeze\n' >"$TMP_HOME/.config/qt6ct/qt6ct.conf"
bash "$REPO_ROOT/scripts/materialize.sh" --dest "$TMP_HOME" >/dev/null 2>&1 || true
grep -q "^style=Breeze" "$TMP_HOME/.config/qt6ct/qt6ct.conf" \
  || fail "materialize overwrote a user-edited qt6ct.conf"
[[ -f "$REPO_ROOT/docs/QT_DECISION.md" ]] \
  || fail "docs/QT_DECISION.md missing"
if find "$TMP_HOME" -iname "*kvantum*" | grep -q .; then
  fail "kvantum artifacts materialized despite deferral"
fi
pass "qt6ct factory default + platformtheme pin, kvantum deferred"
for _qt in "$REPO_ROOT"/desktop/qt6ct/colors/*.conf; do
  _qt="$(basename "$_qt")"
  cmp -s "$REPO_ROOT/desktop/qt6ct/colors/$_qt" "$TMP_HOME/.config/qt6ct/colors/$_qt" \
    || fail "qt6ct colors/$_qt not materialized byte-exact"
  for _key in active_colors inactive_colors disabled_colors; do
    grep -q "^$_key=" "$TMP_HOME/.config/qt6ct/colors/$_qt" \
      || fail "qt6ct colors/$_qt missing $_key"
  done
done
for _qt in "$REPO_ROOT"/desktop/qt5ct/colors/*.conf; do
  _qt="$(basename "$_qt")"
  [[ "$(grep '^active_colors=' "$REPO_ROOT/desktop/qt5ct/colors/$_qt" | tr -cd ',' | wc -c)" -eq 20 ]] \
    || fail "qt5ct colors/$_qt is not 21 QPalette roles"
done
python3 "$REPO_ROOT/scripts/generate-appearance.py" --check >/dev/null \
  || fail "generated qt6ct/kitty/GTK files drift from the themes"
pass "qt6ct per-theme palettes materialized and drift-free"

# --- (4) Factory defaults: fresh boot = Hornero Signal Night + Cockpit ----------
[[ -f "$TMP_HOME/.local/share/hornero/factory.json" ]] \
  || fail "factory.json not materialized"
python3 - "$REPO_ROOT/profiles/factory.json" "$REPO_ROOT/profiles/themes" <<'PY' || fail "factory record"
import json, sys
d = json.load(open(sys.argv[1]))
base = sys.argv[2]
assert d["defaultTheme"] == "hornero-signal-night"
assert d["availableThemes"] == ["hornero-signal-night", "hornero-signal-day", "hornero-signal-contrast"]
assert d["shellLayout"]["preset"] == "cockpit"
assert (d["fonts"]["sans"], d["fonts"]["mono"], d["fonts"]["display"]) == (
    "IBM Plex Sans", "IBM Plex Mono", "IBM Plex Sans Condensed")
assert "extra/ttf-ibm-plex" in d["fonts"]["packages"]
assert "material symbols" not in json.dumps(d).lower() and "rubik" not in json.dumps(d).lower()
assert d["icons"]["theme"] == "Papirus-Dark"
for tid in d["availableThemes"]:
    assert json.load(open(f"{base}/{tid}/theme.json"))["id"] == tid
night = json.load(open(f"{base}/hornero-signal-night/theme.json"))
assert d["wallpaper"]["defaultWallpaper"] == night["defaultWallpaper"]
assert d["gtk"]["theme"] == night["gtkTheme"] and d["gtk"]["iconTheme"] == night["iconTheme"]
PY
pass "factory.json declares Signal Night + Cockpit + IBM Plex, matching the recipes"

# Niri binds must pass the required pane argument to the Shell IPC contract,
# and the package-owned Exo helper must resolve the default terminal without
# a personal dotfiles checkout.
grep -Fq '"controlCenter" "open" "appearance"' "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Settings shortcut does not pass a valid Control Center pane"
grep -Fq '"terminal-file" "--new-window" "--last-dir"' "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri terminal file-manager shortcut does not use the configured terminal"
grep -Fq 'horneroctl apps terminal-file --new-window --last-dir' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland terminal file-manager shortcut does not use the configured terminal"
grep -Fq 'horneroctl apps terminal-file --new-window --path "%f"' "$TMP_HOME/.config/Thunar/uca.xml" \
  || fail "Thunar Yazi action does not use the configured terminal"
grep -Fq 'class = "^(yazi-popup|com\\.horneroos\\.yazi-popup)$"' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/window-rules.lua" \
  || fail "Yazi popup rule does not recognize Ghostty's GTK application ID"
grep -Fq 'match app-id=r#"^(yazi-popup|com\.horneroos\.yazi-popup)$"#' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Yazi popup rule does not recognize Ghostty's application ID"
grep -qx 'TerminalEmulator=witty' "$TMP_HOME/.config/xfce4/helpers.rc" \
  || fail "Exo default terminal is missing from the materialized Hornero profile"
pass "Niri, Hyprland and Thunar use the package-owned default terminal"

# Both compositors must prefer Hornero Shell's native Polkit agent
# (Quickshell.Services.Polkit) via hornero-polkit-fallback, falling back to
# polkit-gnome only when Hornero Shell is absent so pkexec never fails with
# "No session for cookie" (hornero#366) while native Signal PolkitDialog wins.
grep -Fq 'hl.exec_cmd("hornero-polkit-fallback")' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/autostart.lua" \
  || fail "Hyprland autostart does not launch hornero-polkit-fallback"
if grep -Fq 'polkit-gnome-authentication-agent-1' \
    "$TMP_HOME/.config/hypr/hyprland.lua.d/autostart.lua"; then
  fail "Hyprland autostart still unconditionally launches polkit-gnome"
fi
grep -Fq 'spawn-at-startup "hornero-polkit-fallback"' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri config does not spawn hornero-polkit-fallback at startup"
if grep -Fq 'polkit-gnome-authentication-agent-1' \
    "$TMP_HOME/.config/niri/config.kdl"; then
  fail "Niri config still unconditionally launches polkit-gnome"
fi

# Exercise hornero-polkit-fallback behavior hermetically (no sleep).
POLKIT_TMP="$TMP_HOME/polkit-probe"
mkdir -p "$POLKIT_TMP/bin"
cat > "$POLKIT_TMP/bin/fake-polkit-agent" <<'EOF'
#!/usr/bin/env bash
printf 'fallback-ran\n' > "${HORNERO_POLKIT_LOG:?}"
EOF
chmod 755 "$POLKIT_TMP/bin/fake-polkit-agent"
cat > "$POLKIT_TMP/bin/pgrep" <<'EOF'
#!/usr/bin/env bash
[[ "${HORNERO_FAKE_QS_UP:-0}" == "1" ]]
EOF
chmod 755 "$POLKIT_TMP/bin/pgrep"
cat > "$POLKIT_TMP/bin/qs" <<'EOF'
#!/usr/bin/env bash
if [[ -n "${HORNERO_QS_LOG:-}" ]]; then
  printf '%s\n' "$*" >> "$HORNERO_QS_LOG"
fi
case "${HORNERO_FAKE_IPC_MODE:-}" in
  missing-target)
    printf 'Target not found.\n'
    exit 0
    ;;
  missing-fn)
    printf 'Function not found.\n' >&2
    exit 0
    ;;
  no-instances)
    printf 'No running instances\n'
    exit 0
    ;;
esac
[[ "${HORNERO_FAKE_IPC_OK:-1}" == "1" && "${HORNERO_FAKE_QS_UP:-0}" == "1" ]]
EOF
chmod 755 "$POLKIT_TMP/bin/qs"

# When Hornero Shell is running and exposes drawers IPC, fallback must NOT launch.
env -u QS_CONFIG_PATH \
  PATH="$POLKIT_TMP/bin:$PATH" \
  HORNERO_FAKE_QS_UP=1 \
  HORNERO_FAKE_IPC_OK=1 \
  HORNERO_QS_BIN="$POLKIT_TMP/bin/qs" \
  HORNERO_POLKIT_FALLBACK_BIN="$POLKIT_TMP/bin/fake-polkit-agent" \
  HORNERO_POLKIT_WAIT_STEPS=1 \
  HORNERO_POLKIT_POLL_INTERVAL=0 \
  HORNERO_POLKIT_LOG="$POLKIT_TMP/log1" \
  "$REPO_ROOT/bin/hornero-polkit-fallback"
[[ ! -e "$POLKIT_TMP/log1" ]] \
  || fail "hornero-polkit-fallback launched fallback while Hornero Shell was running"

# When Hornero Shell is not running (or an unrelated qs lacks drawers IPC), fallback must launch.
env -u QS_CONFIG_PATH \
  PATH="$POLKIT_TMP/bin:$PATH" \
  HORNERO_FAKE_QS_UP=0 \
  HORNERO_FAKE_IPC_OK=0 \
  HORNERO_QS_BIN="$POLKIT_TMP/bin/qs" \
  HORNERO_POLKIT_FALLBACK_BIN="$POLKIT_TMP/bin/fake-polkit-agent" \
  HORNERO_POLKIT_WAIT_STEPS=0 \
  HORNERO_POLKIT_POLL_INTERVAL=0 \
  HORNERO_POLKIT_LOG="$POLKIT_TMP/log2" \
  "$REPO_ROOT/bin/hornero-polkit-fallback"
grep -qx 'fallback-ran' "$POLKIT_TMP/log2" \
  || fail "hornero-polkit-fallback did not launch fallback when Hornero Shell was absent"

env -u QS_CONFIG_PATH \
  PATH="$POLKIT_TMP/bin:$PATH" \
  HORNERO_FAKE_QS_UP=1 \
  HORNERO_FAKE_IPC_OK=0 \
  HORNERO_QS_BIN="$POLKIT_TMP/bin/qs" \
  HORNERO_POLKIT_FALLBACK_BIN="$POLKIT_TMP/bin/fake-polkit-agent" \
  HORNERO_POLKIT_WAIT_STEPS=0 \
  HORNERO_POLKIT_POLL_INTERVAL=0 \
  HORNERO_POLKIT_LOG="$POLKIT_TMP/log3" \
  "$REPO_ROOT/bin/hornero-polkit-fallback"
grep -qx 'fallback-ran' "$POLKIT_TMP/log3" \
  || fail "hornero-polkit-fallback suppressed fallback for unrelated qs without drawers IPC"

# Even if qs exits 0 with "Target not found" / "Function not found" / "No running instances",
# shell_ipc_ready must treat IPC as unready and launch the fallback agent.
for mode in missing-target missing-fn no-instances; do
  env -u QS_CONFIG_PATH \
    PATH="$POLKIT_TMP/bin:$PATH" \
    HORNERO_FAKE_QS_UP=1 \
    HORNERO_FAKE_IPC_MODE="$mode" \
    HORNERO_QS_BIN="$POLKIT_TMP/bin/qs" \
    HORNERO_POLKIT_FALLBACK_BIN="$POLKIT_TMP/bin/fake-polkit-agent" \
    HORNERO_POLKIT_WAIT_STEPS=0 \
    HORNERO_POLKIT_POLL_INTERVAL=0 \
    HORNERO_POLKIT_LOG="$POLKIT_TMP/log_$mode" \
    "$REPO_ROOT/bin/hornero-polkit-fallback"
  grep -qx 'fallback-ran' "$POLKIT_TMP/log_$mode" \
    || fail "hornero-polkit-fallback treated exit-0 '$mode' as ready IPC"
done

# When QS_CONFIG_PATH is explicitly set, probe only that config (no -c hornero fallback).
QS_CONFIG_PATH="/tmp/custom-shell.qml" \
  PATH="$POLKIT_TMP/bin:$PATH" \
  HORNERO_FAKE_QS_UP=1 \
  HORNERO_FAKE_IPC_OK=0 \
  HORNERO_QS_LOG="$POLKIT_TMP/qs_scoped.log" \
  HORNERO_QS_BIN="$POLKIT_TMP/bin/qs" \
  HORNERO_POLKIT_FALLBACK_BIN="$POLKIT_TMP/bin/fake-polkit-agent" \
  HORNERO_POLKIT_WAIT_STEPS=0 \
  HORNERO_POLKIT_POLL_INTERVAL=0 \
  HORNERO_POLKIT_LOG="$POLKIT_TMP/log_scoped" \
  "$REPO_ROOT/bin/hornero-polkit-fallback"
grep -qx 'fallback-ran' "$POLKIT_TMP/log_scoped" \
  || fail "hornero-polkit-fallback did not launch fallback when scoped QS_CONFIG_PATH IPC failed"
if grep -Fq -- '-c hornero' "$POLKIT_TMP/qs_scoped.log"; then
  fail "hornero-polkit-fallback fell back to -c hornero despite QS_CONFIG_PATH being set"
fi

# Verify autostart.lua places hornero-polkit-fallback after horneroctl shell start --yes
# and scopes cliphist pgrep checks to the current UID.
python3 - "$TMP_HOME/.config/hypr/hyprland.lua.d/autostart.lua" <<'PY' || fail "autostart.lua polkit/pgrep contract"
import sys
text = open(sys.argv[1]).read().replace('\\"', '"')
assert text.index('horneroctl shell start --yes') < text.index('hornero-polkit-fallback'), (
    "hornero-polkit-fallback must be started after horneroctl shell start --yes"
)
assert text.count('pgrep -u "$(id -u)" -x qs') >= 3, "cliphist/hypridle qs pgrep must be UID-scoped"
assert text.count('pgrep -u "$(id -u)" -x quickshell') >= 3, "cliphist/hypridle quickshell pgrep must be UID-scoped"
PY
pass "Hyprland and Niri prefer native Hornero Polkit agent with safe polkit-gnome fallback"

# --- Native Hornero Clipboard integration (CopyQ retired) ---------------------
[[ ! -e "$REPO_ROOT/desktop/copyq" ]] \
  || fail "retired desktop/copyq still exists"
if grep -Fq 'copyq-float' "$TMP_HOME/.config/hypr/hyprland.lua.d/window-rules.lua"; then
  fail "retired copyq-float window rule still present"
fi
grep -Fq 'hl.bind("SUPER + Space", hl.dsp.exec_cmd("horneroctl apps launch"))' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland SUPER + Space is not wired to horneroctl apps launch"
grep -Fq 'hl.bind("SUPER + SHIFT + Space", hl.dsp.window.float())' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland SUPER + SHIFT + Space is not wired to window.float()"
grep -Fq 'Mod+Space hotkey-overlay-title="Open Hornero Launcher" { spawn "horneroctl" "apps" "launch"; }' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Mod+Space is not wired to horneroctl apps launch"
grep -Fq 'Mod+Shift+Space { toggle-window-floating; }' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Mod+Shift+Space is not wired to toggle-window-floating"
grep -Fq 'hl.bind("SUPER + V", hl.dsp.exec_cmd("hornero-clipboard"))' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland SUPER + V is not wired to hornero-clipboard"
grep -Fq 'Mod+V hotkey-overlay-title="Open Clipboard History" { spawn "hornero-clipboard"; }' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Mod+V is not wired to hornero-clipboard"

CLIP_TMP="$TMP_HOME/clip-probe"
mkdir -p "$CLIP_TMP/bin"
cat > "$CLIP_TMP/bin/qs" <<'EOF'
#!/usr/bin/env bash
case "${HORNERO_FAKE_CLIP_MODE:-ok}" in
  ok)
    printf '%s\n' "$*" > "${HORNERO_CLIP_LOG:?}"
    exit 0
    ;;
  missing-target)
    printf 'Target not found.\n'
    exit 0
    ;;
  down)
    printf 'No running instances\n' >&2
    exit 255
    ;;
esac
EOF
chmod 755 "$CLIP_TMP/bin/qs"
cat > "$CLIP_TMP/bin/horneroctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "horneroctl $*" > "${HORNERO_CLIP_LOG:?}"
EOF
chmod 755 "$CLIP_TMP/bin/horneroctl"

# Native QS IPC succeeds -> calls `qs -c hornero ipc call clipboard toggle`.
env -u QS_CONFIG_PATH \
  HORNERO_FAKE_CLIP_MODE=ok \
  HORNERO_QS_BIN="$CLIP_TMP/bin/qs" \
  HORNERO_CTL_BIN="$CLIP_TMP/bin/horneroctl" \
  HORNERO_CLIP_LOG="$CLIP_TMP/log_ok" \
  "$REPO_ROOT/bin/hornero-clipboard"
grep -qx -- '-c hornero ipc call clipboard toggle' "$CLIP_TMP/log_ok" \
  || fail "hornero-clipboard did not invoke qs -c hornero ipc call clipboard toggle"

# Missing target or stopped shell -> falls back to `horneroctl capture clipboard`.
for mode in missing-target down; do
  env -u QS_CONFIG_PATH \
    HORNERO_FAKE_CLIP_MODE="$mode" \
    HORNERO_QS_BIN="$CLIP_TMP/bin/qs" \
    HORNERO_CTL_BIN="$CLIP_TMP/bin/horneroctl" \
    HORNERO_CLIP_LOG="$CLIP_TMP/log_$mode" \
    "$REPO_ROOT/bin/hornero-clipboard"
  grep -qx -- 'horneroctl capture clipboard' "$CLIP_TMP/log_$mode" \
    || fail "hornero-clipboard did not fall back to horneroctl on mode=$mode"
done

# Explicit QS_CONFIG_PATH skips `-c hornero` and falls straight back to horneroctl on failure.
cat > "$CLIP_TMP/bin/qs-log" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${HORNERO_CLIP_QS_LOG:?}"
exit 255
EOF
chmod 755 "$CLIP_TMP/bin/qs-log"
QS_CONFIG_PATH="/tmp/custom-shell.qml" \
  HORNERO_QS_BIN="$CLIP_TMP/bin/qs-log" \
  HORNERO_CTL_BIN="$CLIP_TMP/bin/horneroctl" \
  HORNERO_CLIP_QS_LOG="$CLIP_TMP/qs_scoped.log" \
  HORNERO_CLIP_LOG="$CLIP_TMP/log_scoped" \
  "$REPO_ROOT/bin/hornero-clipboard"
grep -qx -- 'horneroctl capture clipboard' "$CLIP_TMP/log_scoped" \
  || fail "hornero-clipboard did not fall back to horneroctl when QS_CONFIG_PATH probe failed"
if grep -Fq -- '-c hornero' "$CLIP_TMP/qs_scoped.log"; then
  fail "hornero-clipboard fell back to -c hornero despite QS_CONFIG_PATH being set"
fi
pass "SUPER+V / Mod+V wire to native Hornero Clipboard with clean horneroctl fallback"

# Optional terminal configs use their native lookup paths and all share the
# same dynamic Hornero palette output. Witty is Exo's default terminal.
grep -Fq 'import = ["hornero-signal-night.toml", "hornero-colors.toml"]' \
  "$TMP_HOME/.config/alacritty/alacritty.toml" \
  || fail "Alacritty does not import its static and generated palette files"
grep -Fq 'live_config_reload = true' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  || fail "Alacritty generated colors will not live-reload"
grep -Fq 'padding = { x = 15, y = 15 }' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  && grep -Fq 'opacity = 1.0' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  && grep -Fq 'decorations = "None"' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  && grep -Fq 'history = 10000' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  && grep -Fq 'save_to_clipboard = true' "$TMP_HOME/.config/alacritty/alacritty.toml" \
  || fail "Alacritty config drifted from Hornero visual/performance parity"
grep -qx 'repaint_delay 6' "$TMP_HOME/.config/kitty/kitty.conf" \
  && grep -qx 'input_delay 1' "$TMP_HOME/.config/kitty/kitty.conf" \
  && grep -qx 'sync_to_monitor yes' "$TMP_HOME/.config/kitty/kitty.conf" \
  && grep -qx 'scrollback_lines 10000' "$TMP_HOME/.config/kitty/kitty.conf" \
  && grep -qx 'confirm_os_window_close 0' "$TMP_HOME/.config/kitty/kitty.conf" \
  && grep -qx 'shell_integration no-cursor' "$TMP_HOME/.config/kitty/kitty.conf" \
  || fail "Kitty config drifted from Hornero low-latency/ergonomic parity"
grep -qx 'theme = Hornero Dynamic' "$TMP_HOME/.config/ghostty/config.ghostty" \
  || fail "Ghostty does not select Hornero Dynamic"
grep -qx 'theme = Hornero Dynamic' "$TMP_HOME/.config/witty/config.witty" \
  || fail "Witty does not select Hornero Dynamic"
for _tcfg in "$TMP_HOME/.config/witty/config.witty" "$TMP_HOME/.config/ghostty/config.ghostty"; do
  grep -qx 'window-vsync = true' "$_tcfg" \
    && grep -qx 'resize-overlay = never' "$_tcfg" \
    && grep -qx 'scrollbar = never' "$_tcfg" \
    && grep -qx 'clipboard-trim-trailing-spaces = true' "$_tcfg" \
    || fail "$_tcfg drifted from Hornero performance/ergonomic parity"
done
grep -Fq 'match app-id=r#"^(kitty|Alacritty|com\.mitchellh\.ghostty|com\.witty_terminal\.witty)$"# is-focused=true' \
  "$TMP_HOME/.config/niri/config.kdl" \
  && grep -Fq 'match app-id=r#"^(kitty|Alacritty|com\.mitchellh\.ghostty|com\.witty_terminal\.witty)$"# is-focused=false' \
    "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri config.kdl missing matched active/inactive terminal opacity rules"
python3 - "$REPO_ROOT" <<'PY'
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
terminal = json.loads((root / "profiles/factory.json").read_text())["terminal"]
integrations = terminal["integrations"]
ids = [integration["id"] for integration in integrations]
assert ids == ["witty", "kitty", "alacritty", "ghostty"], ids
assert terminal["default"] == "witty"
assert [item["id"] for item in integrations if item["role"] == "default"] == ["witty"]
assert all(item["role"] in {"default", "optional"} for item in integrations)
assert all(item["package"] == item["id"] for item in integrations)
package_metadata = (root / "packaging/PKGBUILD").read_text()
optdepends_match = re.search(r"(?ms)^optdepends=\(\n(.*?)^\)", package_metadata)
assert optdepends_match, "packaging/PKGBUILD has no optdepends array"
optdepends = optdepends_match.group(1)
appearance = (root / "lib/hornero/apply-appearance.sh").read_text()
for integration in integrations:
    config = root / integration["configSource"]
    assert config.is_file(), f"missing {integration['id']} source: {config}"
    expected_target = integration["configSource"].removeprefix("desktop/")
    assert integration["configPath"] == "{config}/" + expected_target
    assert integration["configExample"] in config.read_text(), (
        f"{integration['id']} example drifted from {config}"
    )
    assert re.search(rf"^\s*'{re.escape(integration['package'])}:", optdepends, re.M), (
        f"{integration['id']} has no matching package optdep"
    )
    assert integration["palette"] and integration["palettePath"]
    if integration["id"] == "kitty":
        # Kitty switches its include line to the shipped <theme-id>.conf.
        assert (root / "desktop/kitty" / integration["palette"]).is_file()
    else:
        output_path = integration["palettePath"].replace("{config}", "${XDG_CONFIG_HOME:-$HOME/.config}")
        expected_output = f'--{integration["id"]}-output "{output_path}{integration["palette"]}"'
        assert expected_output in appearance, (
            f"{integration['id']} palette output drifted: expected {expected_output}"
        )
    assert integration["detail"] and integration["note"]
PY
pass "factory terminal catalogue matches installed configs and Witty is the default"
python3 - "$REPO_ROOT" <<'PY'
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
factory = json.loads((root / "profiles/factory.json").read_text())
integrations = factory["paletteApplications"]
ids = [item["id"] for item in integrations]
assert ids == ["btop", "cava"], ids
assert len(ids) == len(set(ids)), "duplicate palette application id"
assert all(item["role"] == "optional" for item in integrations)
assert all(item["package"] == item["id"] for item in integrations)
package_metadata = (root / "packaging/PKGBUILD").read_text()
optdepends_match = re.search(r"(?ms)^optdepends=\(\n(.*?)^\)", package_metadata)
assert optdepends_match, "packaging/PKGBUILD has no optdepends array"
optdepends = optdepends_match.group(1)
appearance = (root / "lib/hornero/apply-appearance.sh").read_text()
output_flags = {"btop": "--btop-output", "cava": "--cava-output"}
for item in integrations:
    config = root / item["configSource"]
    assert config.is_file(), f"missing {item['id']} source: {config}"
    assert item["configPath"].startswith("{config}/")
    assert item["theme"] in config.read_text(), f"{item['id']} does not select {item['theme']}"
    theme_path = root / item["themeSource"]
    assert theme_path.is_file(), f"missing {item['id']} packaged palette theme: {theme_path}"
    assert re.search(rf"^\s*'{re.escape(item['package'])}:", optdepends, re.M), (
        f"{item['id']} has no matching package optdep"
    )
    assert item["detail"] and item["note"] and item["category"]
    output = item["themePath"].removeprefix("{config}")
    assert output_flags[item["id"]] in appearance and output in appearance, (
        f"{item['id']} palette path is not generated by the appearance renderer"
    )
PY
pass "factory palette application catalogue matches packaged configs, optional packages, and renderer outputs"
python3 - "$REPO_ROOT" <<'PY'
import json, re, sys, tomllib
from pathlib import Path
root = Path(sys.argv[1])
for tid in ("hornero-signal-night", "hornero-signal-day"):
    theme = json.loads((root / "profiles/themes" / tid / "theme.json").read_text())
    toml = tomllib.loads((root / "desktop/alacritty" / f"{tid}.toml").read_text())
    assert toml["colors"]["primary"]["background"] == theme["palette"]["base"]
    assert toml["colors"]["primary"]["foreground"] == theme["palette"]["ink"]
    assert list(toml["colors"]["normal"].values()) + list(toml["colors"]["bright"].values()) == theme["terminal"]
night = json.loads((root / "profiles/themes/hornero-signal-night/theme.json").read_text())
ghostty = dict(re.findall(r"^palette = ([0-9]+)=(#[0-9A-F]{6})$",
               (root / "desktop/ghostty/themes/Hornero Dynamic").read_text(), re.M))
assert [ghostty[str(i)] for i in range(16)] == night["terminal"]
witty = dict(re.findall(r"^palette = ([0-9]+)=(#[0-9A-F]{6})$",
             (root / "desktop/witty/themes/Hornero Dynamic").read_text(), re.M))
assert [witty[str(i)] for i in range(16)] == night["terminal"]
PY
pass "Alacritty static variants, Ghostty, and Witty fallbacks match the Signal theme roles"
# No runtime dependency on ulises-jeremias/dotfiles in anything new or
# materialized: that repo is a read-only extraction source (provenance
# mentions in DECISIONS/docs stay allowlisted per AGENTS.md).
# NOTE: this test file itself is excluded from the search below because it
# necessarily spells out the forbidden patterns to assert their absence.
if grep -rn "git clone.*dotfiles\|curl.*dotfiles\|wget.*dotfiles\|github.com/ulises-jeremias/dotfiles.*clone\|raw.githubusercontent.*dotfiles" \
    "$REPO_ROOT/desktop/kitty" "$REPO_ROOT/desktop/alacritty" "$REPO_ROOT/desktop/ghostty" \
    "$REPO_ROOT/desktop/witty" \
    "$REPO_ROOT/desktop/hypr" "$REPO_ROOT/desktop/qt6ct" \
    "$REPO_ROOT/profiles/factory.json" "$REPO_ROOT/lib/hornero/signal_render.py" \
    2>/dev/null | grep -v "test_desktop_integration" ; then
  fail "new desktop-integration files reference a dotfiles runtime fetch"
fi
pass "no dotfiles runtime dependency in desktop-integration files"

# Theme switch re-themes kitty + libadwaita atomically (Preview 2 QA: light
# shell with a dark terminal, or Adwaita-blue GTK4 under dark, is a
# half-applied desktop). Exercises the installed lib against the TMP stage.
export XDG_CONFIG_HOME="$TMP_HOME/.config" XDG_DATA_HOME="$TMP_HOME/.local/share"
export HOME="$TMP_HOME" REPO_ROOT="$REPO_ROOT"
bash -c '
    source "$REPO_ROOT/lib/hornero/apply-appearance.sh"
    _hornero_appearance_sync_kitty hornero-signal-day
    grep -qx "include hornero-signal-day.conf" "$XDG_CONFIG_HOME/kitty/kitty.conf" || exit 11
    _hornero_appearance_sync_recolor hornero-signal-day
    cmp -s "$XDG_DATA_HOME/themes/Hornero-Signal-Day/gtk-4.0/recolor.css" \
           "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" || exit 12
    _hornero_appearance_sync_kitty pampa
    grep -qx "include pampa.conf" "$XDG_CONFIG_HOME/kitty/kitty.conf" || exit 15
    _hornero_appearance_sync_kitty hornero-signal-night
    grep -qx "include hornero-signal-night.conf" "$XDG_CONFIG_HOME/kitty/kitty.conf" || exit 13
    _hornero_appearance_sync_recolor catppuccin-latte
    cmp -s "$XDG_DATA_HOME/themes/Hornero-Signal-Day/gtk-4.0/recolor.css" \
           "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" || exit 14
    # Kitty sync still writes hornero-colors.conf even when kitty.conf is absent.
    rm -f "$XDG_CONFIG_HOME/kitty/kitty.conf" "$XDG_CONFIG_HOME/kitty/hornero-colors.conf"
    _hornero_appearance_sync_kitty hornero-signal-day
    [[ -s "$XDG_CONFIG_HOME/kitty/hornero-colors.conf" ]] || exit 16
    # Recolor falls back to system GTK theme dir when user themes dir lacks the tree.
    sys_themes="$HOME/sys-themes"
    mkdir -p "$sys_themes"
    cp -a "$XDG_DATA_HOME/themes/Hornero-Signal-Day" "$sys_themes/"
    rm -rf "$XDG_DATA_HOME/themes/Hornero-Signal-Day"
    rm -f "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
    HORNERO_SYSTEM_GTK_THEMES_DIR="$sys_themes" _hornero_appearance_sync_recolor hornero-signal-day
    cmp -s "$sys_themes/Hornero-Signal-Day/gtk-4.0/recolor.css" \
           "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" || exit 17
  ' || fail "theme switch does not re-theme kitty + recolor atomically ($?)"
pass "theme switch re-themes kitty + libadwaita recolor"

# 15. Veasel desktop integration: keybindings, window rules, launcher & theme sync.
grep -Fq 'hl.bind("SUPER + A", hl.dsp.exec_cmd("hornero-veasel desktop"))' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland SUPER + A is not wired to hornero-veasel desktop"
grep -Fq 'hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("hornero-veasel tui"))' \
  "$TMP_HOME/.config/hypr/hyprland.lua.d/keybindings.lua" \
  || fail "Hyprland SUPER + SHIFT + A is not wired to hornero-veasel tui"
grep -Fq 'name = "veasel-desktop"' "$TMP_HOME/.config/hypr/hyprland.lua.d/window-rules.lua" \
  || fail "Hyprland window-rules.lua missing veasel-desktop rule"
grep -Fq 'name = "veasel-tui-float"' "$TMP_HOME/.config/hypr/hyprland.lua.d/window-rules.lua" \
  || fail "Hyprland window-rules.lua missing veasel-tui-float rule"
grep -Fq 'Mod+A hotkey-overlay-title="Open Veasel AI Workspace" { spawn "hornero-veasel" "desktop"; }' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Mod+A is not wired to hornero-veasel desktop"
grep -Fq 'Mod+Shift+A hotkey-overlay-title="Open Veasel TUI" { spawn "hornero-veasel" "tui"; }' \
  "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri Mod+Shift+A is not wired to hornero-veasel tui"
grep -Fq 'com\.veasel\.desktop' "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri config.kdl missing veasel-desktop window rule"
grep -Fq 'com\.horneroos\.veasel-tui' "$TMP_HOME/.config/niri/config.kdl" \
  || fail "Niri config.kdl missing veasel-tui window rule"
pass "Veasel keybindings and Wayland window rules wired in Hyprland and Niri"

# hornero-veasel launches veasel-desktop when installed, and falls back to terminal veasel when absent.
VEASEL_STUB_DIR="$TMP_HOME/veasel-stubs"
mkdir -p "$VEASEL_STUB_DIR"
cat > "$VEASEL_STUB_DIR/veasel-desktop" <<'STUB'
#!/usr/bin/env bash
printf 'desktop\n' >> "$VEASEL_STUB_LOG"
STUB
cat > "$VEASEL_STUB_DIR/veasel" <<'STUB'
#!/usr/bin/env bash
printf 'cli\n' >> "$VEASEL_STUB_LOG"
STUB
cat > "$VEASEL_STUB_DIR/veasel-tui" <<'STUB'
#!/usr/bin/env bash
printf 'tui\n' >> "$VEASEL_STUB_LOG"
STUB
cat > "$VEASEL_STUB_DIR/kitty" <<'STUB'
#!/usr/bin/env bash
printf 'kitty:%s\n' "$*" >> "$VEASEL_STUB_LOG"
STUB
cat > "$VEASEL_STUB_DIR/witty" <<'STUB'
#!/usr/bin/env bash
printf 'witty:%s\n' "$*" >> "$VEASEL_STUB_LOG"
STUB
chmod +x "$VEASEL_STUB_DIR"/*

VEASEL_LOG="$TMP_HOME/veasel.log"
: > "$VEASEL_LOG"
VEASEL_STUB_LOG="$VEASEL_LOG" \
  HYPRLAND_INSTANCE_SIGNATURE="" NIRI_SOCKET="" \
  HORNERO_VEASEL_DESKTOP_BIN="$VEASEL_STUB_DIR/veasel-desktop" \
  "$REPO_ROOT/bin/hornero-veasel" desktop
grep -Fxq 'desktop' "$VEASEL_LOG" || fail "hornero-veasel desktop did not launch veasel-desktop"

: > "$VEASEL_LOG"
VEASEL_STUB_LOG="$VEASEL_LOG" \
  HYPRLAND_INSTANCE_SIGNATURE="" NIRI_SOCKET="" \
  HORNERO_VEASEL_DESKTOP_BIN="$VEASEL_STUB_DIR/missing-desktop" \
  HORNERO_VEASEL_BIN="$VEASEL_STUB_DIR/veasel" \
  HORNERO_TERMINAL_BIN="$VEASEL_STUB_DIR/witty" \
  "$REPO_ROOT/bin/hornero-veasel" desktop
grep -Fq "witty:--class=com.horneroos.veasel-tui -e $VEASEL_STUB_DIR/veasel" "$VEASEL_LOG" \
  || fail "hornero-veasel desktop did not fall back to Witty with reverse-DNS class"

: > "$VEASEL_LOG"
VEASEL_STUB_LOG="$VEASEL_LOG" \
  HYPRLAND_INSTANCE_SIGNATURE="" NIRI_SOCKET="" \
  HORNERO_VEASEL_DESKTOP_BIN="$VEASEL_STUB_DIR/missing-desktop" \
  HORNERO_VEASEL_BIN="$VEASEL_STUB_DIR/veasel" \
  HORNERO_TERMINAL_BIN="$VEASEL_STUB_DIR/kitty" \
  "$REPO_ROOT/bin/hornero-veasel" desktop
grep -Fq "kitty:--class veasel-tui -e $VEASEL_STUB_DIR/veasel" "$VEASEL_LOG" \
  || fail "hornero-veasel desktop did not fall back to terminal veasel"

: > "$VEASEL_LOG"
VEASEL_STUB_LOG="$VEASEL_LOG" \
  HYPRLAND_INSTANCE_SIGNATURE="" NIRI_SOCKET="" \
  HORNERO_VEASEL_TUI_BIN="$VEASEL_STUB_DIR/veasel-tui" \
  HORNERO_TERMINAL_BIN="$VEASEL_STUB_DIR/witty" \
  "$REPO_ROOT/bin/hornero-veasel" tui
grep -Fq "witty:--class=com.horneroos.veasel-tui -e $VEASEL_STUB_DIR/veasel-tui" "$VEASEL_LOG" \
  || fail "hornero-veasel tui did not launch veasel-tui in Witty floating terminal"

: > "$VEASEL_LOG"
VEASEL_STUB_LOG="$VEASEL_LOG" \
  HYPRLAND_INSTANCE_SIGNATURE="" NIRI_SOCKET="" \
  HORNERO_VEASEL_TUI_BIN="$VEASEL_STUB_DIR/veasel-tui" \
  HORNERO_TERMINAL_BIN="$VEASEL_STUB_DIR/kitty" \
  "$REPO_ROOT/bin/hornero-veasel" tui
grep -Fq "kitty:--class veasel-tui -e $VEASEL_STUB_DIR/veasel-tui" "$VEASEL_LOG" \
  || fail "hornero-veasel tui did not launch veasel-tui in floating terminal"
pass "hornero-veasel desktop/fallback/tui launcher paths work for Witty and Kitty"

# hornero-fetch detects Witty for native Kitty graphics protocol image logos.
FETCH_STUB_DIR="$TMP_HOME/fetch-stubs"
FETCH_LOG="$TMP_HOME/fetch.log"
FETCH_IMG="$TMP_HOME/witty-logo.png"
mkdir -p "$FETCH_STUB_DIR"
printf 'PNG' > "$FETCH_IMG"
cat > "$FETCH_STUB_DIR/fastfetch" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$HORNERO_TEST_FETCH_LOG"
STUB
chmod +x "$FETCH_STUB_DIR/fastfetch"
TERM=xterm-witty TERM_PROGRAM=witty HORNERO_FETCH_ASSUME_TTY=1 \
  HOME="$TMP_HOME" XDG_CONFIG_HOME="$TMP_HOME/.config" XDG_DATA_HOME="$TMP_HOME/.local/share" \
  HORNERO_TEST_FETCH_LOG="$FETCH_LOG" PATH="$FETCH_STUB_DIR:/usr/bin:/bin" \
  "$REPO_ROOT/bin/hornero-fetch" --logo image --image "$FETCH_IMG"
grep -Fq -- '--logo-type kitty-direct' "$FETCH_LOG" \
  || fail "hornero-fetch did not enable kitty-direct image logo in Witty"
TERM=xterm-256color TERM_PROGRAM=alacritty HORNERO_FETCH_ASSUME_TTY=1 \
  HOME="$TMP_HOME" XDG_CONFIG_HOME="$TMP_HOME/.config" XDG_DATA_HOME="$TMP_HOME/.local/share" \
  HORNERO_TEST_FETCH_LOG="$FETCH_LOG" PATH="$FETCH_STUB_DIR:/usr/bin:/bin" \
  "$REPO_ROOT/bin/hornero-fetch" --logo image --image "$FETCH_IMG"
grep -Fq -- '--logo-type file-raw' "$FETCH_LOG" \
  || fail "hornero-fetch did not fall back to ANSI logo outside Kitty-graphics terminals"
pass "hornero-fetch detects Witty Kitty graphics protocol"

# Veasel theme sync: strict no-op when ~/.config/veasel is absent; updates tui-theme when present.
HOME="$TMP_HOME" XDG_CONFIG_HOME="$TMP_HOME/.config" REPO_ROOT="$REPO_ROOT" \
  bash -c '
    set -euo pipefail
    source "$REPO_ROOT/lib/hornero/apply-appearance.sh"
    rm -rf "$XDG_CONFIG_HOME/veasel"
    _hornero_appearance_sync_veasel dark
    [[ ! -e "$XDG_CONFIG_HOME/veasel" ]] || exit 21
    mkdir -p "$XDG_CONFIG_HOME/veasel"
    _hornero_appearance_sync_veasel dark
    [[ "$(cat "$XDG_CONFIG_HOME/veasel/tui-theme")" == "hornero-signal-night" ]] || exit 22
    _hornero_appearance_sync_veasel light
    [[ "$(cat "$XDG_CONFIG_HOME/veasel/tui-theme")" == "hornero-signal-day" ]] || exit 23
    HORNERO_SYNC_VEASEL=0 _hornero_appearance_sync_veasel dark
    [[ "$(cat "$XDG_CONFIG_HOME/veasel/tui-theme")" == "hornero-signal-day" ]] || exit 24
  ' || fail "Veasel theme sync hook failed ($?)"
pass "Veasel theme sync updates tui-theme only when config dir exists and respects opt-out"

echo "test_desktop_integration.sh: ALL GREEN"
