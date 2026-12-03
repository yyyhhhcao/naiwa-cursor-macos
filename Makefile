# 奶蛙 macOS 光标主题 —— 构建与安装

PYTHON ?= python3
CAPE   := dist/Naiwa-macOS.cape

.PHONY: help build verify check install uninstall probe clean

help: ## 显示可用命令
	@grep -E '^[a-z-]+:.*?## ' $(MAKEFILE_LIST) | awk -F':.*?## ' '{printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

build: ## 由母版生成 PNG、.cape 与预览图
	$(PYTHON) tools/build_theme.py

verify: ## 校验 .cape 结构 + 核对本机光标标识符
	$(PYTHON) tools/validate_cape.py $(CAPE)
	$(PYTHON) tools/verify_mapping.py

check: build verify ## 构建后立即自检（CI 可用）

install: $(CAPE) ## 复制主题到 Mousecape 主题库
	bash scripts/install.sh --open

uninstall: ## 从 Mousecape 主题库移除
	bash scripts/uninstall.sh

probe: ## 导出本机全部光标图像，便于人工核对映射
	$(PYTHON) tools/verify_mapping.py
	./build/probe_cursors build/live

clean: ## 清理构建产物（保留 dist 与 assets）
	rm -rf build
