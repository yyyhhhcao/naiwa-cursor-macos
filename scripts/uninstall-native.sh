#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN=${1:-"$ROOT/build/apply_cursors"}
LABEL=com.github.naiwa-cursor-macos.agent
SUPPORT="$HOME/Library/Application Support/NaiwaCursors"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
[[ -d "$SUPPORT" ]] || { echo "主题尚未安装。"; exit 0; }
/usr/bin/shlock -p "$$" -f "$SUPPORT/operation.lock" || { echo "另一个光标操作正在运行。" >&2; exit 1; }
trap 'rm -f "$SUPPORT/operation.lock"' EXIT

if launchctl print "gui/$UID/$LABEL" >/dev/null 2>&1; then
  launchctl bootout "gui/$UID/$LABEL"
elif [[ ! -f "$PLIST" ]]; then
  echo "主题已停用。"
  exit 0
fi
if [[ -x "$BIN" && -s "$SUPPORT/backup-original/metadata.tsv" ]]; then
  "$BIN" restore "$SUPPORT/backup-original"
fi
rm -f "$PLIST"
echo "已停用奶蛙光标，注销可恢复系统默认显示。"
