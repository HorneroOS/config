#!/usr/bin/env bash
# test_materialize.sh - materialize into a temp HOME and validate the result.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TMP_HOME"' EXIT

echo "TEST-HOME: $TMP_HOME"
"$REPO_ROOT/scripts/materialize.sh" --dest "$TMP_HOME"

check() {
  if [[ -e "$TMP_HOME/$1" ]]; then
    echo "TEST-PASS: installed $1"
  else
    echo "TEST-FAIL: missing $1" >&2
    exit 1
  fi
}

check ".config/hypr/hyprland.lua"
check ".config/hypr/hyprland.lua.d/monitors.lua"
check ".config/hypr/hyprland.lua.d/keybindings.lua"
check ".config/hypr/hypridle.conf"
check ".config/hypr/hyprlock.conf"
check ".config/hypr/hyprland.lua.d/helpers.lua"
# Packaged Quickshell modules are discovered from Qt's system import path.
# Development overrides must not leak into the normal compositor session.
if grep -Eq '"(QML2?_IMPORT_PATH|QS_PLUGIN_PATH|HORNERO_LIB_DIR)"' \
    "$TMP_HOME/.config/hypr/hyprland.lua.d/environment.lua"; then
  echo "TEST-FAIL: Hyprland defaults shadow packaged Quickshell modules" >&2
  exit 1
fi
echo "TEST-PASS: Hyprland defaults use packaged Quickshell module paths"
check ".config/niri/config.kdl"
check ".config/xdg-desktop-portal/niri-portals.conf"
check ".config/xdg-desktop-portal/hyprland-portals.conf"
# PR-COMP-4 experimental sessions: provided configs + portals + sessions.
check ".config/mango/config.conf"
check ".config/sway/config"
check ".config/scroll/config"
check ".config/miracle-wm/config.yaml"
check ".config/labwc/rc.xml"
check ".config/xdg-desktop-portal/mango-portals.conf"
check ".config/xdg-desktop-portal/sway-portals.conf"
check ".config/xdg-desktop-portal/scroll-portals.conf"
check ".config/xdg-desktop-portal/miracle-wm-portals.conf"
check ".config/xdg-desktop-portal/labwc-portals.conf"
check ".local/share/wayland-sessions/hornero-hyprland.desktop"
check ".local/share/wayland-sessions/hornero-labwc.desktop"
grep -Fq 'horneroctl shell start --yes' "$TMP_HOME/.config/sway/config"
grep -q '^default=wlr;gtk;$' "$TMP_HOME/.config/xdg-desktop-portal/sway-portals.conf"
grep -q '^default=gtk;$' "$TMP_HOME/.config/xdg-desktop-portal/niri-portals.conf"
grep -q '^org.freedesktop.impl.portal.FileChooser=gtk;$' "$TMP_HOME/.config/xdg-desktop-portal/niri-portals.conf"
grep -q '^org.freedesktop.impl.portal.Screencast=gnome;$' "$TMP_HOME/.config/xdg-desktop-portal/niri-portals.conf"
grep -Fq 'NIRI_SOCKET=' "$TMP_HOME/.config/niri/config.kdl"
grep -Fq 'niri.$WAYLAND_DISPLAY.*.sock' "$TMP_HOME/.config/niri/config.kdl"
grep -Fq 'niri msg --json outputs' "$TMP_HOME/.config/niri/config.kdl"
grep -Fq 'horneroctl shell start --yes' "$TMP_HOME/.config/niri/config.kdl"
grep -q 'Mod+Shift+B.*layoutPicker' "$TMP_HOME/.config/niri/config.kdl"
check ".config/pipewire/pipewire.conf.d/10-hornero-studio-balanced.conf"
check ".config/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf"
check ".config/wireplumber/wireplumber.conf.d/52-hornero-studio-nosuspend.conf"
check ".config/hornero/bluetooth/main.conf"
grep -q '^AutoEnable = true$' "$TMP_HOME/.config/hornero/bluetooth/main.conf" \
  && echo "TEST-PASS: BlueZ template keeps AutoEnable=true" \
  || { echo "TEST-FAIL: BlueZ template AutoEnable" >&2; exit 1; }
