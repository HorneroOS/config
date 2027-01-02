#!/usr/bin/env bash
# validate.sh - syntax-validate every shipped config format. No HOME writes.
# Usage: scripts/validate.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0
pass() { echo "VALIDATE-PASS: $1"; }
fail() { echo "VALIDATE-FAIL: $1" >&2; FAIL=1; }

# --- shell (shellcheck when available) -----------------------------------------
if command -v shellcheck >/dev/null 2>&1; then
  if shellcheck -S warning "$REPO_ROOT"/scripts/*.sh "$REPO_ROOT"/lib/hornero/*.sh \
      "$REPO_ROOT"/bin/hornero-* \
      "$REPO_ROOT"/tests/*.sh; then
    pass "shellcheck"
  else
    fail "shellcheck"
  fi
else
  echo "VALIDATE-SKIP: shellcheck not installed" >&2
fi

# --- desktop entries (desktop-file-validate when available) --------------------
if command -v desktop-file-validate >/dev/null 2>&1; then
  # Session entries under desktop/wayland-sessions/ are INI-checked in the
  # Python block below instead: desktop-file-validate does not know the
  # DesktopNames session key that display managers use to set
  # XDG_CURRENT_DESKTOP, so it false-positives on every session file.
  if desktop-file-validate "$REPO_ROOT"/share/applications/*.desktop; then
    pass "desktop-file-validate"
  else
    fail "desktop-file-validate"
  fi
else
  echo "VALIDATE-SKIP: desktop-file-validate not installed" >&2
fi

# --- Ghostty native parser (optional on non-Arch hosts) -------------------------
if command -v ghostty >/dev/null 2>&1; then
  if bash "$REPO_ROOT/scripts/validate-ghostty-config.sh"; then
    pass "Ghostty config and fallback theme"
  else
    fail "Ghostty config and fallback theme"
  fi
else
  echo "VALIDATE-SKIP: Ghostty native parser is not installed" >&2
fi

# --- Witty native parser (optional when witty is absent) -----------------------
if command -v witty >/dev/null 2>&1; then
  if bash "$REPO_ROOT/scripts/validate-witty-config.sh"; then
    pass "Witty config and fallback theme"
  else
    fail "Witty config and fallback theme"
  fi
else
  echo "VALIDATE-SKIP: Witty native parser is not installed" >&2
fi

if python3 "$REPO_ROOT/scripts/validate-wallpapers.py"; then
  pass "licensed wallpaper assets and provenance"
else
  fail "licensed wallpaper assets and provenance"
fi

# --- structured formats via python stdlib ---------------------------------------
if python3 "$REPO_ROOT/scripts/validate_kitty_remote_control.py" \
    "$REPO_ROOT/desktop/kitty/kitty.conf"; then
  pass "Kitty remote control is explicitly disabled"
else
  fail "Kitty remote control is explicitly disabled"
fi

if ! python3 - "$REPO_ROOT" <<'PY'
import configparser, json, re, sys, tomllib, xml.etree.ElementTree as ET
from pathlib import Path
root = Path(sys.argv[1])
errors = []
def err(msg): errors.append(msg)

# JSON: theme packs + nests + personalities + manifest + Hornero Apps policy + Studio presets (strict)
for f in sorted((root/"profiles"/"themes").rglob("*.json")) + sorted((root/"profiles"/"nests").glob("*.json")) + sorted((root/"profiles"/"personalities").glob("*.json")) + [root/"desktop"/"hornero-apps"/"policy.json", root/"desktop"/"studio-presets"/"presets.json"]:
    try: json.loads(f.read_text())
    except Exception as e: err(f"{f}: {e}")
# theme.json: schema v2 (structure + contrast) is gated by check-contrast.py
# below; here only the directory/id contract.
for f in sorted((root/"profiles"/"themes").glob("*"+"/theme.json")):
    try:
        d = json.loads(f.read_text())
        if d.get("schemaVersion") != 2: err(f"{f}: schemaVersion must be 2")
        if d.get("id") != f.parent.name: err(f"{f}: id mismatch with directory")
    except Exception as e: err(f"{f}: {e}")

# JSONC: fastfetch (strip // and /* */ comments)
ff = root/"desktop"/"fastfetch"/"config.jsonc"
try:
    text = ff.read_text()
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"(?m)(^|[^:])//.*$", r"\1", text)
    json.loads(text)
except Exception as e: err(f"{ff}: {e}")

