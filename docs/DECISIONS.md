# Decisions — initial config extraction

Initial source: `ulises-jeremias/dotfiles@b26db04`, read-only. Imported files
were copied (`cp`, never moved); the dotfiles checkout was untouched.
Template variables (`{{ .chezmoi.* }}`, `{{ .gitconfig.* }}`) were
materialized into final config; no raw personal template variable ships here.
Later product-owned payloads identify their HorneroOS source in the table.

## What was copied (and why it is safe)

| Shipped as | From | Notes |
|---|---|---|
| `desktop/hypr/` (`hyprland.lua` + 19 `hyprland.lua.d` modules, `hypridle.conf`, `hyprlock.conf`, 3 Lua helper scripts) | `home/dot_config/hypr/` (Lua-only migration) | No template vars, no identity. `monitors.lua` is a generic autodetect fallback written for this repo (see excluded row). The legacy hyprlang `hyprland.conf`/`hyprland.conf.d` tree and the 3 shell helpers were retired in the Lua migration: binds 145/145 (now 144: the SUPER + L focus-right duplicate of the lock bind was dropped, lock wins as in Niri and the docs), window rules 44/44, autostart 20/20, env 24/24 (see `tests/test_hyprland_lua.sh`). `hypridle.conf`/`hyprlock.conf` belong to separate apps and keep their native format. Cross-repo follow-up: `horneroctl` writers in HorneroOS/shell that emitted `keybindings-user.conf`/`window-rules-user.conf` or a hyprlang Smart Colors file must emit the `.lua` overlays / `colors-hyprland.lua` instead. |
| `desktop/hypr/hyprland.lua.d/keybindings-overlay.lua` | written for this repo (no dotfiles source) | Managed rebind loader for Lua sessions. Loaded right after `layout.lua`, before any bind, it wraps `hl.bind`/`hl.unbind`/`hl.define_submap` and translates combos through the generated `${XDG_CONFIG_HOME:-~/.config}/hypr/hornero-keybinds.lua` (override `HORNERO_KEYBINDS_OVERLAY_FILE`) that `horneroctl hardware keyboard rebind set|reset|undo` writes. The data file is loaded with an empty environment (data only) and is never shipped; a missing or broken file leaves every bind as written. Remaps follow `keybindings-user.lua` unbind/bind pairs, so personal files are never edited. Submap binds are not remapped. `hornero_keybinds.run(combo)` lets the shell overlay run any bind. Contract: `tests/test_keybindings_overlay.sh`. |
| `desktop/kitty/kitty.conf` | `home/dot_config/kitty/` | Fonts (IBM Plex Mono) + one `include <theme-id>.conf` line; the per-theme palettes are generated (see "Hornero Signal" below). |
| `desktop/alacritty/` | HorneroOS product defaults | Optional terminal configuration with an upstream `/etc/alacritty` package fallback. Applying a theme renders `hornero-colors.toml` from its Signal roles; the checked-in Signal Night fallback keeps Alacritty usable before the first apply. |
| `desktop/ghostty/` | HorneroOS product defaults | Optional terminal configuration. Ghostty has no global config lookup, so the package installs a system theme fallback and seeds new users through `/etc/skel`; user materialization remains XDG-native. |
| `desktop/gtk/settings.ini` | `home/dot_config/gtk-3.0/settings.ini` | Static theme/font/cursor defaults. |
| `desktop/gtk/gtkrc-2.0` | `home/dot_gtkrc-2.0` | Byte-identical. The `include "/home/user/.gtkrc-2.0.mine"` line is upstream's generic LXAppearance override hook, not a real user path. |
| `desktop/fontconfig/fonts.conf` | `home/dot_config/fontconfig/` | Generic hinting/rendering defaults. |
| `desktop/fastfetch/config.jsonc` | `home/dot_config/fastfetch/` | No image path set (upstream default requires none). |
| `desktop/btop/btop.conf` | `home/dot_config/btop/` | Curated btop defaults with a generated Hornero theme; the 2-second update cadence avoids the source file's 100 ms polling interval. |
| `desktop/cava/config` | `home/dot_config/cava/` | Curated default config uses the generated Hornero color theme; other capture and visualization settings remain upstream defaults. |
| `desktop/thunar/` (`accels.scm`, `renamerc`, `uca.xml`) | `home/dot_config/Thunar/` | Two generic custom actions (open terminal, open in yazi). `uca.xml` remains a per-user config only; the system package's `/etc/xdg/Thunar/uca.xml` is owned by Arch's `thunar` package and is excluded from `hornero-config`. |
| `desktop/copyq/copyq.conf` *(retired)* | `home/dot_config/copyq/copyq.conf.tmpl` | Initially copied verbatim minus `.tmpl`; retired in favor of native Hornero Clipboard (`HorneroOS/shell`, invoked via `bin/hornero-clipboard` with fallback to `horneroctl capture clipboard`). |
| `xdg/handlr/handlr.toml` | `home/dot_config/handlr/` | Generic defaults (`enable_selector = false`). |
| `xdg/git/config` + `xdg/git/ignore` | `home/dot_config/git/config.tmpl` + `ignore` | Materialized: `{{ .chezmoi.homeDir }}` → `~`; mergetool range loop expanded to three static stanzas; the `[commit] template` stanza dropped (template file not shipped — a dangling reference would break `git commit`); the `diff-merge-tools`/`gui-config` includes dropped (files not shipped). The `config.user` include is kept as an overlay hook. **No `[user]` stanza ships** (`config.user.tmpl` identity excluded). |
| `profiles/themes/<20 ids>/theme.json` + `wallpapers.manifest.json` | `home/dot_local/share/hornero/themes/` | Theme recipes and stable wallpaper refs. The six licensed regional default photos are product assets in this repository and ship in the AUR package; optional user-curated packs remain outside the product package. See `docs/WALLPAPERS.md`. |
| `profiles/shell-presets/<15 ids>.json` | `HorneroOS/shell@7de18f3` (`presets/`) | Layout source stays in Shell; Config carries the byte-synced package payload under `shell/shell-presets.source` and installs it at `/usr/share/hornero/shell-presets`. Materialize also publishes the canonical user catalogue. |
| `lib/hornero/` (10 implementation files + `easy-options/easyoptions.sh`) | `home/dot_local/lib/hornero/` | Appearance/GTK/wallpaper logic plus vendored arg parser. `executable_example.sh` not taken (sample noise). |
| `bin/hornero-{gtk-theme,hyprlock-theme,appearance}` | Product-owned command wrappers | `hornero-gtk-theme` is the canonical GTK apply path into `lib/hornero/gtk-theme-manager.sh`; `hornero-theme-selector` was removed because it depended on a nonexistent settings GUI and duplicated Control Center. |
| `desktop/{mango,sway,scroll,miracle-wm,labwc}/` + `desktop/xdg-desktop-portal/{mango,sway,scroll,miracle-wm,labwc}-portals.conf` + `desktop/wayland-sessions/hornero-*.desktop` | Written for this repo (PR-COMP-4, clean-room) | Provided out-of-the-box Signal configs, wlr portal selection and greeter session entries for the five additional compositors. Maturity is honest: Hyprland/Niri are supported today; these five are labelled Experimental (`TryExec` hides uninstalled ones) and no Hornero Shell parity is claimed until PR-COMP-3 backends and QA scenarios land. Colors are static Signal Night fragments; dynamic re-rendering (`bin/hornero-appearance`, `signal_render.py`, Chromatic templates) is deferred to the coordinated follow-up with the shell/hornero theme pipeline. Generic output fallbacks only (`output * scale 1`); no machine-specific output blocks. Contract: `tests/test_7compositor_configs.py`. |

