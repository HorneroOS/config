# hornero-config packaging

Arch package `hornero-config`: system-wide install of the curated
HorneroOS desktop defaults owned by this repo.

## Profile

The package builds the single curated composition in `profiles/base`.
`HORNERO_PROFILE` is optional and accepts only `base`; other values fail
clearly instead of silently resolving to a different profile.

The package records the selected profile in `/usr/share/hornero/HORNERO_PROFILE`
and installs its manifest at `/usr/share/hornero/profile.toml`.

## Layout

`package()` reuses the canonical mapping instead of duplicating it: it
calls `scripts/materialize.sh --dest` into a staging HOME and rearranges
that staged HOME into the system layout. Per-application file lists live
only in `scripts/materialize.sh`; the PKGBUILD maps staged configuration to
system paths, with an explicit systemd user-unit exception to preserve
systemd's `/etc/xdg/systemd/user` symlink.

| Staged HOME path (via `materialize.sh`) | Package path                          |
| --------------------------------------- | ------------------------------------- |
| `.config/*` (except `hypr`, `systemd/user` and `Thunar/uca.xml`) | `/etc/xdg/*` |
| `.config/hypr` | `/etc/skel/.config/hypr` (new-user session profile; system fallback also remains under `/etc/xdg/hypr`) |
| `.config/systemd/user/*.service`        | `/etc/systemd/user/*.service` (system-wide user-unit masks) |
| `.config/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf` | `/etc/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf` |
| `desktop/bluetooth/main.conf` (repo file) | `/usr/share/hornero/bluetooth/main.conf` (factory template; Arch `bluez` owns `/etc/bluetooth/main.conf`) |
| `desktop/systemd/90-hornero-bluetooth.preset` (repo file) | `/usr/lib/systemd/system-preset/90-hornero-bluetooth.preset` (applied by `hornero-config.install` via `systemctl preset`) |
| `.gtkrc-2.0`                            | `/etc/xdg/gtkrc-2.0` (skeleton; copy to `~/.gtkrc-2.0` to use) |
| `shell/shell.default.json` (repo file, **not** staged HOME) | `/etc/xdg/hornero/shell.json` (factory default; content owned by `HorneroOS/shell`, synced byte-exact — see `shell/README.md`) |
| `.local/lib/hornero`                       | `/usr/share/hornero/lib/hornero`         |
| `.local/bin/hornero-*`                     | `/usr/share/hornero/bin/hornero-*`       |
| `.local/share/hornero/themes`              | `/usr/share/hornero/themes`           |
| `.local/share/hornero/shell-presets`     | `/usr/share/hornero/shell-presets` (layout presets synced byte-exact from the pinned HorneroOS/shell source) |
| `.local/share/themes/Hornero-{Dark,Light,Pampa}` (theme trees only; `src/`, `build.sh`, `gallery.py` are dev-only and never staged) | `/usr/share/themes/Hornero-{Dark,Light,Pampa}` (real GTK 3+4 themes; sole owner of `/usr/share/themes`, no file shipped twice) |

| `profiles/base/profile.toml`            | `/usr/share/hornero/profiles/base/profile.toml` and `/usr/share/hornero/profile.toml` |
| Selection name                          | `/usr/share/hornero/HORNERO_PROFILE`  |
| `LICENSE`                               | `/usr/share/licenses/hornero-config/LICENSE` |

The package intentionally omits `/etc/xdg/Thunar/uca.xml`, which is owned by
the `thunar` package on Arch. The curated custom actions stay available in the
user config managed by `~/.dotfiles` at `~/.config/Thunar/uca.xml`.

Only `/etc/xdg`, `/etc/skel`, `/etc/systemd/user`, `/etc/niri`, `/etc/wireplumber`, `/usr/lib/systemd/system-preset`,
`/etc/alacritty`, `/usr/bin` (session-invoked helpers `hornero-clipboard` and `hornero-polkit-fallback`),
`/usr/share/btop/themes`, `/usr/share/ghostty/themes`,
`/usr/share/hornero`, and `/usr/share/themes` (plus the standard license dir)
are written.

`scripts/materialize.sh` user-root behavior is unchanged: it never writes
`~/.config/hornero/shell.json`. That user file is created by the shell
runtime on first launch; packaging is the only writer of the system
default `/etc/xdg/hornero/shell.json`.

## Personal-data guarantee

`package()` re-runs `scripts/guard-personal-data.sh` before staging. The
build fails on leaked identity or secrets, exactly like `scripts/validate.sh`.
Git identity is never shipped: configure it per user after install:

```sh
git config --file ~/.config/git/config.user user.name "Your Name"
git config --file ~/.config/git/config.user user.email "you@example.com"
```

## Build and verify

Run from this directory:

```sh
bash -n PKGBUILD
shellcheck -S error PKGBUILD
makepkg --printsrcinfo
makepkg -s
```

Full repo gates (must stay green; this package changes no install mapping,
so the temp-HOME test is unaffected):

```sh
scripts/validate.sh
tests/test_materialize.sh
tests/test_seed_user.sh
pre-commit run --all-files
```

## AUR release tags

The `aur-publish` workflow accepts only package-scoped tags in the form
`pkg/hornero-config-vX.Y.Z`. HorneroOS composition tags such as
`v0.2.0-preview15` cannot trigger an AUR publish. Arch `pkgver` does not
allow hyphens; use underscores for preview labels, for example
`pkg/hornero-config-v0.2.0_preview1`. The workflow validates the version
before it updates the PKGBUILD or submits it to the AUR.

## Use after install

```sh
# Preview what the package ships (same content as a user install):
scripts/materialize.sh --dry-run

# New users inherit the Hyprland profile from /etc/skel. For an existing user
# without a profile, initialize it from system defaults without replacing an
# existing config:
config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
if [ ! -e "$config_home/hypr" ]; then
  mkdir -p "$config_home"
  cp -r /etc/xdg/hypr "$config_home/"
fi

# CLI adapters live outside PATH by design; add them explicitly:
export PATH="/usr/share/hornero/bin:$PATH"
hornero-appearance theme apply hornero-signal-day
```

## License

MIT, see `LICENSE` (also shipped as
`/usr/share/licenses/hornero-config/LICENSE`).
