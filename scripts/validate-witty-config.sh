#!/usr/bin/env bash
# Validate the shipped Witty config and fallback theme with Witty itself.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WITTY_BIN="${WITTY_BIN:-witty}"

if ! command -v "$WITTY_BIN" >/dev/null 2>&1; then
  echo "WITTY-CONFIG-SKIP: $WITTY_BIN is not installed" >&2
  exit 0
fi

CONFIG="$REPO_ROOT/desktop/witty/config.witty"
THEME="$REPO_ROOT/desktop/witty/themes/Hornero Dynamic"
if [[ ! -s "$CONFIG" || ! -s "$THEME" ]]; then
  echo "WITTY-CONFIG-FAIL: shipped config or fallback theme is missing" >&2
  exit 1
fi

# Keep Witty from reading or writing the operator's configuration. Point its
# XDG config lookup at the shipped tree so the config resolves Hornero Dynamic.
TEMP_HOME="$(mktemp -d)"
trap 'rm -rf "$TEMP_HOME"' EXIT
export HOME="$TEMP_HOME"
export XDG_CONFIG_HOME="$REPO_ROOT/desktop"

"$WITTY_BIN" +validate-config --config-file="$CONFIG"
echo "WITTY-CONFIG-PASS: $CONFIG"
"$WITTY_BIN" +validate-config --config-file="$THEME"
echo "WITTY-CONFIG-PASS: $THEME"

# Verify Witty's default XDG discovery reads config.witty (not config) and
# resolves theme = Hornero Dynamic into live palette keys.
"$WITTY_BIN" +validate-config
SHOW_OUT="$("$WITTY_BIN" +show-config)"
grep -Fq 'theme = Hornero Dynamic' <<<"$SHOW_OUT" || {
  echo "WITTY-CONFIG-FAIL: default XDG lookup did not resolve theme = Hornero Dynamic from config.witty" >&2
  exit 1
}
grep -Fq 'font-family = IBM Plex Mono' <<<"$SHOW_OUT" || {
  echo "WITTY-CONFIG-FAIL: default XDG lookup did not load font-family from config.witty" >&2
  exit 1
}
grep -Fq 'background = #141b24' <<<"$SHOW_OUT" || {
  echo "WITTY-CONFIG-FAIL: default XDG lookup did not resolve Hornero Dynamic background color" >&2
  exit 1
}
echo "WITTY-CONFIG-PASS: default XDG auto-discovery (config.witty + Hornero Dynamic)"