## What was excluded as personal

| Not shipped | Reason |
|---|---|
| `home/dot_config/gtk-3.0/bookmarks.tmpl` | Embodes a username (`{{ .chezmoi.username }}`) and personal directory layout. |
| `home/dot_config/git/config.user.tmpl` | Identity (`user.name`/`user.email`). Lives only in the user's own `~/.config/git/config.user`, never here. |
| `home/dot_config/private_credentials/` | API-key templates. Never curated. |
| `monitors.conf`/`monitors.lua` personal outputs (upstream content) | Machine-specific `eDP-1`/`HDMI-A-5` bindings for one Intel+NVIDIA laptop. Replaced with a generic autodetect fallback; hosts keep fixed layouts out of tree. |
| `dot_zshrc`, `dot_p10k.zsh`, `dot_zsh_aliases.tmpl`, `dot_zprofile`, `executable_dot_profile`, `executable_dot_xinitrc`, `executable_dot_xprofile`, `dot_zsh/`, `dot_Xresources` | Personal interactive-shell layer → deferred to `shell/` (stub note committed). |
| `.chezmoi*.tmpl`, `.chezmoiscripts/`, `.chezmoiexternal.toml` | Deploy machinery + identity inputs of the dotfiles repo, not product defaults. |
| `private_dot_ssh/`, `dot_clamtk/`, `dot_face.create` | Host identity / device-specific. |

## What was deferred (not personal, just out of scope)

| Deferred | Home |
|---|---|
| `home/dot_config/quickshell/` | `HorneroOS/shell` — real component with its own lifecycle. |
| `home/dot_config/gtk-4.0/` (absent upstream) | Generated at apply time by `hornero-gtk-theme`; never hand-edited. |
| `home/dot_config/autostart/*.desktop` | Session composition; revisited with the installer. |
| `sss/`, `tmux/`, `yazi/`, `wpg/`, `lxqt/`, `xfce4/`, `guitarix/`, `REAPER/` | Not in the approved extraction list; future passes decide per app. |
| Wallpaper binaries | Distributed separately (see manifest note). |
| `hornero-{color-scheme,wal-reload}` and the wider `hornero-*` fleet | Smart-colors/Quickshell runtime; only the GTK-theme family moves in this pass. |

## Studio audio policy (new authorship, not extraction)

`desktop/pipewire/` ships the Studio Balanced policy (explicit no-override)
and `desktop/studio-audio/` ships opt-in Low Latency/Advanced templates.
Mode semantics come from HorneroOS/hornero `studioAudioModes`; no personal
device settings, REAPER/guitarix session data, or fixed global quantum was
extracted. Restoration is deleting the installed file. See
`docs/STUDIO-AUDIO.md`.

## Tooling decisions

### Packaged Quickshell module discovery

The Hyprland factory environment does not set `QML_IMPORT_PATH`,
`QML2_IMPORT_PATH`, `QS_PLUGIN_PATH`, or `HORNERO_LIB_DIR`. The Hornero Shell
AUR package installs its native QML modules in Qt's standard
`/usr/lib/qt6/qml/Hornero` tree, and its runtime library path has a packaged
default. Prepending user-local build paths to a normal desktop session can
load stale plugins ahead of the installed package. Developers can set
build-tree paths in their own test invocation as documented by the Shell
repository; those paths are not product defaults.

- **shellcheck gate severity is `error`, not `warning`.** Every shipped shell
  file is still checked; pre-existing upstream warnings do not fail the build:
  SC1090 (runtime `~/.local/lib/hornero/…` sourcing is by design — repo layout
  differs from install layout), SC2034 (`scripts_list` and palette vars are
  consumed cross-file), SC2154 (`arguments` is provided by easyoptions at
  runtime). Rewriting upstream runtime-sourcing logic to please the linter
  would risk behavior for zero product gain.
- **`scripts/materialize.sh --dest` is hermetic.** XDG variables are honored
  only when installing into the real `$HOME`; a `--dest` install always
  scopes config/data/lib/bin under the destination. (A first version honored
  `XDG_CONFIG_HOME` unconditionally and leaked one test install into the
  developer's real `~/.config`; the affected files were restored byte-exact
  from `dotfiles@b26db04`-rendered content and the hermeticity regression
  test is `tests/test_materialize.sh`.)

## Deferred triage (Track 3c)

Method: read-only reference clone of `ulises-jeremias/dotfiles@b26db04`
(inspected via `cp`-free reads; no files were copied into this repo or
deleted from dotfiles during the initial triage). Each row re-examines one
deferred or excluded item against `AGENTS.md`: renders identically for two
users, no machine specifics, identity only via overlay hooks. Later adoption
is recorded in both the verdict and the shipped-payload table above.

