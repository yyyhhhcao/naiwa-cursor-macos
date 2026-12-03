#!/usr/bin/env bash
# 原生安装：编译注入器 → 备份当前光标 → 装一个 LaunchAgent 常驻注册主题。
#
# 为什么需要常驻进程：CGSRegisterCursorWithImages 的注册属于调用它的“连接”，
# 进程一退出注册就失效。Mousecape 的做法也是留一个 mousecloak 守护进程，
# 这里用用户级 LaunchAgent（不需要 root、不需要装第三方 App）。
#
# 卸载：scripts/uninstall-native.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$ROOT/build/apply_cursors"
CAPE="$ROOT/dist/Naiwa-macOS.cape"
LABEL="com.github.naiwa-cursor-macos.agent"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SUPPORT="$HOME/Library/Application Support/NaiwaCursors"

die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
say() { printf '\033[32m✓\033[0m %s\n' "$*"; }

[ "$(uname -s)" = "Darwin" ] || die "只在 macOS 上可用。"
[ -f "$CAPE" ] || die "找不到 $CAPE，请先运行 make build。"
command -v clang >/dev/null || die "需要 Xcode 命令行工具（clang）。"

# 1. 编译注入器
mkdir -p "$ROOT/build"
clang -O2 -o "$BIN" "$ROOT/tools/apply_cursors.c" \
  -F/System/Library/PrivateFrameworks -framework SkyLight \
  -framework CoreFoundation -framework CoreGraphics -framework ImageIO
say "注入器已编译：$BIN"

# 2. 备份当前光标（只在第一次安装时备份，避免把主题自己的光标当成原件）
if [ ! -f "$SUPPORT/backup-original/metadata.tsv" ]; then
  mkdir -p "$SUPPORT"
  "$BIN" dump "$SUPPORT/backup-original" >/dev/null
  say "已备份系统原始光标 → $SUPPORT/backup-original"
else
  "$BIN" backup-aliases "$SUPPORT/backup-original"
  say "保留已有备份：$SUPPORT/backup-original"
fi

# 3. 写 LaunchAgent
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<PLIST_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$BIN</string>
    <string>serve</string>
    <string>$CAPE</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$SUPPORT/agent.log</string>
  <key>StandardErrorPath</key><string>$SUPPORT/agent.log</string>
</dict>
</plist>
PLIST_EOF
say "已写入 $PLIST"

# 4. 加载并启动
launchctl bootout "gui/$UID/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$UID" "$PLIST"
sleep 2

if launchctl print "gui/$UID/$LABEL" | grep -E "^[[:space:]]*state = running$" >/dev/null; then
  say "常驻 agent 已启动，登录后自动生效"
else
  die "agent 启动失败，查看 $SUPPORT/agent.log"
fi

cat <<EOF

下一步自检：
  make verify-native      # 逐款核对 AppKit 光标的图像和热点
  bash scripts/uninstall-native.sh   # 一键还原系统光标
EOF
