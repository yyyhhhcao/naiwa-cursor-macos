#!/usr/bin/env bash
# 卸载原生安装：停掉常驻 agent、从备份还原系统光标、清理 LaunchAgent。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$ROOT/build/apply_cursors"
LABEL="com.github.naiwa-cursor-macos.agent"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SUPPORT="$HOME/Library/Application Support/NaiwaCursors"

say() { printf '\033[32m✓\033[0m %s\n' "$*"; }

launchctl bootout "gui/$UID/$LABEL" 2>/dev/null && say "已停止常驻 agent" || echo "agent 未在运行"
[ -f "$PLIST" ] && rm -f "$PLIST" && say "已删除 $PLIST"

if [ -f "$BIN" ] && [ -f "$SUPPORT/backup-original/metadata.tsv" ]; then
  "$BIN" restore "$SUPPORT/backup-original" >/dev/null
  say "已从备份还原系统光标（注销后彻底复位）"
else
  echo "没有备份可还原：注销或重启即可恢复系统光标。"
fi
