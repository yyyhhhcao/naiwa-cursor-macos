# 奶蛙 macOS 光标主题 —— 构建与安装

PYTHON ?= python3
CAPE   := dist/Naiwa-macOS.cape
LABEL  := com.github.naiwa-cursor-macos.agent

.PHONY: try help build verify check install uninstall verify-native probe install-mousecape uninstall-mousecape clean

help: ## 显示可用命令
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk -F':.*?## ' '{printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

build: ## 由母版生成 PNG、.cape 与预览图
	$(PYTHON) tools/build_theme.py

verify: ## 校验 .cape 结构 + 核对本机光标标识符
	$(PYTHON) tools/validate_cape.py $(CAPE)
	$(PYTHON) tools/verify_mapping.py

check: build verify ## 构建后立即自检（CI 可用）

install: $(CAPE) ## 原生安装：编译注入器 + 常驻 agent（推荐）
	bash scripts/install-native.sh

uninstall: ## 卸载原生安装并还原系统光标
	bash scripts/uninstall-native.sh

build/native_roles: tools/native_roles.m
	@mkdir -p build
	clang -O2 -fobjc-arc -framework AppKit -framework CoreGraphics $< -o $@

verify-native: build/native_roles ## 按素材比对 AppKit 实际返回的图像和热点
	./build/native_roles verify "$(CURDIR)"

try: build/native_roles ## 打开原生光标试用窗口
	./build/native_roles try "$(CURDIR)"

probe: ## 导出本机全部光标图像，便于人工核对映射
	$(PYTHON) tools/verify_mapping.py
	./build/probe_cursors build/live

install-mousecape: $(CAPE) ## 旧路线：复制 .cape 到 Mousecape 主题库
	bash scripts/install.sh --open

uninstall-mousecape: ## 旧路线：从 Mousecape 主题库移除
	bash scripts/uninstall.sh

clean: ## 清理构建产物（保留 dist 与 assets）
	rm -rf build

.PHONY: dmg
dmg: ## 打包 macOS 通用应用与下载镜像
	bash scripts/build-dmg.sh
