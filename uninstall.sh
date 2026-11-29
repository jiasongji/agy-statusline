#!/bin/bash
# 卸载自定义状态栏，恢复 agy 默认状态栏 / Remove the custom status line and restore the default
set -euo pipefail
CONF_DIR="${AGY_CONFIG_DIR:-$HOME/.gemini/antigravity-cli}"
SETTINGS="$CONF_DIR/settings.json"
command -v jq >/dev/null || { echo "需要 jq / jq is required"; exit 1; }
if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.bak-$(date +%Y%m%d%H%M%S)"
  tmp="$(mktemp)"; jq 'del(.statusLine)' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS" && chmod 600 "$SETTINGS"
fi
rm -f "$CONF_DIR/statusline/statusline.sh"
rmdir "$CONF_DIR/statusline" 2>/dev/null || true
rm -rf "${TMPDIR:-/tmp}/agy-statusline"
echo "✓ 已卸载 Uninstalled. 重新打开 agy 生效 / Restart agy."