check ".config/hornero/studio-audio/low-latency.conf"
check ".config/hornero/studio-audio/advanced.conf"
check ".config/hornero/studio-audio/jack-daw-low-latency.conf"
check ".config/hornero/studio-audio/studio-virtual-routing.conf"
check ".config/hornero/studio-presets/presets.json"
check ".config/hornero/studio-presets/obs-studio/basic.ini"
check ".config/hornero/studio-presets/obs-studio/vaapi-1080p60.ini"
check ".config/hornero/studio-presets/obs-studio/nvenc-1080p60.ini"
check ".config/hornero/studio-presets/pipewire/audio-interface-128-48k.conf"
check ".config/hornero/studio-presets/pipewire/jack-daw-256-48k.conf"
check ".config/hornero/studio-presets/pipewire/studio-virtual-routing.conf"
check ".config/hornero/studio-storage/storage-policy.json"
check ".config/hornero/apps/policy.json"
check ".local/share/applications/hornero-apps.desktop"
check ".local/share/applications/hornero-appimage-import.desktop"
check ".config/systemd/user/app-models.slice"
check ".config/systemd/user/app-agents.slice"
check ".config/systemd/user/app-games.slice"
check ".config/systemd/user/app-studio.slice"
check ".config/systemd/user/hornero-flathub-setup.service"
check ".config/systemd/user/ollama.service.d/10-hornero.conf"
check ".config/systemd/user/llama-server@.service.d/10-hornero.conf"
check ".config/kitty/kitty.conf"
check ".config/alacritty/alacritty.toml"
check ".config/alacritty/hornero-signal-night.toml"
check ".config/alacritty/hornero-signal-day.toml"
check ".config/alacritty/hornero-colors.toml"
check ".config/ghostty/config.ghostty"
check ".config/ghostty/themes/Hornero Dynamic"
check ".config/witty/config.witty"
check ".config/witty/themes/Hornero Dynamic"
check ".config/gtk-3.0/settings.ini"
check ".gtkrc-2.0"
check ".config/fontconfig/fonts.conf"
check ".config/fastfetch/config.jsonc"
check ".config/btop/btop.conf"
check ".config/btop/themes/Hornero Dynamic.theme"
check ".config/cava/config"
check ".config/cava/themes/Hornero Dynamic"
check ".config/Thunar/uca.xml"
check ".config/yazi/yazi.toml"
check ".config/yazi/keymap.toml"
check ".config/yazi/init.lua"
[[ ! -e "$TMP_HOME/.config/copyq/copyq.conf" ]] \
  && echo "TEST-PASS: retired copyq.conf not materialized" \
  || { echo "TEST-FAIL: retired copyq.conf was materialized" >&2; exit 1; }
check ".config/handlr/handlr.toml"
check ".config/git/config"
check ".config/git/ignore"
check ".local/lib/hornero/gtk-theme-manager.sh"
check ".local/lib/hornero/wallpaper-resolver.sh"
check ".local/bin/hornero-gtk-theme"
check ".local/bin/hornero-hyprlock-theme"
check ".local/bin/hornero-appearance"
# hornero-launcher and hornero-power-menu are horneroctl/shell verbs;
# hornero-clipboard and hornero-polkit-fallback wrap native shell/fallback paths.
check ".local/bin/hornero-clipboard"
check ".local/bin/hornero-polkit-fallback"
check ".local/bin/hornero-night-mode"
check ".local/bin/hornero-wallpaper-set"
check ".local/bin/hornero-wallpaper-current"
check ".local/bin/hornero-flathub-ensure"
for photo in \
  buenos-aires-nocturno/buenos-aires-skyline-night.jpg \
  fin-del-mundo/beagle-channel-ship-dusk.jpg \
  sierras/condorito-sierra-panorama.jpg; do
  [[ -f "$TMP_HOME/.local/share/hornero/wallpapers/$photo" ]] \
    || { echo "TEST-FAIL: photo wallpaper not staged: $photo" >&2; exit 1; }