| Item | Upstream | Verdict | Reason / owner |
|---|---|---|---|
| autostart | `home/dot_config/autostart/` (3 `.desktop`: safeeyes, thunar-daemon, wal-restore) | KEEP-DEFERRED | Session composition; owner `HorneroOS/installer`. The Hyprland session already starts via `desktop/hypr/hyprland.conf.d/autostart.conf` (`dex --autostart`); thunar-daemon duplicates it, and wal-restore targets the smart-colors runtime (excluded from Hyprland via `NotShowIn`). |
| lxqt | `home/dot_config/lxqt/` (`lxqt.conf`, `lxqt-config-input.conf`) | EXCLUDE | Both files are geometry stubs only (`[General]` plus `__userfile__`); no reusable defaults. LXQt is not the HorneroOS session (Hyprland-first). |
| guitarix | `home/dot_config/guitarix/banks/silentz0r.gx` | EXCLUDE | Single-user amp preset bank; personal artistic tuning, not reusable defaults. Audio-tool presets are out of scope for curated desktop defaults. |
| REAPER | `home/dot_config/REAPER/` (`reaper-fxtags.ini`, one Scarlett-targeted vocal-tracking project template) | EXCLUDE | The session template hardcodes one username home tree and personal media paths and targets one audio interface, so it fails the renders-identically-for-two-users rule (same precedent as the excluded `monitors.conf`). `fxtags` alone is plugin-install-specific taxonomy, not desktop defaults. |
| tmux | `home/dot_config/tmux/` (`tmux.conf`, `tmux.reset.conf`) | ADOPT-COPY | Static, no template vars, no identity or machine paths; generic TPM-based defaults (vi keys, 1-based indexing, clipboard). Recommended for a future extraction pass with materialize/validate wiring; not copied in this pass. |
| yazi | `home/dot_config/yazi/` (`yazi.toml`, `theme.toml`, `keymap.toml`, `init.lua`) | ADOPT-COPY | Static, no identity; curated HorneroConfig headers; flavor refs match shipped theme packs; aligns with the shipped Thunar open-in-yazi actions. Recommended for a future extraction pass; not copied in this pass. |
| bookmarks | `home/dot_config/gtk-3.0/bookmarks.tmpl` | EXCLUDE | Embodies username plus personal directory layout via template; hosts generate GTK bookmarks from XDG dirs at install. Confirms the existing excluded row. |
| config.user | `home/dot_config/git/config.user.tmpl` | EXCLUDE | Identity (`user.name`/`user.email`) by definition; lives only in `~/.config/git/config.user` via the kept `[include]` overlay hook. Confirms the existing excluded row. |
| private_credentials | `home/dot_config/private_credentials/` (2 password-manager-backed key templates) | EXCLUDE | API-key templates resolved from a password manager; never curated, never shipped. Confirms the existing excluded row. |
| wallpaper-binaries | `home/dot_local/share/hornero/wallpapers/` (~45M at the audited dotfiles revision) | PARTIAL / AUDIT | Personal optional collections are not copied or redistributed. Six Argentina defaults are separately sourced, license-verified photos maintained by HorneroOS/config and shipped by its AUR package. Full classification and hashes: `profiles/themes/dotfiles-wallpaper-audit.json`. |
| shell-presets | `home/dot_local/share/hornero/shell-presets/` (15 layout JSON files) | ADOPT-COPY | Quickshell-owned source remains `HorneroOS/shell`; the Config package and materialized user catalogue now carry a byte-synced copy pinned in `shell/shell-presets.source`. Dotfiles can retire its duplicate after that package is installed. |
| shell-stub | `dot_zshrc`, `dot_p10k.zsh`, aliases, profile, xinitrc, xprofile, `dot_zsh/`, `dot_Xresources` | PARTIAL | The personal layer stays out. The generic factory `shell/zsh/zshrc` is the supported default: plain zsh, **no prompt framework** (no powerlevel10k/starship dependency), Signal prompt (`user@host` muted, path `cue`, `✗ status` in `alert` only after a failure, `%` in `signal`) from ANSI palette names only, plain under `NO_COLOR`/`TERM=dumb`, ASCII fallback outside UTF-8. Plugins/direnv/zoxide stay optional. Gate: `tests/test_zsh_prompt.sh`. Aliases, profile and plugin manager remain undecided. |
| profiles | `profiles/base`, `HORNERO_PROFILE=desktop` / `developer` (packaging matrix) | KEEP-DEFERRED | Owner `HorneroOS/config`. `desktop` and `developer` stay aliases of `base` (the packaging test asserts byte-identical trees) until a real divergence is wanted; no profile invented in this pass. |

Triage counts: ADOPT-COPY 3 (tmux, yazi, shell-presets) / EXCLUDE 7 (lxqt, guitarix,
REAPER, bookmarks, config.user, private_credentials, wallpaper-binaries)
/ KEEP-DEFERRED 3 (autostart, shell-stub, profiles).

