#!/usr/bin/env bash
# Packaged user seeding (seed-user.sh): missing-only, idempotent, and
# never overwrites a file the user already owns.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo_root/scripts/seed-user.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

skel="$work/skel"
xdg="$work/xdg"
share="$work/share"
dest="$work/home"

mkdir -p "$skel/.config/hypr/hyprland.lua.d" "$skel/.config/environment.d" \
  "$skel/.config/ghostty" "$skel/.config/witty" "$skel/.config/yazi" "$share/thunar" \
  "$xdg/git" "$share/bin" "$share/wallpapers/hornero-signal-night" \
  "$dest/.config/hypr" "$dest/.local/bin"

printf 'factory entrypoint\n' >"$skel/.config/hypr/hyprland.lua"
printf 'factory module\n' >"$skel/.config/hypr/hyprland.lua.d/autostart.lua"
printf 'PATH line\n' >"$skel/.config/environment.d/50-hornero-path.conf"
printf 'theme = Hornero Dynamic\n' >"$skel/.config/ghostty/config.ghostty"
printf 'theme = Hornero Dynamic\n' >"$skel/.config/witty/config.witty"
printf '[mgr]\nshow_hidden = true\n' >"$skel/.config/yazi/yazi.toml"
printf '<actions/>\n' >"$share/thunar/uca.xml"
printf 'factory zshrc\n' >"$skel/.zshrc"
printf '[user]\n\tname =\n' >"$xdg/git/config"
printf '#!/bin/sh\nexit 0\n' >"$share/bin/hornero-fake-helper"
chmod 755 "$share/bin/hornero-fake-helper"
printf 'fake-png\n' >"$share/wallpapers/hornero-signal-night/hornero-signal-night-01.png"

# Pre-existing user files that must survive byte-for-byte.
printf 'MY OWN HYPRLAND\n' >"$dest/.config/hypr/hyprland.lua"
printf 'my own helper\n' >"$dest/.local/bin/hornero-fake-helper"

export HORNERO_SEED_SKEL="$skel" HORNERO_SEED_XDG="$xdg" HORNERO_SEED_SHARE="$share"

# Dry run writes nothing.
bash "$script" --dest "$dest" --dry-run >/dev/null
[[ ! -e $dest/.config/environment.d/50-hornero-path.conf ]] || {
  echo "FAIL: dry run wrote files" >&2; exit 1; }
[[ ! -e $dest/.local/state/hornero/wallpaper/path ]] || {
  echo "FAIL: dry run wrote wallpaper pointer" >&2; exit 1; }

bash "$script" --dest "$dest"

grep -qx 'MY OWN HYPRLAND' "$dest/.config/hypr/hyprland.lua" || {
  echo "FAIL: user hyprland.lua was overwritten" >&2; exit 1; }
grep -qx 'factory module' "$dest/.config/hypr/hyprland.lua.d/autostart.lua" || {
  echo "FAIL: missing hypr module not seeded" >&2; exit 1; }
grep -qx 'PATH line' "$dest/.config/environment.d/50-hornero-path.conf" || {
  echo "FAIL: environment.d not seeded" >&2; exit 1; }
grep -qx 'theme = Hornero Dynamic' "$dest/.config/ghostty/config.ghostty" || {
  echo "FAIL: ghostty config.ghostty not seeded" >&2; exit 1; }
grep -qx 'theme = Hornero Dynamic' "$dest/.config/witty/config.witty" || {
  echo "FAIL: witty config.witty not seeded" >&2; exit 1; }
grep -qx 'show_hidden = true' "$dest/.config/yazi/yazi.toml" || {
  echo "FAIL: yazi yazi.toml not seeded" >&2; exit 1; }
grep -qx '<actions/>' "$dest/.config/Thunar/uca.xml" || {
  echo "FAIL: Thunar uca.xml not seeded" >&2; exit 1; }
grep -qx 'factory zshrc' "$dest/.zshrc" || { echo "FAIL: .zshrc not seeded" >&2; exit 1; }
[[ -f $dest/.config/git/config ]] || { echo "FAIL: git config not seeded" >&2; exit 1; }
grep -qx "$share/wallpapers/hornero-signal-night/hornero-signal-night-01.png" \
  "$dest/.local/state/hornero/wallpaper/path" || {
  echo "FAIL: default Signal Night wallpaper pointer not seeded" >&2; exit 1; }
grep -qx 'my own helper' "$dest/.local/bin/hornero-fake-helper" || {
  echo "FAIL: existing helper replaced by symlink" >&2; exit 1; }
[[ ! -L $dest/.local/bin/hornero-fake-helper ]] || {
  echo "FAIL: existing helper became a symlink" >&2; exit 1; }

# Second run is a no-op (idempotent) and still preserves user files.
bash "$script" --dest "$dest" | grep -q 'seeded 0 file' || {
  echo "FAIL: second run was not a no-op" >&2; exit 1; }
grep -qx 'MY OWN HYPRLAND' "$dest/.config/hypr/hyprland.lua" || {
  echo "FAIL: second run modified user file" >&2; exit 1; }

# System destinations and symlinked destinations are refused.
if bash "$script" --dest /etc 2>/dev/null; then
  echo "FAIL: system destination accepted" >&2; exit 1
fi
ln -s "$dest" "$work/home-link"
if bash "$script" --dest "$work/home-link" 2>/dev/null; then
  echo "FAIL: symlinked destination accepted" >&2; exit 1
fi

# Helper symlink is created when the slot is free.
rm "$dest/.local/bin/hornero-fake-helper"
bash "$script" --dest "$dest" >/dev/null
[[ $(readlink "$dest/.local/bin/hornero-fake-helper") == "$share/bin/hornero-fake-helper" ]] || {
  echo "FAIL: helper symlink missing/wrong" >&2; exit 1; }

# Pre-existing user wallpaper pointer, Ghostty config, Witty config, Yazi config, and Thunar uca.xml are preserved.
printf '/tmp/my-custom-wallpaper.png\n' >"$dest/.local/state/hornero/wallpaper/path"
printf 'theme = custom\n' >"$dest/.config/ghostty/config.ghostty"
printf 'theme = custom\n' >"$dest/.config/witty/config.witty"
printf '[mgr]\nshow_hidden = false\n' >"$dest/.config/yazi/yazi.toml"
printf '<actions><custom/></actions>\n' >"$dest/.config/Thunar/uca.xml"
bash "$script" --dest "$dest" >/dev/null
grep -qx '/tmp/my-custom-wallpaper.png' "$dest/.local/state/hornero/wallpaper/path" || {
  echo "FAIL: existing user wallpaper pointer was overwritten" >&2; exit 1; }
grep -qx 'theme = custom' "$dest/.config/ghostty/config.ghostty" || {
  echo "FAIL: existing user ghostty config was overwritten" >&2; exit 1; }
grep -qx 'theme = custom' "$dest/.config/witty/config.witty" || {
  echo "FAIL: existing user witty config was overwritten" >&2; exit 1; }
grep -qx 'show_hidden = false' "$dest/.config/yazi/yazi.toml" || {
  echo "FAIL: existing user yazi config was overwritten" >&2; exit 1; }
grep -qx '<actions><custom/></actions>' "$dest/.config/Thunar/uca.xml" || {
  echo "FAIL: existing user Thunar uca.xml was overwritten" >&2; exit 1; }

echo "PASS: packaged user seeding is missing-only, idempotent and guarded"
