#!/usr/bin/env bash
# test_package.sh - real makepkg build of hornero-config plus DESTDIR-style
# install audit. No system mutation: the package is extracted with bsdtar
# into a temp root, never installed onto the host.
# Usage: tests/test_package.sh
# Skips (exit 0) when makepkg/bsdtar are unavailable (e.g. non-Arch CI).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0
pass() { echo "PKGTEST-PASS: $1"; }
fail() { echo "PKGTEST-FAIL: $1" >&2; FAIL=1; }

if ! command -v makepkg >/dev/null 2>&1 || ! command -v bsdtar >/dev/null 2>&1; then
  echo "PKGTEST-SKIP: makepkg/bsdtar not installed" >&2
  exit 0
fi

PKGDIR="$REPO_ROOT/packaging"
ROOT="$(mktemp -d)"
# Start hermetic: drop any byproducts of an earlier manual build, and remove
# everything this run creates on exit (all three are gitignored outputs).
rm -rf "$PKGDIR"/hornero-config-*.pkg.tar.zst "$PKGDIR"/src "$PKGDIR"/pkg
trap 'rm -rf "$ROOT" "$PKGDIR"/hornero-config-*.pkg.tar.zst "$PKGDIR"/src "$PKGDIR"/pkg' EXIT

# --- default (base) build -------------------------------------------------------
if (cd "$PKGDIR" && makepkg -sf --noconfirm >/tmp/hx-pkgtest-build.log 2>&1); then
  pass "makepkg build (default profile)"
else
  fail "makepkg build (default profile, see /tmp/hx-pkgtest-build.log)"
fi
PKGFILE="$(ls "$PKGDIR"/hornero-config-*.pkg.tar.zst 2>/dev/null | head -n 1 || true)"
[[ -n $PKGFILE ]] || fail "package artifact produced"
bsdtar -xf "$PKGFILE" -C "$ROOT"
pass "extract to temp root"