Notes: `sss/`, `wpg/`, and `xfce4/` keep their existing deferred status
unchanged (outside this pass's row list). Existing tables above are
untouched; this section only adds verdicts.

## Flagship appearance tokens (new authorship, not extraction) — superseded

> Superseded by "Hornero Signal" below (2026-11-16). Kept as history.

`profiles/themes/hornero-dark/` + `hornero-light/` are original HorneroOS
flagship themes (terracotta/clay/sunset-warm family), not copies from
`ulises-jeremias/dotfiles`. `profiles/themes/pampa/` is the third flagship:
same contract (`tokensVersion` 1.0.0, `family: hornero`), a distinct
grassland-night green ramp with a golden sun (`schemeType: tonal-spot`,
`gtkTheme: Hornero-Pampa`, `iconTheme: Papirus-Dark`, kitty `pampa.conf`,
`wallpaper/pampa.svg` procedurally rendered to `pampa-01.png`). Each `theme.json` keeps the recipe fields the
apply pipeline already consumes (`schemaVersion`, `id`, `name`,
`darkMode`, `schemeType`, `gtkTheme`, `iconTheme`, `gtkPreferDark`,
`defaultWallpaper`, `wallpaperDir`) and adds the versioned semantic token
model (`family: hornero`, `mode`, `version`, `tokensVersion`,
`palette`, `components`) described by `profiles/themes/tokens.schema.json`
v1.0.0. Dark and light are first-class distinct ramps (deep terracotta
`#B24827`/white for light, ember `#E07856`/espresso for dark), never an
inversion. `scripts/check-contrast.py` (stdlib-only, MIT) gates every
text-on-surface pair at WCAG AA (>= 4.5:1) and runs in `scripts/validate.sh`,
`tests/test_contrast.sh`, and CI; photos now have a dedicated per-image
provenance and license manifest. The package declares MIT, CC BY 2.0, and
CC BY-SA 4.0 for the respective assets. See `docs/WALLPAPERS.md`.


## Brand identity P2 (new authorship, not extraction)

`assets/brand/` is the canonical vector identity (warm clay/sunset/earth,
hornero-bird direction — not a Garuda-style dragon, not generic
cyberpunk): `logo.svg`, `logo-symbolic.svg` (`currentColor` knockout),
`logo-mono.svg` (pure black), `logo-dark.svg` (cream bird),
`logo-light.svg` (adobe bird), `wordmark.svg` (system sans 800,
`currentColor` + terracotta `OS`), `icons/hornero-app.svg` (squircle),
`icons/hornero-system.svg` (roundel), `favicon.svg` (small-size optical
variant, enlarged bird, use at 16-48 px), `wallpaper/hornero-{dark,light}.svg`
+ `wallpaper/pampa.svg` (procedural 16:9 sources). All hand-authored, vector-only and
self-contained; `scripts/validate.sh` and `tests/test_brand.sh` enforce
it, `scripts/render-brand-assets.sh` renders the 16-512 px
recognizability sweep plus install-time wallpaper PNGs (binaries never
vendored). Install: `scripts/materialize.sh` stages `assets/brand` to
`.../hornero/brand`, `packaging/PKGBUILD` ships that tree to
`/usr/share/hornero/brand` in one fenced block that owns that path
exclusively (config-gtk owns `desktop/gtk-theme*` + `/usr/share/themes`;
this branch touches neither). `desktop/fastfetch/hornero.txt` is the
ASCII mark and flows through the existing fastfetch install mapping.
Wallpapers: flagship `defaultWallpaper` refs are now
`hornero-{dark,light}-01.png` + `pampa-01.png`, produced on-device by
`render-brand-assets.sh --wallpapers`; the missing-file empty state
(`hornero-wallpaper-set` exits 1) is unchanged. Icon base: `Papirus-Dark`
verified for `hornero-dark`; `hornero-light` overturned
`Numix-Circle` (chaotic-aur `-git` only, no official package) to
`Papirus` — one family, one official `extra/papirus-icon-theme`
package; see `docs/ICON-BASE.md`. Full spec: `docs/BRAND.md`.

## Real Hornero GTK theme, GTK 3 + GTK 4 (no GTK 2)

`desktop/gtk-theme/` ships real `Hornero-Dark` / `Hornero-Light` /
`Hornero-Pampa` theme trees
(`index.theme` + `gtk-3.0/gtk.css` + `gtk-4.0/gtk.css`), built from the
flagship token palettes and wired through the `gtkTheme` fields of
`profiles/themes/hornero-dark|light|pampa/theme.json` (replacing the external
`Orchis-*-Compact` references). No GTK 2 is shipped and none is claimed:
there is no `gtk-2.0/` engine dir anywhere in the deliverable.

Recipe packs select `Hornero-Dark` or `Hornero-Light` to match their mode,
while Pampa selects `Hornero-Pampa`. Their shell palettes remain
scene-specific; GTK 3/4 applications use the matching installed Hornero
surface instead of depending on an external style. GTK 2 stays on its toolkit
default because Hornero ships no GTK 2 theme tree.

- **Source architecture: hand-structured CSS, no SCSS, no vendored trees.**
  Colloid/Orchis/Graphite generate from large copyleft-licensed SCSS
  forests that cannot enter this MIT-only repo, and an SCSS pipeline would
  add a toolchain dependency to CI/`makepkg` for zero styling gain at this
  fidelity. The theme is an original implementation informed by their
  architecture (token `@define-color` block first, one section per widget
  family after). One source per variant
  (`src/hornero-dark.css`, `src/hornero-light.css`, `src/pampa.css`);
  `build.sh` (plain `cp`, no toolchain) stamps the four shipped `gtk.css`
  copies, and `build.sh --check` fails CI on drift. v1 uses only the
  portable property subset valid in both parsers (flat-hex interaction
  shades, no `shade()`/`mix()`/`alpha()`, no engine properties), so the
  GTK 3 and GTK 4 outputs are byte-exact copies with an identical selector
  set — asserted by `tests/test_gtk_theme.sh`.
- **Libadwaita decision: palette-level integration, no restyle.**
  Libadwaita apps ignore GTK themes by design and recolor through
  `org.gnome.desktop.interface color-scheme` /
  `gtk-application-prefer-dark-theme`, which
  `lib/hornero/gtk-theme-manager.sh` already drives. Forcing the theme via
  `GTK_THEME=` or `~/.config/gtk-4.0/gtk.css` widget overrides reaches into
  Libadwaita's private CSS nodes (renamed freely upstream: every GNOME
  upgrade risks breakage) and fights Flatpak portal expectations — so the
  restyle option was rejected. The shipped `gtk-4.0/gtk.css` styles plain
  GTK 4 widgets; an opt-in `@import` snippet for Libadwaita windows is
  documented in `desktop/gtk-theme/README.md` and never installed.
- **Widget-gallery fixture instead of gtk-demo/gtk4-demo (evidence).**
  Neither demo ships on HorneroOS, neither is installed on the dev host
  (`which gtk-demo gtk4-demo` empty), and the Ubuntu CI image has no GTK
  demos — so the demos cannot be the review path. `gallery.py` renders the
  styled widget set under GTK 4 (GTK 3 fallback), skips with exit 2 when no
  bindings/display exist, and auto-quits after ~3 s so suites never block.
  `tests/test_gtk_theme.sh` cross-checks every gallery widget class against
  the shipped selectors. Verified on the dev host: rendered via Gtk4,
  exit 0.
- **Package ownership (no file owned twice).** `materialize.sh` installs
  only the three theme trees (`Hornero-Dark`, `Hornero-Light`,
  `Hornero-Pampa`) to `~/.local/share/themes/` (dev-only `src/`,
  `build.sh`, `gallery.py`, `README.md` never stage); `package()` copies
  them to `/usr/share/themes/` and fails the build when any of the nine
  files is missing. The recipe JSONs keep sole ownership of
  `/usr/share/hornero/themes`. Declared in `packaging/README.md` (layout
  table + written-prefixes), new module row in `profiles/base/profile.toml`,
  gated by `tests/test_gtk_theme.sh` (byte-exact stage check, leak checks)
  and the existing `test_package.sh` prefix audit (allows `/usr/share`).
- **Hornero-native command boundary.** Keybindings, theme operations, Control
  Center navigation, and system actions use `horneroctl` or Shell IPC. The
  config package keeps only its declared Hornero-specific implementation
  helpers; the Shell registry owns GUI destinations. The CLI does not contain
  a user-data migration command, and packaged paths are read-only inputs.

- **Theme catalogue registry (derived, offline-first).**
  `scripts/generate-catalogue.py` derives `catalogue/registry.json`
  from `profiles/themes/*/theme.json` (20 packs); store-style surfaces
  render from the registry without touching packs, wallpapers stay
  fetch-on-demand per `wallpapers.manifest.json`. `tests/test_catalogue.sh`
  fails when the registry is stale or a pack is uncovered. Wired into
  `ci.yml` next to the shortcuts contract.

- **Product collection and palette model are separate.** The eight
  `hornero-originals` looks are first-party creative work, while only
  Hornero Dark, Hornero Light, and Pampa use the versioned semantic token
  model. Patagonia, Fin del Mundo, Quebrada, Iberá, and Buenos Aires
  Nocturno are wallpaper-led looks whose palettes are generated from their
  chosen scenes. The other catalogue entries remain equally selectable
  curated looks. `collection` and `collectionOrder` drive product grouping;
  `family`, `palette`, and `components` describe semantic implementation.
  Keeping those concepts separate avoids false token claims while allowing
  the interface to present every look as a first-class choice. Original
  optional artwork remains listed in `wallpapers.manifest.json` and missing
  media must remain explicit.

