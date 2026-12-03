#!/usr/bin/env bash
# 从 Mousecape 主题库里移除本主题。
#
# 注意：移除的是主题文件，不会自动把光标恢复成系统默认。
# 恢复方法：打开 Mousecape → 菜单 Cape → Restore System Cursors。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CAPE="$ROOT/dist/Naiwa-macOS.cape"
LIB_DIR="$HOME/Library/Application Support/Mousecape/capes"

IDENTIFIER="$(/usr/libexec/PlistBuddy -c 'Print :Identifier' "$CAPE" 2>/dev/null || true)"
TARGET="$LIB_DIR/${IDENTIFIER:-com.github.naiwa-cursor-macos}.cape"

if [ -f "$TARGET" ]; then
  rm -f "$TARGET"
  printf '\033[32m✓\033[0m 已删除 %s\n' "$TARGET"
else
  printf '主题不在主题库里：%s\n' "$TARGET"
fi

printf '\n别忘了在 Mousecape 里执行 Cape → Restore System Cursors，把光标换回系统默认。\n'
