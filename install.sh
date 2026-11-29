#!/bin/bash
# 安装 Antigravity CLI 自定义状态栏 / Install the custom status line for Antigravity CLI (agy)
# 用法 Usage: ./install.sh            （从本仓库安装 / from a local clone）
#            curl -fsSL https://raw.githubusercontent.com/jiasongji/agy-statusline/main/install.sh | bash
set -euo pipefail

CONF_DIR="${AGY_CONFIG_DIR:-$HOME/.gemini/antigravity-cli}"
DEST_DIR="$CONF_DIR/statusline"
DEST="$DEST_DIR/statusline.sh"
SETTINGS="$CONF_DIR/settings.json"
RAW="https://raw.githubusercontent.com/jiasongji/agy-statusline/main/statusline.sh"

command -v jq >/dev/null || { echo "需要 jq / jq is required:  brew install jq  (或 apt install jq)"; exit 1; }
command -v perl >/dev/null || { echo "需要 perl / perl is required"; exit 1; }

mkdir -p "$DEST_DIR"
src_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$src_dir" ] && [ -f "$src_dir/statusline.sh" ]; then
  cp "$src_dir/statusline.sh" "$DEST"
else
  curl -fsSL "$RAW" -o "$DEST"
fi
chmod +x "$DEST"

if [ -f "$SETTINGS" ]; then
  jq empty "$SETTINGS" 2>/dev/null || { echo "无法解析 $SETTINGS，请先修复 / cannot parse settings.json"; exit 1; }
  bak="$SETTINGS.bak-$(date +%Y%m%d%H%M%S)"
  cp "$SETTINGS" "$bak"
  echo "已备份 Backed up: $bak"
else
  echo '{}' > "$SETTINGS"
fi

tmp="$(mktemp)"
jq --arg cmd "$DEST" '.statusLine = {"type":"command","command":$cmd,"stack_with_default":true}' "$SETTINGS" > "$tmp"
mv "$tmp" "$SETTINGS"
chmod 600 "$SETTINGS"

echo "✓ 已安装 Installed: $DEST"
echo "  重新打开 agy 即可看到新状态栏 / Restart agy to see it."
echo "  关闭 Disable: /statusline off   恢复默认 Revert: ./uninstall.sh 或 /statusline delete"