- **Factory-defaults audit closure (dotfiles audit gaps, config-owned).**
  `10-hornero-editor.conf` gains `SUDO_EDITOR=nano` and shipped git
  defaults use `core.editor=nano` (vim is not in the factory stack).
  Kitty uses `CaskaydiaCove NF` (the `profiles/factory.json` mono family,
  also used by qt6ct) instead of Hack Nerd Font; `fonts.conf` adds
  sans/serif/mono/emoji aliases with Noto CJK/emoji fallbacks.
  `20-hornero-session.conf` ships the session baseline (XDG dirs,
  `~/.local/bin` PATH, `TERMINAL=kitty`) for non-Hyprland sessions via
  environment.d; `${HOME}` expansion was verified against
  `30-systemd-environment-d-generator`. `mimeapps.list` defaults
  directories to Thunar and `user-dirs.dirs` ships the standard dirs;
  no web handler is set because the factory browser is a deferred
  product decision. Hyprland gains `monitors-user.lua`, loaded after
  the generic `monitors.lua` fallback like the existing
  keybindings/window-rules user files. Optional readers/integrations
  (Cascadia Nerd, Noto CJK/emoji, zsh plugins the factory zshrc already
  sources when present, Thunar gvfs/tumbler/ffmpegthumbnailer/volman,
  nm-connection-editor) are PKGBUILD optdepends only — ISO package
  composition stays owned by HorneroOS/hornero, and no Bluetooth files
  are added here (that capability is owned by the concurrent
  `feat/bluetooth-config-defaults` branch; this branch reuses its
  names and must rebase over it). Elementary cursor package naming was
  not verified offline, so no cursor package was added.
- **Bluetooth defaults (BlueZ + WirePlumber, 2026).** `desktop/bluetooth/main.conf`
  is a factory template, not a shipped `/etc/bluetooth/main.conf`: verified
  `pacman -Ql bluez` (5.87-2) owns that path, so a second owner would be a
  pacman conflict. The package ships it at `/usr/share/hornero/bluetooth/main.conf`
  (materialized per-user as data under `~/.config/hornero/bluetooth/`); an
  admin copies it once, after which it is admin-owned and never overwritten.
  `AutoEnable=true` is explicit (it powers on all controllers at boot;
  it does not restore last `Powered` state — a user power-off persists
  only via the rfkill soft-block restored by systemd-rfkill); `JustWorksRepairing=never`, `AlwaysPairable=false`,
  bounded discoverable/pairable timeouts, no auto-accept agent and no
  passwordless polkit in this repo. WirePlumber policy ships at both
  `~/.config/wireplumber/` and `/etc/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf`
  (codec order `ldac aptx_hd aptx sbc_xq aac sbc`, mSBC + SBC-XQ on,
  documented autoswitch-to-headset warning). No global USB autosuspend
  disable is shipped, and no per-device udev quirk is shipped without a
  sourced VID:PID justification. Enablement is preset-only:
  `/usr/lib/systemd/system-preset/90-hornero-bluetooth.preset` plus
  `packaging/hornero-config.install` running `systemctl preset` (never
  `systemctl enable`); paired devices in `/var/lib/bluetooth` are never
  touched. The shell-owned pairing-agent user unit is deferred to the
  agent workstream (its `ExecStart` binary does not exist in this repo).

## Hornero Signal — theme schema v2 (RFC 0001, 2026-11-16, breaking)

Design authority: RFC 0001 (HorneroOS/docs, amendments 1–2) and mission
HorneroOS/.github#28. Intentional breaking redesign with no compatibility
layer.

- **Schema v2.** `profiles/themes/tokens.schema.json` (2.0.0): `palette`
  carries exactly the RFC §3.1 roles (plus the optional `glow`, amendment 2),
  `terminal` is 16 ANSI colours, metadata is `id`/`name`/`mode`/`gtkTheme`/
  `iconTheme`/`defaultWallpaper`/`wallpaperDir` (+ optional `description`,
  `tags`, `collection`, `collectionOrder`, `colorOnly`, `version`). Removed:
  `schemeType`, `darkMode`, `gtkPreferDark`, `family`, `tokensVersion`,
  `components` and every Material role. `lib/hornero/signal_theme.py`
  validates structure and WCAG (text roles ≥ 4.5:1 on sunken/base/panel/
  raised, on-pairs ≥ 4.5:1, `ruleStrong` ≥ 3:1 on base/panel/lifted,
  terminal readability) and writes the live scheme
  (`$XDG_STATE_HOME/hornero/signal/scheme.json`).
- **Themes.** Added `hornero-signal-night` (factory default),
  `hornero-signal-day`, `hornero-signal-contrast` with RFC §3.2 values.
  Ported to v2 with newly authored Signal palettes: the nine Hornero
  Originals and `landscape`; community ports `catppuccin-mocha`,
  `catppuccin-latte`, `nord-dreams`, `gruvbox`, `rose-pine`, `everforest`,
  `monochrome` keep their canonical surfaces/accents, nudged only where AA
  required it. Removed: `hornero-dark`, `hornero-light`, `hornero-199x`
  (replaced by the Signal flagships; their vendored artwork is not reused and
  was deleted), `neon-city`, `vapor-dreams` (neon/synthwave ricing contradicts
  "no neon gradients"), `soft-morning`, `warm-sunset` (wallpaper-seeded M3
  looks with no palette of their own and no Hornero character).
- **Generators.** `scripts/generate-appearance.py` + `lib/hornero/
  signal_render.py` derive every shipped file from roles only: GTK trees
  (`Hornero-Signal`, `-Day`, `-Contrast`, one per Original) from
  `desktop/gtk-theme/src/signal.css`, libadwaita recolour, qt6ct schemes,
  Kitty/Alacritty/Ghostty/btop/Cava, Hyprland borders, hyprlock. Replaced
  `desktop/gtk-theme/build.sh` + per-theme `src/*.css`,
  `scripts/generate-qt-schemes.py`, `scripts/check-terminal-contrast.py`,
  `lib/hornero/terminal_themes.py`, `generate-m3-colors.py`, `python-m3.sh`.
- **Runtime.** A theme apply renders the live scheme and native themes from
  roles; wallpaper changes only move the wallpaper. Kitty switches its
  `include <id>.conf` line (the wallpaper `colors-kitty.conf` cache include
  is gone). `colors-hyprlock.conf` carries hyprlang variables only and is
  sourced before `hyprlock.conf` declares widgets.