done
echo "TEST-PASS: shipped wallpaper collection staged"
if command -v rsvg-convert >/dev/null 2>&1; then
  expected_wp="$TMP_HOME/.local/share/hornero/wallpapers/hornero-signal-night/hornero-signal-night-01.png"
  wp_ptr="$TMP_HOME/.local/state/hornero/wallpaper/path"
  [[ -f "$expected_wp" ]] || { echo "TEST-FAIL: flagship Signal Night wallpaper not rendered" >&2; exit 1; }
  grep -qx "$expected_wp" "$wp_ptr" || { echo "TEST-FAIL: default wallpaper pointer missing/wrong" >&2; exit 1; }
  echo "TEST-PASS: default Signal Night wallpaper pointer seeded"
fi

# theme packs: every curated pack in profiles/themes lands in canonical
# hornero/* (rows 1+8). The expected count is derived from the repo so
# adding a theme pack never breaks this test.
expected=$(find "$REPO_ROOT/profiles/themes" -maxdepth 2 -name theme.json | wc -l)
count=$(find "$TMP_HOME/.local/share/hornero/themes" -maxdepth 2 -name theme.json | wc -l)
if [[ $count -eq $expected ]]; then
  echo "TEST-PASS: $count theme packs materialized to hornero/themes"
else
  echo "TEST-FAIL: expected $expected theme packs in hornero/themes, found $count" >&2
  exit 1
fi
if [[ -f "$TMP_HOME/.local/share/hornero/themes/contrast-gates.json" \
  && -f "$TMP_HOME/.local/share/hornero/chromatic/templates/kitty.json" \
  && -f "$TMP_HOME/.local/share/hornero/chromatic/templates/kitty.conf.tmpl" ]]; then
  echo "TEST-PASS: gate table and Chromatic templates materialized"
else
  echo "TEST-FAIL: missing contrast-gates.json or chromatic templates in hornero/" >&2
  exit 1
fi
if [[ -f "$TMP_HOME/.local/share/hornero/themes/wallpapers.manifest.json" ]]; then
  echo "TEST-PASS: theme manifest in hornero/themes"
else
  echo "TEST-FAIL: missing hornero/themes/wallpapers.manifest.json" >&2
  exit 1
fi
if [[ -d "$TMP_HOME/.local/share/hornero/shell-presets" ]]; then
  echo "TEST-PASS: canonical hornero/shell-presets exists"
else
  echo "TEST-FAIL: missing hornero/shell-presets" >&2
  exit 1
fi
diff -r "$REPO_ROOT/profiles/shell-presets" "$TMP_HOME/.local/share/hornero/shell-presets" >/dev/null 2>&1 \
  && echo "TEST-PASS: pinned shell presets materialize byte-exactly" \
  || { echo "TEST-FAIL: materialized shell preset catalogue differs" >&2; exit 1; }
if [[ -d "$TMP_HOME/.local/share/hornero/nests" ]]; then
  echo "TEST-PASS: canonical hornero/nests exists"
else
  echo "TEST-FAIL: missing hornero/nests" >&2
  exit 1
fi
diff -r "$REPO_ROOT/profiles/nests" "$TMP_HOME/.local/share/hornero/nests" >/dev/null 2>&1 \
  && echo "TEST-PASS: Hornero nests materialize byte-exactly" \
  || { echo "TEST-FAIL: materialized nests catalogue differs" >&2; exit 1; }
if [[ -d "$TMP_HOME/.local/share/hornero/personalities" ]]; then
  echo "TEST-PASS: canonical hornero/personalities exists"
else
  echo "TEST-FAIL: missing hornero/personalities" >&2
  exit 1
