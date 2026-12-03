#!/usr/bin/env bash
# 源码安装现场编译。DMG 提供已编译的 helper 和已校验的缓存主题。
set -euo pipefail
umask 077
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LABEL=com.github.naiwa-cursor-macos.agent
DOMAIN="gui/$UID"
SUPPORT="$HOME/Library/Application Support/NaiwaCursors"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
die() { echo "$*" >&2; exit 1; }

mkdir -p "$SUPPORT" "$HOME/Library/LaunchAgents"
/usr/bin/shlock -p "$$" -f "$SUPPORT/operation.lock" || die "另一个光标操作正在运行。"
stage=$(mktemp -d "$SUPPORT/.install.XXXXXX")
trap 'rm -rf "$stage"; rm -f "$SUPPORT/operation.lock"' EXIT

if [[ ${1:-} == --bundled ]]; then
  [[ $# == 3 && -x "$2" && -s "$3" ]] || die "应用组件或主题文件不完整。"
  CAPE=$3
  # Keep the agent alive after ejecting the DMG, relocating the GUI or updating it.
  hash=$(/usr/bin/shasum -a 256 "$2" | cut -d' ' -f1)
  mkdir -p "$SUPPORT/bin"
  BIN="$SUPPORT/bin/apply_cursors-$hash"
  /usr/bin/install -m 700 "$2" "$stage/helper"
  mv -f "$stage/helper" "$BIN"
else
  BIN="$ROOT/build/apply_cursors"
  CAPE="$ROOT/dist/Naiwa-macOS.cape"
  [[ -s "$CAPE" ]] || die "找不到主题，请先运行 make build。"
  mkdir -p "$ROOT/build"
  clang -O2 -o "$BIN" "$ROOT/tools/apply_cursors.c" \
    -framework CoreFoundation -framework CoreGraphics -framework ImageIO
fi

backup="$SUPPORT/backup-original"
if [[ -s "$backup/metadata.tsv" ]]; then
  "$BIN" backup-aliases "$backup"
elif [[ ! -e "$backup" ]]; then
  "$BIN" dump "$stage/backup" >/dev/null
  mv "$stage/backup" "$backup"
else
  die "现有备份不完整，请检查 $backup。"
fi

next="$stage/agent.plist"
plutil -create xml1 "$next"
plutil -insert Label -string "$LABEL" "$next"
plutil -insert ProgramArguments -array "$next"
plutil -insert ProgramArguments.0 -string "$BIN" "$next"
plutil -insert ProgramArguments.1 -string serve "$next"
plutil -insert ProgramArguments.2 -string "$CAPE" "$next"
plutil -insert RunAtLoad -bool YES "$next"
plutil -insert KeepAlive -dictionary "$next"
plutil -insert KeepAlive.SuccessfulExit -bool NO "$next"
plutil -insert ProcessType -string Background "$next"
plutil -insert StandardOutPath -string "$SUPPORT/agent.log" "$next"
plutil -insert StandardErrorPath -string "$SUPPORT/agent.log" "$next"

[[ ! -f "$PLIST" ]] || cp "$PLIST" "$stage/previous.plist"
loaded=false
if launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; then
  loaded=true
  launchctl bootout "$DOMAIN/$LABEL"
fi
if mv -f "$next" "$PLIST" && launchctl bootstrap "$DOMAIN" "$PLIST"; then
  sleep 2
  if launchctl print "$DOMAIN/$LABEL" | grep -E '^[[:space:]]*state = running$' >/dev/null; then
    echo "已启用奶蛙光标，登录时自动应用。"
    exit 0
  fi
fi

# Recover the previous CLI or app installation if the new agent cannot start.
launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
if [[ -f "$stage/previous.plist" ]]; then
  mv -f "$stage/previous.plist" "$PLIST"
  if $loaded; then launchctl bootstrap "$DOMAIN" "$PLIST"; fi
else
  rm -f "$PLIST"
fi
die "登录代理启动失败，请查看 $SUPPORT/agent.log。"