- **Defaults/packaging.** Fonts IBM Plex Sans/Mono/Sans Condensed
  (`ttf-ibm-plex`, hard depend); dropped `python-materialyoucolor`,
  `ttf-material-symbols-variable` and `ttf-cascadia-code-nerd` (Rubik was
  never a package dependency). `profiles/factory.json` records
  `shellLayout.preset = cockpit`. `shell/shell.default.json` and
  `profiles/shell-presets/` stay byte-synced from HorneroOS/shell (owned
  there).
- **Brand.** The bird mark is unchanged; its token-bound colours moved to
  Signal roles; new procedural `hornero-signal-{night,day}.svg` wallpapers.

## Brand audit 2026-11 (Signal)

`wordmark.svg` is now outlined IBM Plex Sans Condensed Bold (it previously
depended on Inter/DejaVu being installed and used a pre-Signal accent);
descriptions of the logo/app/system icons no longer mention the retired
clay/terracotta palette; `assets/social/` adds generated 1280x640 repository
cards (not packaged); `tests/test_brand.sh` rejects the pre-Signal hexes and
live `<text>` in the wordmark and checks the cards against their generator.
The "Brand identity P2" and "Flagship appearance tokens" sections above are
history; the current palette is Hornero Signal (docs/BRAND.md).

## Fastfetch (Signal Bezel Calido)

The first Signal fastfetch (a sun disc plus a blocky bird, `$1`/`$2` colour
slots, `user@host` title) was rejected on sight: the bird read as a crow and
the card leaked the hostname. Rebuilt as an original rufous hornero on its
clay-oven nest with a lit doorway and an aerial (the Nest of the Javi
direction), drawn as pixel art in `desktop/fastfetch/art/*.pix` and generated
into half-block ANSI by `scripts/gen-fastfetch-logo.py` (full 34x18 cells,
compact 20x9). Colours are 16-colour SGR roles only, so Signal themes and
Hornero Chromatic repaint it. `bin/hornero-fetch` adds terminal-aware logo
choice, an optional kitty-protocol image logo (swappable path for the new Javi
art), the user override file and the HorneroOS rows (edition, mode, layout,
theme, Chromatic, build) from local state files. No Nerd Font glyphs, no
network, no hostname by default. Details: `docs/FASTFETCH.md`; gate:
`tests/test_fastfetch.sh`.

## Installer appearance consumer (new authorship)

* **Contract in**: the installer (HorneroOS/installer
  `configure-user-defaults.py`) seeds `~/.config/hornero/appearance.json`
  once at install time (`schemaVersion: 1`, `theme`, `shellPreset`;
  today only `hornero-signal-night` + `cockpit` can reach a plan) and
  never overwrites it. Until this change nothing read that file.
* **Consumer**: `hornero-appearance apply-installer-appearance` in
  `bin/hornero-appearance`, invoked from the Hyprland autostart
  (`desktop/hypr/hyprland.lua.d/autostart.lua`) right before the shell
  starts, so it runs at first login and is a cheap no-op afterwards.
* **Semantics**: the theme is validated against the installed themes
  (`$HORNERO_THEMES_DIR/<id>/theme.json`, i.e. this repo's
  `profiles/themes/`) and applied through the normal theme-apply path;
  the preset is validated against the shipped layout catalogue
  (`profiles/shell-presets/`, user data dir first, then
  `/usr/share/hornero/shell-presets`) and applied through
  `horneroctl shell preset apply <name> --yes`, the same applier the
  shell's own preset flow uses. A consumed marker
  (`$XDG_STATE_HOME/hornero/appearance/installer-applied.json`, with the
  seed's SHA-256) makes consumption exactly-once: later user theme or
  preset changes are never overwritten, and a live scheme or preset
  pointer that already names something else counts as a user choice and
  is left alone. Unknown themes/presets, malformed or foreign-schema
  seeds and a missing `horneroctl` fail closed (nonzero, no marker,
  nothing applied). Gate: `tests/test_installer_appearance.sh`. A real
  first-login desktop run (VM) remains the acceptance gate for the
  applied result; with today's installer values (Signal Night +
  Cockpit, the factory defaults) applying the seed changes nothing
  visible.

## Boot experience (GRUB + Plymouth themes)

* **Where**: `desktop/boot/` (sources), `scripts/render-boot-assets.sh`,
  `bin/hornero-boot-theme`, `docs/BOOT.md`. Shipped inert at
  `/usr/share/grub/themes/hornero-signal` and
  `/usr/share/plymouth/themes/hornero-signal`.
* **Plymouth is optional**: only an `optdepends`, never a hard dependency; the
  tool skips it when absent. Rationale: initramfs hook changes and encrypted-root
  prompts are risky, boot must stay unchanged by default.
* **Binary policy**: PNGs are rendered at build time from SVG (like wallpapers);
  the three `.pf2` fonts are committed (derived from OFL IBM Plex) to avoid a
  `grub` makedepend.
* **Always Signal Night**: boot cannot follow user themes or Chromatic palettes.

## Wallpaper collection: owner curation 2026-11-19

* **What**: the shipped set is now the owner's definitive 57-file selection (`profiles/themes/wallpaper-collection.json`, `assets/wallpapers/<wallpaperDir>/`), copied byte-identically (per-file SHA-256 verified against the curation manifest; `scripts/process-wallpapers.py` not re-run — it remains the recipe behind the three licensed derivatives and must not flatten the animated GIF). Names are content-derived; curated-source filenames survive only as `sourceFile` provenance.
* **Removed from the shipped set** (by SHA-256, not name): the six licensed photos not in the selection — Cuyo/Aconcagua (Genta, CC BY-SA), Iberá (Capper, CC BY), Iguazú (Üstün, CC BY), Pampa (Juanedc, CC BY), Patagonia (ThartmannWiki, CC BY-SA), Quebrada (Gagnon, CC BY-SA). Their same-named dotfiles counterparts in the selection are *different, unverified* images: replacing them is a license regression, recorded here on purpose. Nothing was deleted from the owner's curation workspace, `~/Pictures`, or dotfiles.
* **License policy change**: `unknown` no longer auto-excludes an owner-curated file, but it is never upgraded: 54 files ship as `license: unknown` with the note `owner-curated 2026-11-19, license unverified` (validator-enforced). Only Buenos Aires (Argerich), Beagle Channel (RAYANDBEE) and Condorito (Kevin Jones), all CC BY 2.0, are verified. Flagged files (visible `Microsoft Windows 95` trademark, `Aenami` signature, large text, cigarettes) carry per-file flags and are never factory/website heroes.
* **Defaults**: every theme default now resolves to a shipped file; the factory default stays procedural Signal Night (`hornero-signal-night-01.png`). Iguazú and Monochrome have no true equivalent in the selection (green-mist / tiny-earth fallbacks, honestly labelled). Near-duplicates the owner kept (incl. `-alt`/`-4k`/`-web` variants and the two Signal renders, whose SVG source of truth stays in `assets/brand/`) ship verbatim.
* **Deferred**: `HorneroOS/website` previews/provenance and any installer screenshots still reference the old licensed set and need their own PRs.