fi
diff -r "$REPO_ROOT/profiles/personalities" "$TMP_HOME/.local/share/hornero/personalities" >/dev/null 2>&1 \
  && echo "TEST-PASS: Hornero personalities materialize byte-exactly" \
  || { echo "TEST-FAIL: materialized personalities catalogue differs" >&2; exit 1; }
# factory default parses, but materialize never writes a user-root shell.json
# (path-contract row 6: user file owned by the shell runtime; packaging is
# the only writer of the system default /etc/xdg/hornero/shell.json)
if python3 -c "import json; json.load(open('$REPO_ROOT/shell/shell.default.json'))" 2>/dev/null; then
  echo "TEST-PASS: shell factory default parses"
else
  echo "TEST-FAIL: shell/shell.default.json does not parse" >&2
  exit 1
fi
if [[ -e "$TMP_HOME/.config/hornero/shell.json" ]]; then
  echo "TEST-FAIL: materialize wrote user-root hornero/shell.json (must not)" >&2
  exit 1
fi
echo "TEST-PASS: no user-root hornero/shell.json materialized"
# --dest hermeticity: a temp dest distinct from HOME must not leak into ambient XDG
herm_xdg="$(mktemp -d)"
herm_dest="$(mktemp -d)"
if HOME="$TMP_HOME" XDG_DATA_HOME="$herm_xdg" XDG_CONFIG_HOME="$herm_xdg/config" \
    XDG_STATE_HOME="$herm_xdg/state" XDG_CACHE_HOME="$herm_xdg/cache" \
    "$REPO_ROOT/scripts/materialize.sh" --dest "$herm_dest" >/dev/null; then
  if [[ -z $(find "$herm_xdg" -mindepth 1 2>/dev/null || true) ]]; then
    echo "TEST-PASS: --dest hermetic with ambient XDG set"
  else
    echo "TEST-FAIL: --dest leaked into ambient XDG ($herm_xdg)" >&2
    find "$herm_xdg" -mindepth 1 >&2 || true
    rm -rf "$herm_xdg" "$herm_dest"
    exit 1
  fi
  if [[ -f "$herm_dest/.local/share/hornero/themes/wallpapers.manifest.json" ]] \
    && [[ -d "$herm_dest/.local/share/hornero/themes" ]]; then
    echo "TEST-PASS: hermetic dest holds canonical catalogue"
  else
    echo "TEST-FAIL: hermetic dest missing canonical catalogue" >&2
    rm -rf "$herm_xdg" "$herm_dest"
    exit 1
  fi
else
  echo "TEST-FAIL: hermetic rerun failed" >&2
  rm -rf "$herm_xdg" "$herm_dest"
  exit 1
fi
rm -rf "$herm_xdg" "$herm_dest"

# installed git config parses and carries no identity
if git config --file "$TMP_HOME/.config/git/config" --list >/dev/null 2>&1; then
  echo "TEST-PASS: installed git config parses"
else
  echo "TEST-FAIL: installed git config does not parse" >&2
  exit 1
fi
if grep -rn -- "^\[user\]" "$TMP_HOME/.config/git/" 2>/dev/null; then
  echo "TEST-FAIL: identity stanza materialized" >&2
  exit 1
fi
echo "TEST-PASS: no identity in installed git config"

# executables survived with +x
for f in "$TMP_HOME/.local/bin/hornero-gtk-theme" "$TMP_HOME/.local/bin/hornero-hyprlock-theme" \
         "$TMP_HOME/.local/bin/hornero-appearance" \
         "$TMP_HOME/.local/bin/hornero-clipboard" \
         "$TMP_HOME/.local/bin/hornero-polkit-fallback" \
         "$TMP_HOME/.local/bin/hornero-night-mode" \
         "$TMP_HOME/.local/bin/hornero-flathub-ensure" \
         "$TMP_HOME/.local/bin/hornero-wallpaper-set" "$TMP_HOME/.local/bin/hornero-wallpaper-current"; do
  if [[ -x $f ]]; then
    echo "TEST-PASS: executable $f"
  else
    echo "TEST-FAIL: not executable: $f" >&2
    exit 1
  fi
