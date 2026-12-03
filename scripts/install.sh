#!/usr/bin/env bash
# 把 dist/ 里的 .cape 装进 Mousecape 的主题库。
#
# 只做两件事：复制文件、打印后续步骤。不替换系统文件、不改动光标注册表。
# 卸载用 scripts/uninstall.sh。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CAPE="$ROOT/dist/Naiwa-macOS.cape"
LIB_DIR="$HOME/Library/Application Support/Mousecape/capes"

die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || die "这个主题只能在 macOS 上安装（当前系统：$(uname -s)）。"
[ -f "$CAPE" ] || die "找不到 $CAPE，请先运行 make build。"

# Mousecape 以 <Identifier>.cape 作为文件名加载主题，复制时必须改名。
IDENTIFIER="$(/usr/libexec/PlistBuddy -c 'Print :Identifier' "$CAPE" 2>/dev/null || true)"
[ -n "${IDENTIFIER:-}" ] || die "无法从 .cape 读取 Identifier。"

mkdir -p "$LIB_DIR"
cp -f "$CAPE" "$LIB_DIR/$IDENTIFIER.cape"
printf '\033[32m✓\033[0m 已安装到 %s\n' "$LIB_DIR/$IDENTIFIER.cape"

if [ -d "/Applications/Mousecape.app" ] || [ -d "$HOME/Applications/Mousecape.app" ]; then
  printf '\n下一步：打开 Mousecape → 左侧选中「奶蛙 Naiwa」→ 点 Apply 应用。\n'
  if [ "${1:-}" = "--open" ]; then
    open -a Mousecape
  fi
else
  cat <<'EOF'

⚠️  没有检测到 Mousecape。这个主题需要一个能把光标写进系统的宿主程序：

    1. 从 https://github.com/alexzielenski/Mousecape/releases 下载 Mousecape
    2. 拖进「应用程序」并首次打开（系统可能提示未验证，需在
       「系统设置 → 隐私与安全性」里放行）
    3. 重新运行本脚本，或直接把 dist/Naiwa-macOS.cape 拖进 Mousecape 窗口

    .cape 已就位，装好 Mousecape 后会自动出现在它的主题列表里。
EOF
fi