## Hyprland factory/user XDG lifecycle (HorneroOS/config#184)

* **Problem**: `/etc/skel/.config/hypr/` was seeded once into each user home and loaded every module relative to `~/.config/hypr/hyprland.lua.d/`. Subsequent `pacman -Syu` upgrades updated `/etc/xdg/hypr/hyprland.lua.d/` without reaching existing users, because stale skel copies in `~/.config/hypr/hyprland.lua.d/` stayed active.
* **Entrypoint split**: `desktop/hypr/hyprland.lua` resolves `user_dir` relative to itself (`<dir>/hyprland.lua.d/`) and `factory_dir` from `HORNERO_HYPR_FACTORY_DIR` (when set), else `/etc/xdg/hypr/hyprland.lua.d/` when `/etc/xdg/hypr/hyprland.lua.d/static.lua` exists, falling back cleanly to `user_dir` for non-packaged and hermetic `--dest` runs.
* **Load precedence**:
  - Immutable factory modules (`monitors.lua`, `autostart.lua`, `environment.lua`, `input.lua`, `gestures.lua`, `layout.lua`, `keybindings-overlay.lua`, `helpers.lua`, `keybindings.lua`, `window-rules.lua`, `animations.lua`, `smart-colors.lua`, `plugins.lua`, `static.lua`) use `load_factory(mod)`: prefer `factory_dir` so package upgrades propagate even when stale skel copies remain in `~/.config/hypr/hyprland.lua.d/`, with per-file fallback to `user_dir`.
  - User override hooks (`monitors-user.lua`, `keybindings-user.lua`, `window-rules-user.lua`) use `load_user(mod)`: always load from `user_dir` first, falling back to `factory_dir` if absent (or skipping cleanly if absent in both).
  - Power users who want to pin a local copy of a factory module replace its `load_factory("...")` call with `load_user("...")` in `~/.config/hypr/hyprland.lua`.
* **Existing-user migration and preservation**: `lib/hornero/refresh-hypr-entrypoint.py` supports both new-style (`local user_dir =`, `load_factory`/`load_user`) and legacy (`local here =`, `dofile(here .. ...)`) entrypoints additively without clobbering local edits. `scripts/materialize.sh` marks `desktop/niri`, `desktop/kitty`, and `desktop/copyq/copyq.conf` with `preserve` (alongside existing `*-user.*` and `qt*ct`/`wireplumber`/`bluetooth` preservation) so re-materializing never overwrites user edits while staging into an empty `PKGBUILD` directory stays byte-identical. Gate: `tests/test_hyprland_lua.sh`, `tests/test_hypr_entrypoint_refresh.py`, `tests/test_materialize.sh`.

## Hornero Chromatic app templates expansion (HorneroOS/config#140)

* **Coverage**: Expanded first-party templates under `share/hornero/chromatic/templates/` to 23 manifests, adding:
  - `nvim-colorscheme` (`hornero-chromatic.lua.tmpl` -> `${XDG_CONFIG_HOME}/nvim/colors/hornero-chromatic.lua`): full `:colorscheme hornero-chromatic` UI, syntax, diff, diagnostic, LSP, and Treesitter highlight groups alongside the existing `nvim` data module (`lua/hornero_chromatic.lua`).
  - `helix` (`helix.toml.tmpl` -> `${XDG_CONFIG_HOME}/helix/themes/hornero-chromatic.toml`): full Helix UI, diagnostic, diff, syntax, and `[palette]` definitions.
  - `delta` (`hornero-chromatic.gitconfig.tmpl` -> `${XDG_CONFIG_HOME}/git/hornero-chromatic.gitconfig`): `[delta "hornero-chromatic"]` feature block (mode-aware `dark`/`light` via `{{#dark}}`/`{{#light}}`) plus `[color "diff"]`, `[color "branch"]`, and `[color "status"]` stanzas.
  - Existing `zed` (`zed/themes/hornero-chromatic.json`) and `foot` (`foot/hornero-chromatic.ini`) templates remain in place and now have explicit `configparser`/mode checks alongside `nvim-colorscheme` (`luac -p`), `helix` (`tomllib.loads` + palette ref verification), and `delta` (`git config --file ... --list`) in `tests/test_chromatic_templates.py`.

## Wallpaper license provenance & size budget audit (HorneroOS/config#182)

* **Audit tooling**: `scripts/validate-wallpapers.py` gains non-breaking `--audit-licenses`, `--json`, `--max-unverified-bytes`, and `--max-file-bytes` flags (tested in `tests/test_validate_wallpapers.py`). Default `scripts/validate.sh` invocation is unchanged.
* **Baseline inventory**: Separates the 3 verified CC BY 2.0 photographs (`1.98 MiB`) and 2 first-party MIT procedural SVG wallpapers (`assets/brand/wallpaper/`, `16.1 KiB`) from the 48 `license=unknown` legacy assets (`66.38 MiB`, 11 of which exceed `1.00 MiB` and account for `50.03 MiB`), giving CC0 replacement PRs a mechanical tracker and optional size-budget gate.

## Native Clipboard & Native-First Polkit

* **CopyQ retirement**: Removed `desktop/copyq/copyq.conf`, `[modules.copyq]` in `profiles/base/profile.toml`, `/etc/xdg/copyq` staging, the `copyq` `optdepends` entry in `packaging/PKGBUILD`, and the `copyq-float` window rule in `desktop/hypr/hyprland.lua.d/window-rules.lua`.
* **Native Hornero Clipboard (`bin/hornero-clipboard`)**: Installed to `/usr/bin/hornero-clipboard` (and `/usr/share/hornero/bin/` / `~/.local/bin/`) and bound to `SUPER + V` (Hyprland) and `Mod+V` (Niri). Calls `qs -c hornero ipc call clipboard toggle` when Quickshell is running with the `clipboard` IPC target, and falls back cleanly to `horneroctl capture clipboard` otherwise. Hyprland's `cliphist` `wl-paste --watch` autostarts are guarded to run only when `qs`/`quickshell` is not running and `cliphist` is installed.
* **Native-First Polkit (`bin/hornero-polkit-fallback`)**: Installed to `/usr/bin/hornero-polkit-fallback` and spawned at startup in both Hyprland (`autostart.lua`) and Niri (`config.kdl`). Waits briefly (~3s) for Hornero Shell's native `Quickshell.Services.Polkit` agent (`modules/polkit/PolkitHost.qml`) to start so `polkit-gnome-authentication-agent-1` does not steal Polkit registration; launches `polkit-gnome` only as a safety fallback if Hornero Shell is not running (`polkit-gnome` moved to `optdepends` in `packaging/PKGBUILD`).