done

# notification daemons that would steal org.freedesktop.Notifications
for u in dunst mako swaync; do
  link="$TMP_HOME/.config/systemd/user/$u.service"
  if [[ -L $link && $(readlink "$link") == /dev/null ]]; then
    echo "TEST-PASS: $u.service masked"
  else
    echo "TEST-FAIL: $u.service not masked" >&2
    exit 1
  fi
done
for svc in org.knopwob.dunst.service fr.emersion.mako.service org.erikreider.swaync.service; do
  f="$TMP_HOME/.local/share/dbus-1/services/$svc"
  if grep -q '^Exec=/bin/false' "$f" 2>/dev/null; then
    echo "TEST-PASS: D-Bus activation shadowed: $svc"
  else
    echo "TEST-FAIL: D-Bus activation not shadowed: $svc" >&2
    exit 1
  fi
done
# a user-authored unit is kept, and re-running stays idempotent
printf '[Service]\nExecStart=/bin/true\n' > "$TMP_HOME/.config/systemd/user/dunst.service.tmp"
rm "$TMP_HOME/.config/systemd/user/dunst.service"
mv "$TMP_HOME/.config/systemd/user/dunst.service.tmp" "$TMP_HOME/.config/systemd/user/dunst.service"
bash "$REPO_ROOT/scripts/materialize.sh" --dest "$TMP_HOME" >/dev/null
if [[ ! -L "$TMP_HOME/.config/systemd/user/dunst.service" ]]; then
  echo "TEST-PASS: user-authored dunst.service kept"
else
  echo "TEST-FAIL: user-authored dunst.service replaced" >&2
  exit 1
fi

# Bluetooth/WirePlumber and user-editable configs are seeded once, never overwritten
printf '%s\n' '# user edit' >> "$TMP_HOME/.config/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf"
printf '%s\n' '-- user monitor edit' >> "$TMP_HOME/.config/hypr/hyprland.lua.d/monitors-user.lua"
printf '%s\n' '// user niri edit' >> "$TMP_HOME/.config/niri/config.kdl"
printf '%s\n' '# user kitty edit' >> "$TMP_HOME/.config/kitty/kitty.conf"
printf '%s\n' '# user yazi edit' >> "$TMP_HOME/.config/yazi/yazi.toml"
printf '%s\n' '{"verifiedOnly": true}' > "$TMP_HOME/.config/hornero/apps/policy.json"
mkdir -p "$TMP_HOME/.local/state/hornero/wallpaper"
printf '%s\n' '/tmp/user-custom-wallpaper.png' > "$TMP_HOME/.local/state/hornero/wallpaper/path"
bash "$REPO_ROOT/scripts/materialize.sh" --dest "$TMP_HOME" >/dev/null
if grep -q '# user edit' "$TMP_HOME/.config/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf"; then
  echo "TEST-PASS: user-edited WirePlumber Bluetooth policy kept on rerun"
else
  echo "TEST-FAIL: materialize overwrote user-edited WirePlumber Bluetooth policy" >&2
  exit 1
fi
for preserved in \
  ".config/hypr/hyprland.lua.d/monitors-user.lua:user monitor edit" \
  ".config/niri/config.kdl:user niri edit" \
  ".config/kitty/kitty.conf:user kitty edit" \
  ".config/yazi/yazi.toml:user yazi edit" \
  ".config/hornero/apps/policy.json:verifiedOnly" \
  ".local/state/hornero/wallpaper/path:user-custom-wallpaper.png"; do
  rel="${preserved%%:*}"
  marker="${preserved#*:}"
  if grep -q "$marker" "$TMP_HOME/$rel"; then
    echo "TEST-PASS: user-edited $rel kept on rerun"
  else
    echo "TEST-FAIL: materialize overwrote user-edited $rel" >&2
    exit 1
  fi
done

# repo-level validation still green
"$REPO_ROOT/scripts/validate.sh"
echo "test_materialize.sh: ALL GREEN"
