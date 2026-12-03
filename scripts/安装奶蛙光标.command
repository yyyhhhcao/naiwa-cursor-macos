#!/usr/bin/env bash
# 双击运行的安装入口（Finder 里双击即可，等价于 scripts/install.sh --open）。
# .command 后缀是 macOS 让终端执行脚本的约定；不需要桌面快捷方式时也可以直接 make install。
cd "$(dirname "$0")" || exit 1
bash ./install.sh --open
printf '\n按回车关闭窗口…'
read -r _