## Performance Platform, Hyprland 0.57.2 Layer Rules, Systemd Slices, SCX & CachyOS Repo Templates

* **Hyprland `0.57.2` animation & QuickShell layer fix (`desktop/hypr/hyprland.lua.d/animations*.lua`)**: Removed the duplicate `windowsMove` block in `animations.lua` and added `hl.layer_rule({ name = "hornero-shell-no-anim", match = { namespace = "^hornero-.*$" }, no_anim = true })` across all shipped animation modules so compositor `layers` transitions never double-animate QuickShell's `MotionAnim` / `Choreography.reducedMotion`.
* **Niri & Sway gaming parity (`desktop/niri/config.kdl`, `desktop/sway/config`)**: Expanded Niri's single gaming `window-rule` to cover `steam_app.*|gamescope|steam_proton|.*\.exe` with `open-fullscreen true` and `variable-refresh-rate true` (paired with `variable-refresh-rate on-demand=true` output guidance), and aligned Sway's single gaming rule with `inhibit_idle fullscreen`.
* **Systemd resource slices (`desktop/systemd/user/`, `system/systemd-slice/`)**: Extended user slices under `app.slice` with `app-games.slice` (`CPUWeight=200`, `IOWeight=200`, `ManagedOOM*=auto`) and `app-studio.slice` (`CPUWeight=150`, `IOWeight=150`, `MemoryHigh=75%`) alongside `app-agents.slice` (`CPUWeight=50`, `IOWeight=50`, `MemoryHigh=60%`) and `app-models.slice` (`CPUWeight=20`, `IOWeight=20`, `MemoryHigh=50%`), plus `system/systemd-slice/user-.slice.d/10-hornero-workstation.conf` (`/usr/lib/systemd/system/user-.slice.d/`) enabling full cgroup v2 accounting.
* **Sysctl audit (`system/sysctl.d/99-hornero-workstation.conf`)**: Verified all 9 enabled sysctls (`vm.swappiness=180`, `vm.page-cluster=0`, `vm.watermark_boost_factor=0`, `vm.watermark_scale_factor=125`, `vm.max_map_count=1048576`, `fs.inotify.max_user_watches=524288`, `fs.inotify.max_user_instances=1024`, `net.core.default_qdisc=fq`, `net.ipv4.tcp_congestion_control=bbr`) and documented measurement, tradeoff, stock default, and runtime `sysctl -w` restore commands for every key.
* **SCX & 7 performance profiles (`system/scx/`)**: Added `profiles.toml` mapping the 7 canonical profiles (`balanced`, `performance`, `development`, `studio`, `gaming`, `competitive-gaming`, `battery`) to `scx_loader.service` schedulers (`scx_cosmos`, `scx_bpfland`, `scx_rusty`, `scx_lavd`, `scx_flash`) with single-scheduler exclusivity (`scx.service`, `ananicy-cpp.service`, `auto-cpufreq.service`, `tuned.service`) and native EEVDF fallback, plus a reference `scx_loader.toml` shipped under `/usr/share/hornero/scx/`.
* **CachyOS 3-level repository templates (`system/pacman/`)**: Shipped declarative policy (`cachyos-policy.toml`) and drop-in templates (`cachyos-level1-kernel.conf`, `cachyos-level2-performance.conf`, `cachyos-level3-userspace.conf`) under `/usr/share/hornero/pacman/` preserving `SigLevel = Required DatabaseOptional`, pinning `cachyos-keyring` master fingerprint `882DCFE48E2051D48E2562ABF3B607488DB35A47`, warning on `[chaotic-aur]` precedence overlap, keeping Arch userspace untouched in Levels 1 & 2, and gating Level 3 behind explicit ISA probe + confirmation + snapshot plan.
* **Dotfiles deduplication & missing-only seeding (`scripts/seed-user.sh`, `packaging/PKGBUILD`)**: Added `desktop/thunar/uca.xml` to `/etc/skel/.config/Thunar/uca.xml` and `/usr/share/hornero/thunar/uca.xml` (still excluding `/etc/xdg/Thunar/uca.xml` to avoid Arch `thunar` file conflict), wired missing-only seeding in `scripts/seed-user.sh` alongside Ghostty seeding, and declared Hornero runtime desktop tools (`hyprlock`, `hypridle`, `grim`, `slurp`, `wl-clipboard`, `cliphist`, `swappy`, `brightnessctl`, `pamixer`, `playerctl`, `scx-scheds`, `scx-tools`) in `packaging/PKGBUILD` `optdepends`.
* **Hypridle inhibitor contract (`desktop/hypr/hypridle.conf`)**: Explicitly pinned `ignore_dbus_inhibit = false`, `ignore_systemd_inhibit = false`, and `ignore_wayland_inhibit = false` in `general {}` so Hornero Shell's native `general.idle.keepAwake` (`IdleInhibitor` / `systemd-inhibit`) and gaming/media `idle_inhibit` rules reliably block DPMS off and suspend without host-specific workarounds.

## Edition Policy Parity (SCX `balanced` & CachyOS Level 1 Allowlist)

* **SCX `balanced` profile (`system/scx/profiles.toml`, `system/scx/scx_loader.toml`)**: Aligned `[profiles.balanced]` to native Linux EEVDF (`scx_scheduler = ""`, `scx_mode = ""`) and left `default_sched` unset in `scx_loader.toml` to match `HorneroOS/hornero` (`editions/catalogue.yaml` and `horneroctl perf`) and `HorneroOS/installer` (`system-allowlist.yaml`). All six opt-in SCX profiles (`performance`, `development`, `studio`, `gaming`, `competitive-gaming`, `battery`) remain mapped to their canonical `scx_loader.toml` schedulers.
* **CachyOS Level 1 allowlist (`system/pacman/cachyos-policy.toml`, `system/pacman/cachyos-level1-kernel.conf`)**: Removed `linux-cachyos-hardened-nvidia-open` (hardened kernel explicitly has `nvidiaModule.open: null`), `linux-cachyos-zfs`, and `linux-cachyos-eac-zfs` from Level 1 so the 18-package allowlist matches `HorneroOS/hornero/editions/catalogue.yaml` and `HorneroOS/installer/image/calamares/system-allowlist.yaml` 1:1. Enforced both contracts in `scripts/validate.sh`, `tests/test_workstation_perf_configs.py`, and `.github/workflows/ci.yml`.