# TOML: handlr + base profile + Yazi + SCX + CachyOS pacman policy
for f in (root/"xdg"/"handlr"/"handlr.toml", root/"profiles"/"base"/"profile.toml",
          root/"desktop"/"alacritty"/"alacritty.toml",
          root/"desktop"/"alacritty"/"hornero-signal-night.toml",
          root/"desktop"/"alacritty"/"hornero-signal-day.toml",
          root/"desktop"/"alacritty"/"hornero-colors.toml",
          root/"desktop"/"yazi"/"yazi.toml",
          root/"desktop"/"yazi"/"keymap.toml",
          root/"system"/"scx"/"profiles.toml",
          root/"system"/"scx"/"scx_loader.toml",
          root/"system"/"pacman"/"cachyos-policy.toml"):
    try: tomllib.loads(f.read_text())
    except Exception as e: err(f"{f}: {e}")

# Ghostty and Witty use a line-oriented key=value config and native palette theme files.
for term_dir in ("ghostty", "witty"):
    term_config = root/"desktop"/term_dir/f"config.{term_dir}"
    for line_no, line in enumerate(term_config.read_text().splitlines(), 1):
        stripped = line.strip()
        if stripped and not stripped.startswith("#") and "=" not in stripped:
            err(f"{term_config}:{line_no}: expected key = value")
    term_theme = root/"desktop"/term_dir/"themes"/"Hornero Dynamic"
    palette_entries = 0
    for line_no, line in enumerate(term_theme.read_text().splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"): continue
        if not re.fullmatch(r"palette = (?:[0-9]|1[0-5])=#[0-9A-Fa-f]{6}", stripped) and not re.fullmatch(
            r"(?:background|foreground|cursor-color|cursor-text|selection-background|selection-foreground) = #[0-9A-Fa-f]{6}", stripped
        ):
            err(f"{term_theme}:{line_no}: invalid {term_dir} theme entry: {stripped}")
        if stripped.startswith("palette = "): palette_entries += 1
    if palette_entries != 16: err(f"{term_theme}: expected 16 palette entries, got {palette_entries}")

# INI with sections: gtk settings, thunar renamerc, xdg-desktop-portal, systemd unit, desktop entries
for f in (root/"desktop"/"gtk"/"settings.ini",
          root/"desktop"/"thunar"/"renamerc"):
    try:
        cp = configparser.ConfigParser(strict=True)
        cp.read_string(f.read_text())
        if not cp.sections(): err(f"{f}: no sections parsed")
    except Exception as e: err(f"{f}: {e}")

for f in (root/"desktop"/"xdg-desktop-portal"/"hyprland-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"niri-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"mango-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"sway-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"scroll-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"miracle-wm-portals.conf",
          root/"desktop"/"xdg-desktop-portal"/"labwc-portals.conf",
          *sorted((root/"desktop"/"wayland-sessions").glob("*.desktop")),
          root/"desktop"/"systemd"/"user"/"hornero-flathub-setup.service",
          root/"desktop"/"systemd"/"user"/"app-agents.slice",
          root/"desktop"/"systemd"/"user"/"app-models.slice",
          root/"desktop"/"systemd"/"user"/"app-games.slice",
          root/"desktop"/"systemd"/"user"/"app-studio.slice",
          root/"system"/"systemd-slice"/"user-.slice.d"/"10-hornero-workstation.conf",
          root/"desktop"/"studio-presets"/"obs-studio"/"basic.ini",
          root/"desktop"/"studio-presets"/"obs-studio"/"vaapi-1080p60.ini",
          root/"desktop"/"studio-presets"/"obs-studio"/"nvenc-1080p60.ini",
          root/"share"/"applications"/"hornero-apps.desktop",
          root/"share"/"applications"/"hornero-appimage-import.desktop"):
    try:
        cp = configparser.ConfigParser(strict=True, interpolation=None)
        cp.optionxform = str
        cp.read_string(f.read_text())
        if not cp.sections(): err(f"{f}: no sections parsed")
    except Exception as e: err(f"{f}: {e}")

# btop.conf is sectionless key=value: every non-empty non-comment line needs '='
btop = root/"desktop"/"btop"/"btop.conf"
n = 0
for line in btop.read_text().splitlines():
    s = line.strip()
    if not s or s.startswith("#"): continue
    n += 1
    if "=" not in s: err(f"{btop}: line without '=': {s[:60]}")
if n == 0: err(f"{btop}: no settings parsed")

btop_theme = root/"desktop"/"btop"/"themes"/"Hornero Dynamic.theme"
theme_keys = set()
for line in btop_theme.read_text().splitlines():
    s = line.strip()
    if not s or s.startswith("#"): continue
    m = re.fullmatch(r'theme\[([a-z_]+)\]="([^"]*)"', s)
    if not m: err(f"{btop_theme}: invalid theme setting: {s[:60]}")
    else: theme_keys.add(m.group(1))
if len(theme_keys) != 42: err(f"{btop_theme}: expected 42 unique native theme colors, found {len(theme_keys)}")

# cava config: sectionless key=value with ';'-comments
cava = root/"desktop"/"cava"/"config"
n = 0
for line in cava.read_text().splitlines():
    s = line.strip()
    if not s or s.startswith("#") or s.startswith(";") or (s.startswith("[") and s.endswith("]")): continue
    n += 1
    if "=" not in s: err(f"{cava}: line without '=': {s[:60]}")
if n == 0: err(f"{cava}: no settings parsed")

cava_theme = root/"desktop"/"cava"/"themes"/"Hornero Dynamic"
try:
    cp = configparser.ConfigParser(strict=True, interpolation=None)
    cp.read_string(cava_theme.read_text())
    if "color" not in cp: err(f"{cava_theme}: missing [color] section")
    elif cp["color"].getint("gradient_count", fallback=0) != 4:
        err(f"{cava_theme}: expected four generated gradient colors")
except Exception as e: err(f"{cava_theme}: {e}")

# XML: fontconfig + thunar custom actions
for f in (root/"desktop"/"fontconfig"/"fonts.conf", root/"desktop"/"thunar"/"uca.xml"):
    try: ET.fromstring(f.read_text())
    except Exception as e: err(f"{f}: {e}")

# thunar accels: s-expression lines
acc = root/"desktop"/"thunar"/"accels.scm"
for line in acc.read_text().splitlines():
    s = line.strip()
    if s and not (s.startswith("(") and s.endswith(")")):
        err(f"{acc}: not an s-expr: {s[:60]}")

if errors:
    print("VALIDATE-FAIL: structured formats", file=sys.stderr)
    for e in errors: print("  -", e, file=sys.stderr)
    sys.exit(1)
PY
then
  fail "structured formats"
else
  pass "structured formats (json/jsonc/toml/ini/btop/cava/xml/scm)"
fi

# --- git config parses ------------------------------------------------------------
if git config --file "$REPO_ROOT/xdg/git/config" --list >/dev/null 2>&1; then
  pass "git config syntax"
else
  fail "git config syntax"
fi

# --- hypr sanity: Lua-only config, luac parses, modules resolve -----------------
HYPR_FAIL=0
if grep -rn "{{" "$REPO_ROOT/desktop/hypr" 2>/dev/null; then
  fail "hypr chezmoi leftovers"; HYPR_FAIL=1
fi
if [[ -e "$REPO_ROOT/desktop/hypr/hyprland.conf" || -d "$REPO_ROOT/desktop/hypr/hyprland.conf.d" ]]; then
  echo "VALIDATE-FAIL: legacy hyprlang config remains under desktop/hypr (hypridle/hyprlock .conf belong to separate apps and are exempt only at the top level)" >&2
  HYPR_FAIL=1; FAIL=1
fi
for f in "$REPO_ROOT"/desktop/hypr/hyprland.lua "$REPO_ROOT"/desktop/hypr/hyprland.lua.d/*.lua; do
  if command -v luac >/dev/null 2>&1; then
    if ! luac -p "$f"; then
      echo "VALIDATE-FAIL: luac -p failed: $f" >&2
      HYPR_FAIL=1; FAIL=1
    fi
  fi
  if grep -qE "hyprland\.conf|scripts/[A-Za-z-]+\.sh" "$f"; then
    echo "VALIDATE-FAIL: dangling legacy reference in $f" >&2
    HYPR_FAIL=1; FAIL=1
  fi
done
HYPR_MOD_COUNT=0
while IFS= read -r mod; do
  HYPR_MOD_COUNT=$((HYPR_MOD_COUNT + 1))
  if [[ ! -e "$REPO_ROOT/desktop/hypr/hyprland.lua.d/$mod" ]]; then
    echo "VALIDATE-FAIL: hyprland.lua loads missing module: $mod" >&2
    HYPR_FAIL=1; FAIL=1
  fi
done < <(grep -oE '(load_factory|load_user)\("[^"]+\.lua"\)|dofile\(here \.\. "[^"]+\.lua"\)' "$REPO_ROOT/desktop/hypr/hyprland.lua" | sed -E 's/.*"([^"]+)".*/\1/')
if [[ $HYPR_MOD_COUNT -lt 17 ]]; then
  echo "VALIDATE-FAIL: hyprland.lua resolved only $HYPR_MOD_COUNT modules (expected >= 17)" >&2
  HYPR_FAIL=1; FAIL=1
fi
if ! python3 - "$REPO_ROOT/desktop/hypr/hyprland.lua.d" <<'PY'
import re, sys
from pathlib import Path
hypr_d = Path(sys.argv[1])
errors = []
for anim_file in sorted(hypr_d.glob("animations*.lua")):
    text = anim_file.read_text(encoding="utf-8")
    leaves = re.findall(r'leaf\s*=\s*"([^"]+)"', text)
    if len(leaves) != len(set(leaves)):
        dups = sorted({l for l in leaves if leaves.count(l) > 1})
        errors.append(f"{anim_file.name}: duplicate animation leaf(s): {dups}")
    if "hl.layer_rule" not in text or "no_anim = true" not in text:
        errors.append(f"{anim_file.name}: missing QuickShell hl.layer_rule no_anim = true")
if errors:
    for e in errors:
        print("VALIDATE-FAIL:", e, file=sys.stderr)
    sys.exit(1)
PY
then
  HYPR_FAIL=1; FAIL=1
fi
[[ $HYPR_FAIL -eq 0 ]] && pass "hypr sanity (Lua-only, luac -p, modules resolve, no legacy refs)"

# --- Niri config ---------------------------------------------------------------
NIRI_CONFIG="$REPO_ROOT/desktop/niri/config.kdl"
if [[ ! -s "$NIRI_CONFIG" ]]; then
  fail "Niri config missing or empty"
elif command -v niri >/dev/null 2>&1; then
  if NIRI_CONFIG="$NIRI_CONFIG" niri validate; then
    pass "Niri config parses with installed niri"
  else
    fail "Niri config parser"
  fi
else
  # Static contract only: this is not a substitute for upstream niri validate.
  grep -q '^binds {' "$NIRI_CONFIG" \
    && grep -q 'NIRI_SOCKET=' "$NIRI_CONFIG" \
    && grep -q 'horneroctl shell start --yes' "$NIRI_CONFIG" \
    && grep -q 'Mod+Shift+B.*layoutPicker' "$NIRI_CONFIG" \
    && pass "Niri config presence and Hornero binding contract (niri parser unavailable)" \
    || fail "Niri config Hornero binding contract"
fi

# --- Experimental compositor configs (PR-COMP-4) --------------------------------
# Static contracts only (compositor binaries are optional on this host):
# every provided session must start Hornero Shell + the Polkit fallback,
# carry the Signal Night focus color, and parse in its native format.
SEVEN_FAIL=0
for comp_file in \
  "$REPO_ROOT/desktop/mango/config.conf" \
  "$REPO_ROOT/desktop/sway/config" \
  "$REPO_ROOT/desktop/scroll/config" \
  "$REPO_ROOT/desktop/miracle-wm/config.yaml" \
  "$REPO_ROOT/desktop/labwc/autostart"; do
  grep -q 'horneroctl shell start --yes' "$comp_file" || SEVEN_FAIL=1
  grep -q 'hornero-polkit-fallback' "$comp_file" || SEVEN_FAIL=1
done
grep -qi 'F2AC52' "$REPO_ROOT/desktop/mango/hornero-colors.conf" || SEVEN_FAIL=1
grep -q '#F2AC52' "$REPO_ROOT/desktop/sway/hornero-colors.conf" || SEVEN_FAIL=1
grep -q '#F2AC52' "$REPO_ROOT/desktop/scroll/hornero-colors.conf" || SEVEN_FAIL=1
grep -q 'F2AC52' "$REPO_ROOT/desktop/miracle-wm/config.yaml" || SEVEN_FAIL=1
grep -q '#F2AC52' "$REPO_ROOT/desktop/labwc/rc.xml" || SEVEN_FAIL=1
if ! python3 - "$REPO_ROOT" <<'PY'
import sys, xml.etree.ElementTree as ET
from pathlib import Path
root = Path(sys.argv[1])
ET.parse(root / "desktop" / "labwc" / "rc.xml")
try:
    import yaml
    yaml.safe_load((root / "desktop" / "miracle-wm" / "config.yaml").read_text())
except ImportError:
    pass  # yamllint/PyYAML are CI-side gates; XML parse above is the hard local one
PY
then
  SEVEN_FAIL=1
fi
[[ $SEVEN_FAIL -eq 0 ]] \
  && pass "experimental compositor configs (startup contract, Signal colors, XML/YAML parse)" \
  || fail "experimental compositor configs"

# --- Hornero GTK theme (parser errors + index.theme + src sync) -----------------
if ! python3 - "$REPO_ROOT" <<'PY'
import configparser, re, sys
from pathlib import Path
root = Path(sys.argv[1])
errors = []
def err(msg): errors.append(msg)
trees = sorted(p.name for p in (root / "desktop/gtk-theme").glob("Hornero-*") if p.is_dir())
if "Hornero-Signal" not in trees or "Hornero-Signal-Day" not in trees:
    err("Hornero-Signal and Hornero-Signal-Day GTK trees are required")
for variant in trees:
    tdir = root / "desktop/gtk-theme" / variant
    try:
        idx = configparser.ConfigParser(strict=True)
        idx.read_string((tdir / "index.theme").read_text())
        if idx.get("X-GNOME-Metatheme", "GtkTheme", fallback=None) != variant:
            err(f"{variant}/index.theme GtkTheme mismatch")
    except Exception as e:
        err(f"{variant}/index.theme: {e}")
    for ver in ("gtk-3.0", "gtk-4.0"):
        try:
            bare = re.sub(r"/\*.*?\*/", "", (tdir / ver / "gtk.css").read_text(), flags=re.S)
        except Exception as e:
            err(f"{variant}/{ver}/gtk.css unreadable: {e}")
            continue
        if bare.count("{") != bare.count("}"):
            err(f"{variant}/{ver}/gtk.css unbalanced braces (parser error)")
        for m in re.finditer(r"@define-color\s+\S+\s+([^;]+);", bare):
            if not re.fullmatch(r"#[0-9a-fA-F]{6}", m.group(1).strip()):
                err(f"{variant}/{ver}/gtk.css bad @define-color value")
if errors:
    print("VALIDATE-FAIL: GTK theme", file=sys.stderr)
    for e in errors: print("  -", e, file=sys.stderr)
    sys.exit(1)
PY
then
  fail "GTK theme (gtk.css parse + index.theme)"
else
  pass "GTK theme (gtk.css parse + index.theme)"
fi
if python3 "$REPO_ROOT/scripts/generate-appearance.py" --check; then
  pass "generated appearance files (GTK/Qt/kitty/alacritty/ghostty/btop/cava/hypr/hyprlock) match schema-v2 themes"
else
  fail "generated appearance files drifted (run scripts/generate-appearance.py)"
fi

# --- theme schema v2 + contrast (WCAG AA, fails the build on violation) ----------
if python3 "$REPO_ROOT/scripts/check-contrast.py" --themes-dir "$REPO_ROOT/profiles/themes"; then
  pass "theme schema v2 + contrast (WCAG AA)"
else
  fail "theme schema v2 + contrast (WCAG AA)"
fi

# --- Hornero Signal: no Material / M3 machinery in shipped first-party files -----
# Historical records (DECISIONS changelog, wallpaper audits), the tests that
# assert these names are rejected, and the byte-synced HorneroOS/shell
# payload (owned and scanned upstream) are exempt. The shell.json migration
# golden cases are such a record: they pin the pre-Signal v1.2.79 factory
# file byte-exact, because migrating its retired values is what they test.
if material_hits="$(cd "$REPO_ROOT" && git grep -n -I -i -E \
    'materialyoucolor|material[ _-]?symbols|material ?you|material design|\bm3[a-z_]*\b|schemeType|tonal-spot|surfaceContainer|onSurfaceVariant' \
    -- . ':!docs/DECISIONS.md' ':!profiles/themes/dotfiles-wallpaper-audit.json' \
    ':!tests/golden/shell-migrations' \
    ':!profiles/themes/organization-wallpaper-inventory.json' ':!profiles/themes/wallpaper-candidates.json' \
    ':!shell/shell.default.json' ':!profiles/shell-presets' ':!scripts/validate.sh' \
    ':!tests/test_contrast.sh' ':!tests/test_catalogue.sh' ':!tests/test_desktop_integration.sh' \
    2>/dev/null)"; then
  echo "$material_hits" >&2
  fail "Material/M3 references remain in first-party files"
else
  pass "no Material/M3 references in first-party files"
fi

# --- brand SVGs: well-formed XML, vector-only, self-contained ----------------------
if python3 - "$REPO_ROOT/assets/brand" <<'PY'
import re, sys, xml.etree.ElementTree as ET
from pathlib import Path
brand = Path(sys.argv[1])
errors = []
required = ["logo.svg", "logo-symbolic.svg", "logo-mono.svg", "logo-dark.svg",
            "logo-light.svg", "wordmark.svg", "favicon.svg",
            "icons/hornero-app.svg", "icons/hornero-system.svg",
            "wallpaper/hornero-signal-night.svg", "wallpaper/hornero-signal-day.svg"]
for rel in required:
    if not (brand / rel).is_file():
        errors.append(f"missing required brand asset: {rel}")
for f in sorted(brand.rglob("*.svg")):
    try:
        ET.parse(f)
    except Exception as e:
        errors.append(f"{f}: not well-formed: {e}")
    text = f.read_text()
    if "<image" in text or "data:image" in text:
        errors.append(f"{f}: embedded raster (binaries are never vendored)")
    body = re.sub(r'xmlns(?::\w+)?="[^"]*"', "", text)
    if re.search(r"https?://", body):
        errors.append(f"{f}: external reference (must be self-contained)")
if errors:
    for e in errors:
        print(f"VALIDATE-FAIL: brand {e}", file=sys.stderr)
    sys.exit(1)
print(f"VALIDATE-PASS: brand SVGs ({len(required)} required present)")
PY
then
  pass "brand SVGs (well-formed, vector-only, self-contained)"
else
  fail "brand SVGs"
fi

# --- Bluetooth: BlueZ template + WirePlumber policy + systemd preset --------
if python3 - "$REPO_ROOT" <<'PY'
import configparser, re, sys
from pathlib import Path
root = Path(sys.argv[1]); errors = []
main = root/"desktop/bluetooth/main.conf"
cp = configparser.ConfigParser(strict=True); cp.optionxform = str
try:
    cp.read_string(main.read_text())
    if cp.get("Policy", "AutoEnable", fallback="") != "true":
        errors.append("main.conf: Policy.AutoEnable must be true")
    if cp.get("General", "JustWorksRepairing", fallback="") != "never":
        errors.append("main.conf: JustWorksRepairing must be never")
    if cp.get("General", "AlwaysPairable", fallback="") != "false":
        errors.append("main.conf: AlwaysPairable must be false")
except Exception as e: errors.append(f"{main}: {e}")
if re.search(r"(?m)^\s*AutoEnable\s*=\s*false", main.read_text()):
    errors.append("main.conf: AutoEnable=false present")
wp = (root/"desktop/wireplumber/wireplumber.conf.d/51-hornero-bluetooth.conf").read_text()
for needle in ("bluez5.enable-sbc-xq = true", "bluez5.enable-msbc = true",
               "bluetooth.autoswitch-to-headset-profile = true", "a2dp_sink"):
    if needle not in wp: errors.append(f"wireplumber bluetooth policy missing: {needle}")
if "autosuspend" in wp.lower().replace("# no autosuspend property is set here", "") and "bluez5" in wp and re.search(r"autosuspend\s*=\s*(false|0|-1)", wp):
    errors.append("wireplumber: global autosuspend disable is forbidden")
codecs = re.search(r"bluez5\.codecs\s*=\s*\[([^\]]+)\]", wp)
if not codecs or [c.strip() for c in codecs.group(1).split()] != ["ldac","aptx_hd","aptx","sbc_xq","aac","sbc"]:
    errors.append("wireplumber: codec order must be ldac aptx_hd aptx sbc_xq aac sbc")
preset = (root/"desktop/systemd/90-hornero-bluetooth.preset").read_text()
if preset.strip().splitlines()[-1] != "enable bluetooth.service":
    errors.append("preset must enable bluetooth.service only")
for e in errors: print("VALIDATE-FAIL: bluetooth", e, file=sys.stderr)
sys.exit(1 if errors else 0)
PY
then
  pass "Bluetooth (AutoEnable=true, JustWorksRepairing=never, WirePlumber codecs, preset)"
else
  fail "Bluetooth config contract"
fi

# --- Workstation sysctl + systemd preset + slices + SCX + CachyOS pacman + Studio ALSA ---
if python3 - "$REPO_ROOT" <<'PY'
import configparser, re, sys, tomllib
from pathlib import Path
root = Path(sys.argv[1])
errors = []

sysctl = root / "system/sysctl.d/99-hornero-workstation.conf"
kv = {}
for idx, raw in enumerate(sysctl.read_text().splitlines(), 1):
    line = raw.strip()
    if not line or line.startswith("#"):
        continue
    m = re.fullmatch(r"([a-z0-9_.-]+)\s*=\s*(\S+)", line)
    if not m:
        errors.append(f"{sysctl}:{idx}: invalid sysctl line: {line}")
    else:
        kv[m.group(1)] = m.group(2)
expected_sysctl = {
    "vm.swappiness": "180",
    "vm.page-cluster": "0",
    "vm.watermark_boost_factor": "0",
    "vm.watermark_scale_factor": "125",
    "vm.max_map_count": "1048576",
    "fs.inotify.max_user_watches": "524288",
    "fs.inotify.max_user_instances": "1024",
    "net.core.default_qdisc": "fq",
    "net.ipv4.tcp_congestion_control": "bbr",
}
for k, v in expected_sysctl.items():
    if kv.get(k) != v:
        errors.append(f"{sysctl}: expected {k} = {v}, got {kv.get(k)!r}")

preset = root / "system/systemd-preset/90-hornero-workstation.preset"
directives = [
    line.strip()
    for line in preset.read_text().splitlines()
    if line.strip() and not line.strip().startswith("#")
]
for unit in ("systemd-oomd.service", "paccache.timer", "fstrim.timer"):
    if f"enable {unit}" not in directives:
        errors.append(f"{preset}: missing enable {unit}")

# Systemd slices: app-{agents,models,games,studio}.slice + user-.slice.d
for sname in ("app-agents.slice", "app-models.slice", "app-games.slice", "app-studio.slice"):
    spath = root / "desktop/systemd/user" / sname
    if not spath.is_file():
        errors.append(f"missing systemd user slice: {spath}")
    else:
        cp = configparser.ConfigParser(strict=True, interpolation=None)
        cp.read_string(spath.read_text())
        if "Slice" not in cp or cp["Slice"].get("Slice") != "app.slice":
            errors.append(f"{spath}: must declare Slice=app.slice")

# SCX performance profiles & scx_loader template
scx_profiles = tomllib.loads((root / "system/scx/profiles.toml").read_text())
expected_profiles = {
    "balanced", "performance", "development", "studio",
    "gaming", "competitive-gaming", "battery",
}
if set(scx_profiles.get("profiles", {})) != expected_profiles:
    errors.append(f"system/scx/profiles.toml profiles mismatch: {set(scx_profiles.get('profiles', {}))}")
if scx_profiles.get("native_fallback") != "eevdf":
    errors.append("system/scx/profiles.toml native_fallback must be eevdf")
scx_loader = tomllib.loads((root / "system/scx/scx_loader.toml").read_text())
if scx_loader.get("default_sched"):
    errors.append(
        "system/scx/scx_loader.toml must not set default_sched "
        "(balanced defaults to native EEVDF)"
    )
for pid, pdata in scx_profiles.get("profiles", {}).items():
    sched = pdata.get("scx_scheduler")
    if pid == "balanced":
        if sched != "":
            errors.append(
                f"system/scx/profiles.toml[balanced]: expected empty scx_scheduler "
                f"(native EEVDF), got {sched!r}"
            )
        if pdata.get("scx_mode") != "":
            errors.append(
                f"system/scx/profiles.toml[balanced]: expected empty scx_mode "
                f"(native EEVDF), got {pdata.get('scx_mode')!r}"
            )
    elif sched not in scx_loader.get("scheds", {}):
        errors.append(f"system/scx/profiles.toml[{pid}]: scheduler {sched!r} missing from scx_loader.toml")

# CachyOS 3-level pacman templates & policy
pac_policy = tomllib.loads((root / "system/pacman/cachyos-policy.toml").read_text())
if pac_policy.get("sig_level") != "Required DatabaseOptional":
    errors.append("cachyos-policy.toml must enforce SigLevel = Required DatabaseOptional")
levels = pac_policy.get("levels", {})
expected_l1_allowlist = {
    "linux-cachyos",
    "linux-cachyos-headers",
    "linux-cachyos-lts",
    "linux-cachyos-lts-headers",
    "linux-cachyos-bore",
    "linux-cachyos-bore-headers",
    "linux-cachyos-hardened",
    "linux-cachyos-hardened-headers",
    "linux-cachyos-eac",
    "linux-cachyos-eac-headers",
    "linux-cachyos-nvidia-open",
    "linux-cachyos-lts-nvidia-open",
    "linux-cachyos-bore-nvidia-open",
    "linux-cachyos-eac-nvidia-open",
    "cachyos-keyring",
    "cachyos-mirrorlist",
    "cachyos-eac-signing-key",
    "systemd-boot-cachyos-signed",
}
if set(levels.get("level1", {}).get("allowlist", [])) != expected_l1_allowlist:
    errors.append(
        "cachyos-policy.toml[level1]: allowlist drifted from canonical catalogue "
        f"(got {sorted(levels.get('level1', {}).get('allowlist', []))})"
    )
for lvl in ("level1", "level2", "level3"):
    if lvl not in levels:
        errors.append(f"cachyos-policy.toml missing {lvl}")
        continue
    if levels[lvl].get("default_enabled") is not False:
        errors.append(f"cachyos-policy.toml[{lvl}]: default_enabled must be false")
    tmpl = root / "system/pacman" / levels[lvl]["template"]
    if not tmpl.is_file():
        errors.append(f"missing pacman template: {tmpl}")
        continue
    ttext = tmpl.read_text()
    if "SigLevel = Required DatabaseOptional" not in ttext:
        errors.append(f"{tmpl}: missing SigLevel = Required DatabaseOptional")
    for bad in ("TrustAll", "SigLevel = Never", "SigLevel = Optional"):
        if bad in ttext:
            errors.append(f"{tmpl}: forbidden SigLevel directive {bad!r}")

# Arch libalpm pacman hooks: INI with [Trigger] and [Action] sections
for hook_name in ("uv-tools-reinstall.hook", "pipx-reinstall.hook"):
    hook_path = root / "system/pacman/hooks" / hook_name
    if not hook_path.is_file():
        errors.append(f"missing pacman hook: {hook_path}")
        continue
    try:
        cp = configparser.ConfigParser(strict=False, interpolation=None)
        cp.optionxform = str
        cp.read_string(hook_path.read_text())
        for sec in ("Trigger", "Action"):
            if sec not in cp:
                errors.append(f"{hook_path}: missing [{sec}] section")
        if cp.get("Action", "When", fallback="") != "PostTransaction":
            errors.append(f"{hook_path}: Action.When must be PostTransaction")
        if not cp.get("Action", "Exec", fallback="").strip():
            errors.append(f"{hook_path}: Action.Exec is empty")
    except Exception as e:
        errors.append(f"{hook_path}: {e}")

wp_studio = root / "desktop/wireplumber/wireplumber.conf.d/52-hornero-studio-nosuspend.conf"
wp_text = wp_studio.read_text()
for needle in ("monitor.alsa.rules", "~alsa_output.*", "~alsa_input.*", "session.suspend-timeout-seconds = 0"):
    if needle not in wp_text:
        errors.append(f"{wp_studio}: missing {needle}")

for e in errors:
    print("VALIDATE-FAIL: workstation/studio:", e, file=sys.stderr)
sys.exit(1 if errors else 0)
PY
then
  pass "Workstation sysctl, systemd preset, slices, SCX, CachyOS pacman templates, and Studio ALSA"
else
  fail "Workstation sysctl, systemd preset, slices, SCX, CachyOS pacman templates, and Studio ALSA"
fi

# --- seed-user.sh missing-only Thunar/Ghostty/Witty/Yazi contract -------------------
if grep -q 'seed_file "\$SHARE/thunar/uca.xml" "\$DEST/.config/Thunar/uca.xml"' "$REPO_ROOT/scripts/seed-user.sh" \
    && grep -q 'seed_tree "\$SKEL/.config/ghostty" "\$DEST/.config/ghostty"' "$REPO_ROOT/scripts/seed-user.sh" \
    && grep -q 'seed_tree "\$SKEL/.config/witty" "\$DEST/.config/witty"' "$REPO_ROOT/scripts/seed-user.sh" \
    && grep -q 'seed_tree "\$SKEL/.config/yazi" "\$DEST/.config/yazi"' "$REPO_ROOT/scripts/seed-user.sh"; then
  pass "seed-user.sh seeds Thunar uca.xml, Ghostty, Witty, and Yazi config missing-only"
else
  fail "seed-user.sh missing Thunar uca.xml, Ghostty, Witty, or Yazi seeding"
fi

# --- hypridle inhibitor contract ---------------------------------------------
if grep -qE '^\s*ignore_dbus_inhibit\s*=\s*false\b' "$REPO_ROOT/desktop/hypr/hypridle.conf" \
    && grep -qE '^\s*ignore_systemd_inhibit\s*=\s*false\b' "$REPO_ROOT/desktop/hypr/hypridle.conf" \
    && grep -qE '^\s*ignore_wayland_inhibit\s*=\s*false\b' "$REPO_ROOT/desktop/hypr/hypridle.conf" \
    && ! grep -qE '^\s*ignore_inhibit\s*=\s*true\b' "$REPO_ROOT/desktop/hypr/hypridle.conf"; then
  pass "hypridle.conf honors Wayland, D-Bus, and systemd idle inhibitors"
else
  fail "hypridle.conf must explicitly honor Wayland, D-Bus, and systemd idle inhibitors"
fi

# --- personal-data guard ------------------------------------------------------------
if "$REPO_ROOT/scripts/guard-personal-data.sh"; then
  pass "personal-data guard"
else
  fail "personal-data guard"
fi

# --- packaged runtime deps: the shipped helpers and defaults are satisfiable ------
# signal_render.py runs on the system python at apply time; every shipped
# default names IBM Plex, so the font package is a hard dependency.
for dep in python ttf-ibm-plex; do
  if grep -Eq "^depends=\(.*'$dep'" "$REPO_ROOT/packaging/PKGBUILD"; then
    pass "PKGBUILD depends declares $dep"
  else
    fail "PKGBUILD depends lacks $dep"
  fi
done

if [[ $FAIL -ne 0 ]]; then
  echo "validate.sh: FAIL" >&2
  exit 1
fi
echo "validate.sh: ALL GREEN"