# --- documented layout: staged HOME must round-trip through the package --------
STAGE="$(mktemp -d)"
bash "$REPO_ROOT/scripts/materialize.sh" --dest "$STAGE" >/dev/null
for entry in "$STAGE"/.config/*; do
  base="$(basename "$entry")"
  if [[ "$base" == systemd ]]; then
    for unit in dunst.service mako.service swaync.service; do
      [[ -L "$ROOT/etc/systemd/user/$unit" ]] \
        && [[ $(readlink "$ROOT/etc/systemd/user/$unit") == /dev/null ]] \
        || fail "systemd user-unit mask $unit installed at /etc/systemd/user"
    done
    cmp -s "$STAGE/.config/systemd/user/hornero-flathub-setup.service" \
      "$ROOT/etc/systemd/user/hornero-flathub-setup.service" \
      && pass "hornero-flathub-setup.service installed at /etc/systemd/user" \
      || fail "hornero-flathub-setup.service missing or differs"
    [[ -L "$ROOT/etc/systemd/user/default.target.wants/hornero-flathub-setup.service" ]] \
      && pass "hornero-flathub-setup.service enabled in /etc/systemd/user/default.target.wants" \
      || fail "hornero-flathub-setup.service not enabled in default.target.wants"
    continue
  fi
  [[ "$base" == niri ]] && continue
  [[ "$base" == wireplumber ]] && continue
  [[ "$base" == alacritty || "$base" == ghostty || "$base" == witty ]] && continue
  [[ -e "$ROOT/etc/xdg/$base" ]] || fail "installed tree missing /etc/xdg/$base"
done
# Niri uses its compositor-specific system fallback path, rather than the
# generic /etc/xdg tree. The same source also materializes into user XDG config.
cmp -s "$STAGE/.config/niri/config.kdl" "$ROOT/etc/niri/config.kdl" \
  && pass "Niri system fallback matches materialized user config" \
  || fail "Niri system fallback missing or differs"
cmp -s "$STAGE/.config/xdg-desktop-portal/niri-portals.conf" \
  "$ROOT/etc/xdg/xdg-desktop-portal/niri-portals.conf" \
  && pass "Niri portal selection packages as an XDG default" \
  || fail "Niri portal selection package path/content"
cmp -s "$STAGE/.config/xdg-desktop-portal/hyprland-portals.conf" \
  "$ROOT/etc/xdg/xdg-desktop-portal/hyprland-portals.conf" \
  && pass "Hyprland portal selection packages as an XDG default" \
  || fail "Hyprland portal selection package path/content"
# PR-COMP-4: experimental compositor trees flow through the generic
# /etc/xdg loop; greeter entries land in /usr/share/wayland-sessions.
for comp in mango sway scroll miracle-wm labwc; do
  [[ -d "$ROOT/etc/xdg/$comp" ]] \
    && pass "experimental compositor $comp packages under /etc/xdg" \
    || fail "experimental compositor $comp missing from /etc/xdg"
  cmp -s "$STAGE/.config/xdg-desktop-portal/$comp-portals.conf" \
    "$ROOT/etc/xdg/xdg-desktop-portal/$comp-portals.conf" \
    && pass "$comp portal selection packages as an XDG default" \
    || fail "$comp portal selection package path/content"
done
for sess in hyprland niri mango sway scroll miracle-wm labwc; do
  cmp -s "$REPO_ROOT/desktop/wayland-sessions/hornero-$sess.desktop" \
    "$ROOT/usr/share/wayland-sessions/hornero-$sess.desktop" \
    && pass "session entry hornero-$sess.desktop ships under /usr/share/wayland-sessions" \
    || fail "session entry hornero-$sess.desktop missing or differs"
done
cmp -s "$REPO_ROOT/desktop/hornero-apps/policy.json" \
  "$ROOT/etc/xdg/hornero/apps/policy.json" \
  && cmp -s "$REPO_ROOT/desktop/hornero-apps/policy.json" \
    "$ROOT/usr/share/hornero/apps/policy.json" \
  && pass "Hornero Apps trust policy ships at XDG and share paths" \
  || fail "Hornero Apps trust policy missing or differs"
for desktop_file in hornero-apps.desktop hornero-appimage-import.desktop; do
  cmp -s "$REPO_ROOT/share/applications/$desktop_file" \
    "$ROOT/usr/share/applications/$desktop_file" \
    && pass "desktop entry $desktop_file ships under /usr/share/applications" \
    || fail "desktop entry $desktop_file missing or differs"
done
# /etc/xdg/hornero/shell.json is sourced from shell/shell.default.json (not
# the staged HOME) and asserted separately below, so the hornero dir is
# excluded here; materialize.sh never stages .config/hornero/*.
diff -r "$STAGE/.config" "$ROOT/etc/xdg" --exclude=gtkrc-2.0 --exclude=hornero --exclude=systemd --exclude=niri --exclude=alacritty --exclude=ghostty --exclude=witty --exclude=uca.xml --exclude=wireplumber >/dev/null 2>&1 \
  && pass "staged .config matches /etc/xdg" \
  || fail "staged .config differs from /etc/xdg"
[[ -f "$STAGE/.config/Thunar/uca.xml" ]] \
  && pass "custom Thunar actions remain available to per-user installs" \
  || fail "staged Thunar custom actions missing"
[[ ! -e "$ROOT/etc/xdg/Thunar/uca.xml" ]] \
  && pass "package leaves Thunar-owned system uca.xml untouched" \
  || fail "package conflicts with Thunar-owned system uca.xml"
cmp -s "$STAGE/.config/Thunar/uca.xml" "$ROOT/etc/skel/.config/Thunar/uca.xml" \
  && cmp -s "$STAGE/.config/Thunar/uca.xml" "$ROOT/usr/share/hornero/thunar/uca.xml" \
  && pass "Thunar uca.xml ships in skel and /usr/share/hornero/thunar for missing-only seeding" \
  || fail "Thunar uca.xml skel/share copy missing or differs"
for file in alacritty.toml hornero-signal-night.toml hornero-signal-day.toml hornero-colors.toml; do
  cmp -s "$STAGE/.config/alacritty/$file" "$ROOT/etc/alacritty/$file" \
    && pass "Alacritty system fallback $file" \
    || fail "Alacritty system fallback missing/different: $file"
done
cmp -s "$STAGE/.config/ghostty/config.ghostty" \
  "$ROOT/etc/skel/.config/ghostty/config.ghostty" \
  && pass "Ghostty new-user config seed" || fail "Ghostty skel config missing/different"
cmp -s "$STAGE/.config/ghostty/themes/Hornero Dynamic" \
  "$ROOT/usr/share/ghostty/themes/Hornero Dynamic" \
  && pass "Ghostty system theme fallback" || fail "Ghostty system theme missing/different"
cmp -s "$STAGE/.config/witty/config.witty" \
  "$ROOT/etc/skel/.config/witty/config.witty" \
  && pass "Witty new-user config seed" || fail "Witty skel config missing/different"
cmp -s "$STAGE/.config/witty/themes/Hornero Dynamic" \
  "$ROOT/usr/share/witty/themes/Hornero Dynamic" \
  && pass "Witty system theme fallback" || fail "Witty system theme missing/different"
diff -r "$STAGE/.config/hypr" "$ROOT/etc/skel/.config/hypr" >/dev/null 2>&1 \
  && pass "Hyprland new-user config seed" || fail "Hyprland skel config missing/different"
[ -f "$ROOT/etc/skel/.config/hypr/hyprland.lua.d/helpers.lua" ] \
  && pass "Hyprland helpers module is seeded for new users" \
  || fail "Hyprland helpers module missing from skel"
cmp -s "$STAGE/.config/btop/themes/Hornero Dynamic.theme" \
  "$ROOT/usr/share/btop/themes/Hornero Dynamic.theme" \
  && pass "btop system theme fallback" || fail "btop system theme missing/different"
for app_config in \
  btop/btop.conf \
  cava/config \
  "cava/themes/Hornero Dynamic" \
  yazi/yazi.toml \
  yazi/keymap.toml \
  yazi/init.lua; do
  cmp -s "$STAGE/.config/$app_config" "$ROOT/etc/skel/.config/$app_config" \
    && pass "new-user seed $app_config" || fail "new-user seed missing/different: $app_config"
done
[[ ! -e "$ROOT/etc/xdg/alacritty" && ! -e "$ROOT/etc/xdg/ghostty" && ! -e "$ROOT/etc/xdg/witty" ]] \
  && pass "terminal configs use upstream-supported system locations" \
  || fail "Alacritty/Ghostty/Witty config was staged under unsupported /etc/xdg"
cmp -s "$STAGE/.gtkrc-2.0" "$ROOT/etc/xdg/gtkrc-2.0" \
  && pass "gtkrc-2.0 skeleton" || fail "gtkrc-2.0 skeleton"
# Factory shell default (path-contract row 6): system location only, byte-
# identical to the vendored shell/shell.default.json, valid JSON.
[[ -f "$ROOT/etc/xdg/hornero/shell.json" ]] \
  && pass "factory shell.json installed" || fail "factory shell.json missing"
cmp -s "$REPO_ROOT/shell/shell.default.json" "$ROOT/etc/xdg/hornero/shell.json" \
  && pass "factory shell.json matches vendored default" || fail "factory shell.json differs"
python3 -c "import json; json.load(open('$ROOT/etc/xdg/hornero/shell.json'))" \
  && pass "factory shell.json parses" || fail "factory shell.json parses"
cmp -s "$REPO_ROOT/shell/shell-migrations.json" "$ROOT/usr/share/hornero/shell-migrations.json" \
  && pass "shell.json migration table installed" || fail "shell.json migration table missing or different"
cmp -s "$REPO_ROOT/shell/shell-migrations.schema.json" "$ROOT/usr/share/hornero/shell-migrations.schema.json" \
  && pass "shell.json migration schema installed" || fail "shell.json migration schema missing or different"
diff -r "$STAGE/.local/lib/hornero" "$ROOT/usr/share/hornero/lib/hornero" >/dev/null 2>&1 \
  && pass "lib/hornero payload" || fail "lib/hornero payload"
diff -r "$STAGE/.local/share/hornero/themes" "$ROOT/usr/share/hornero/themes" >/dev/null 2>&1 \
  && pass "themes payload (canonical hornero source)" || fail "themes payload"
[[ ! -e "$ROOT/usr/share/hornero/lib/dots" ]] \
  && pass "retired dots library is absent" || fail "retired dots library shipped"
if find "$ROOT/usr/share/hornero/bin" -maxdepth 1 -type f -name 'dots-*' -print -quit | grep -q .; then
  fail "retired dots command wrapper shipped"
else
  pass "retired dots command wrappers are absent"
fi
THEME_COUNT="$(find "$ROOT/usr/share/hornero/themes" -mindepth 2 -maxdepth 2 -name theme.json | wc -l)"
EXPECTED_THEMES="$(find "$REPO_ROOT/profiles/themes" -mindepth 2 -maxdepth 2 -name theme.json | wc -l)"
[[ "$THEME_COUNT" -eq "$EXPECTED_THEMES" ]] \
  && pass "all $EXPECTED_THEMES theme packs ship in the package-only catalogue" \
  || fail "expected $EXPECTED_THEMES theme packs, found $THEME_COUNT"
for id in hornero-signal-night hornero-signal-day hornero-signal-contrast \
    patagonia fin-del-mundo quebrada ibera buenos-aires-nocturno; do
  [[ -f "$ROOT/usr/share/hornero/themes/$id/theme.json" ]] \
    && pass "original theme $id is package-visible" \
    || fail "original theme $id missing from package"
done
diff -r "$STAGE/.local/share/hornero/shell-presets" "$ROOT/usr/share/hornero/shell-presets" >/dev/null 2>&1 \
  && pass "layout preset payload (pinned HorneroOS/shell source)" || fail "layout preset payload"
diff -r "$STAGE/.local/share/hornero/nests" "$ROOT/usr/share/hornero/nests" >/dev/null 2>&1 \
  && pass "Hornero nests payload" || fail "Hornero nests payload"
diff -r "$STAGE/.local/share/hornero/personalities" "$ROOT/usr/share/hornero/personalities" >/dev/null 2>&1 \
  && pass "Hornero personalities payload" || fail "Hornero personalities payload"
for cli in "$STAGE"/.local/bin/hornero-*; do
  cmp -s "$cli" "$ROOT/usr/share/hornero/bin/$(basename "$cli")" \
    || fail "bin adapter $(basename "$cli") differs"
done
pass "bin adapters"
for wrapper in hornero-clipboard hornero-polkit-fallback; do
  [[ -x "$ROOT/usr/bin/$wrapper" ]] \
    && cmp -s "$REPO_ROOT/bin/$wrapper" "$ROOT/usr/bin/$wrapper" \
    && pass "session wrapper /usr/bin/$wrapper shipped executable" \
    || fail "session wrapper /usr/bin/$wrapper missing or differs"
done
[[ ! -e "$ROOT/etc/xdg/copyq" ]] \
  && pass "retired /etc/xdg/copyq is absent" \
  || fail "retired /etc/xdg/copyq shipped"
grep -q '^depends=.*polkit-gnome' "$PKGDIR/PKGBUILD" \
  && fail "polkit-gnome must be optional fallback, not a hard dependency" \
  || pass "polkit-gnome is not a hard dependency"
cmp -s "$REPO_ROOT/desktop/bluetooth/main.conf" "$ROOT/usr/share/hornero/bluetooth/main.conf" \
  && pass "BlueZ factory template under /usr/share/hornero/bluetooth" \
  || fail "BlueZ factory template missing/different"
cmp -s "$REPO_ROOT/desktop/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf" \
  "$ROOT/etc/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf" \
  && pass "WirePlumber Bluetooth policy at /etc/wireplumber" \
  || fail "WirePlumber Bluetooth policy missing/different"
cmp -s "$REPO_ROOT/desktop/wireplumber/wireplumber.conf.d/52-hornero-studio-nosuspend.conf" \
  "$ROOT/etc/wireplumber/wireplumber.conf.d/52-hornero-studio-nosuspend.conf" \
  && pass "WirePlumber Studio ALSA/USB anti-suspend policy at /etc/wireplumber" \
  || fail "WirePlumber Studio ALSA/USB anti-suspend policy missing/different"
cmp -s "$REPO_ROOT/desktop/systemd/90-hornero-bluetooth.preset" \
  "$ROOT/usr/lib/systemd/system-preset/90-hornero-bluetooth.preset" \
  && pass "bluetooth.service systemd preset" || fail "bluetooth preset missing/different"
cmp -s "$REPO_ROOT/system/sysctl.d/99-hornero-workstation.conf" \
  "$ROOT/usr/lib/sysctl.d/99-hornero-workstation.conf" \
  && pass "workstation sysctl defaults at /usr/lib/sysctl.d" \
  || fail "workstation sysctl defaults missing/different"
cmp -s "$REPO_ROOT/system/systemd-preset/90-hornero-workstation.preset" \
  "$ROOT/usr/lib/systemd/system-preset/90-hornero-workstation.preset" \
  && pass "workstation systemd preset at /usr/lib/systemd/system-preset" \
  || fail "workstation systemd preset missing/different"
cmp -s "$REPO_ROOT/system/systemd-slice/user-.slice.d/10-hornero-workstation.conf" \
  "$ROOT/usr/lib/systemd/system/user-.slice.d/10-hornero-workstation.conf" \
  && pass "workstation user-slice drop-in at /usr/lib/systemd/system/user-.slice.d" \
  || fail "workstation user-slice drop-in missing/different"
for slice_file in app-agents.slice app-models.slice app-games.slice app-studio.slice; do
  cmp -s "$STAGE/.config/systemd/user/$slice_file" \
    "$ROOT/etc/systemd/user/$slice_file" \
    && pass "systemd user slice $slice_file installed at /etc/systemd/user" \
    || fail "systemd user slice $slice_file missing/different"
done
for scx_file in profiles.toml scx_loader.toml; do
  cmp -s "$REPO_ROOT/system/scx/$scx_file" \
    "$ROOT/usr/share/hornero/scx/$scx_file" \
    && pass "SCX config $scx_file shipped under /usr/share/hornero/scx" \
    || fail "SCX config $scx_file missing/different"
done
for pac_file in cachyos-policy.toml cachyos-level1-kernel.conf cachyos-level2-performance.conf cachyos-level3-userspace.conf; do
  cmp -s "$REPO_ROOT/system/pacman/$pac_file" \
    "$ROOT/usr/share/hornero/pacman/$pac_file" \
    && pass "CachyOS pacman template $pac_file shipped under /usr/share/hornero/pacman" \
    || fail "CachyOS pacman template $pac_file missing/different"
done
for hook_file in uv-tools-reinstall.hook pipx-reinstall.hook; do
  cmp -s "$REPO_ROOT/system/pacman/hooks/$hook_file" \
    "$ROOT/usr/share/libalpm/hooks/$hook_file" \
    && pass "Arch Python pacman hook $hook_file shipped under /usr/share/libalpm/hooks" \
    || fail "Arch Python pacman hook $hook_file missing/different"
done
[[ -f "$ROOT/usr/share/hornero/wallpapers/hornero-signal-night/hornero-signal-night-01.png" ]] \
  && [[ -f "$ROOT/etc/skel/.local/state/hornero/wallpaper/path" ]] \
  && [[ "$(cat "$ROOT/etc/skel/.local/state/hornero/wallpaper/path")" == "/usr/share/hornero/wallpapers/hornero-signal-night/hornero-signal-night-01.png" ]] \
  && pass "skel Signal Night wallpaper pointer seeded and target raster shipped" \
  || fail "skel Signal Night wallpaper pointer missing/wrong"
[[ ! -e "$ROOT/etc/bluetooth/main.conf" && ! -e "$ROOT/etc/xdg/wireplumber" ]] \
  && pass "package does not own /etc/bluetooth/main.conf or /etc/xdg/wireplumber" \
  || fail "package owns a forbidden Bluetooth path"
cmp -s "$REPO_ROOT/profiles/base/profile.toml" "$ROOT/usr/share/hornero/profile.toml" \
  && cmp -s "$REPO_ROOT/profiles/base/profile.toml" "$ROOT/usr/share/hornero/profiles/base/profile.toml" \
  && pass "profile manifests" || fail "profile manifests"
[[ $(cat "$ROOT/usr/share/hornero/HORNERO_PROFILE") == "base" ]] \
  && pass "HORNERO_PROFILE=base" || fail "HORNERO_PROFILE record"
for f in theme.txt background.png mark.png select_c.png plex-sans-regular-18.pf2; do
  [[ -f "$ROOT/usr/share/grub/themes/hornero-signal/$f" ]] \
    && pass "GRUB theme file $f ships" || fail "GRUB theme file $f missing"
done
for f in hornero-signal.plymouth hornero-signal.script mark.png segment-on.png; do
  [[ -f "$ROOT/usr/share/plymouth/themes/hornero-signal/$f" ]] \
    && pass "Plymouth theme file $f ships" || fail "Plymouth theme file $f missing"
done
[[ -x "$ROOT/usr/share/hornero/bin/hornero-boot-theme" ]] \
  && pass "hornero-boot-theme ships executable" || fail "hornero-boot-theme missing"
grep -q '^depends=.*plymouth' "$PKGDIR/PKGBUILD" \
  && fail "plymouth must stay optional, not a hard dependency" || pass "plymouth is not a hard dependency"
cmp -s "$REPO_ROOT/LICENSE" "$ROOT/usr/share/licenses/hornero-config/LICENSE" \
  && pass "license shipped" || fail "license shipped"
rm -rf "$STAGE"

# --- nothing outside the documented prefixes ------------------------------------
# Allowed: the prefix dirs themselves, everything below /etc/xdg,
# system-wide user-unit overrides in /etc/systemd/user, and
# /usr/share, and the pacman metadata dotfiles. Anything else fails.
if find "$ROOT" -path "$ROOT/.BUILDINFO" -prune -o -path "$ROOT/.PKGINFO" -prune \
    -o -path "$ROOT/.MTREE" -prune -o -path "$ROOT/.INSTALL" -prune -o -print \
    | grep -vE "^$ROOT/(etc/xdg|etc/systemd|etc/niri|etc/alacritty|etc/skel|etc/wireplumber|usr/bin|usr/share|usr/lib/systemd/system-preset|usr/lib/systemd|usr/lib)(/|$)" | grep -vE "^$ROOT/(etc|usr)$" \
    | grep -vE "^$ROOT$" | grep -q .; then
  fail "files outside documented prefixes (incl. /etc/wireplumber, /usr/bin, system-preset)"
else
  pass "install prefixes"
fi

# --- permissions: dirs 755, files 644, executables 755 --------------------------
[[ -z $(find "$ROOT/etc" "$ROOT/usr" -type d ! -perm 755) ]] \
  && pass "dir perms 755" || fail "dir perms 755"
[[ -z $(find "$ROOT/etc" "$ROOT/usr" -type f ! -perm 644 ! -perm 755) ]] \
  && pass "file perms 644/755" || fail "file perms 644/755"
[[ -x "$ROOT/usr/share/hornero/bin/hornero-gtk-theme" ]] \
  && [[ -x "$ROOT/usr/share/hornero/bin/hornero-snappy-switcher" ]] \
  && [[ -x "$ROOT/usr/share/hornero/bin/hornero-flathub-ensure" ]] \
  && [[ -x "$ROOT/usr/bin/hornero-clipboard" ]] \
  && [[ -x "$ROOT/usr/bin/hornero-polkit-fallback" ]] \
  && pass "executables preserved" || fail "executables preserved"

# --- installed tree carries no identity or secrets ------------------------------
# (the /home/user gtkrc placeholder is the allowlisted upstream skeleton)
[[ -z $(grep -rn -- "^\[user\]" "$ROOT/etc/xdg/git/" || true) ]] \
  && pass "no git identity stanza" || fail "git identity stanza shipped"
LEFT="$(grep -rniE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$ROOT/etc" "$ROOT/usr" || true)"
[[ -z $LEFT ]] && pass "no mailbox strings" || fail "mailbox strings: $LEFT"
[[ -z $(grep -rn '/home/[a-z0-9_.-]*/' "$ROOT/etc" "$ROOT/usr" | grep -v '/home/user/' || true) ]] \
  && pass "no hardcoded home paths" || fail "hardcoded home paths"

# --- installed configs still parse ----------------------------------------------
git config --file "$ROOT/etc/xdg/git/config" --list >/dev/null 2>&1 \
  && pass "installed git config parses" || fail "installed git config parses"
python3 -c "import tomllib; tomllib.load(open('$ROOT/etc/xdg/handlr/handlr.toml','rb')); tomllib.load(open('$ROOT/usr/share/hornero/profile.toml','rb'))" \
  && pass "installed TOML parses" || fail "installed TOML parses"

# --- profile contract ---------------------------------------------------------------
if (cd "$PKGDIR" && HORNERO_PROFILE=desktop makepkg -f >/dev/null 2>&1); then
  fail "unsupported desktop profile unexpectedly built"
else
  pass "unsupported profile rejected"
fi

if [[ $FAIL -ne 0 ]]; then
  echo "test_package.sh: FAIL" >&2
  exit 1
fi
echo "test_package.sh: ALL GREEN"
