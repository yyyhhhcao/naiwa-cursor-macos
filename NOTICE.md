# NOTICE · 素材来源与授权

## 上游

- 仓库：[65636/naiwa-cursor](https://github.com/65636/naiwa-cursor)（奶蛙 Windows 鼠标指针皮肤，17 种状态）
- 本仓库的 `source/masters/*.png`、`source/cur/*.cur`、`source/manifest.json` 全部来自该仓库，未作像素修改。
- 上游仓库截至本仓库创建时**没有 LICENSE / COPYING 文件**，仓库描述中也未声明许可。

## 这意味着什么

没有许可证不等于“随便用”。按《伯尔尼公约》与 GitHub 的默认规则，未声明许可的代码与美术素材
**保留所有权利**（All rights reserved）。因此：

- 把本仓库**公开发布**（尤其连同 `source/` 里的原始美术）需要上游作者授权；
- 仅在个人设备上使用、或保持仓库**私有**，不属于分发，一般没有障碍；
- 代码部分（`tools/`、`scripts/`、`Makefile`、`theme.json`）是本仓库原创，按 MIT 授权，见 LICENSE；
  但由美术素材生成的 `assets/`、`dist/*.cape` 仍属上游作品的演绎物，不在 MIT 覆盖范围内。

## 建议做法（三选一）

1. **先联系作者**：在 [上游仓库](https://github.com/65636/naiwa-cursor/issues) 开 issue 说明想做一个
   macOS 移植并请求授权，是最干净的方式。
2. **只公开代码**：把 `source/masters`、`source/cur`、`assets/`、`dist/` 从公开仓库移除，改在 README 里
   让使用者自行从上游下载素材放到 `source/`，再 `make build`。
3. **保持私有**：作为个人仓库使用，不构成对外分发。

## 第三方组件

| 组件 | 用途 | 许可 |
| --- | --- | --- |
| [Mousecape](https://github.com/alexzielenski/Mousecape) | 在 macOS 上注入光标，`mousecloak` | BSD-2-Clause |
| [Pillow](https://python-pillow.org/) | 图像缩放与 PNG 编码 | MIT-CMU |
| SkyLight 私有 API | 仅在 `probe_cursors.c` 中**只读**枚举光标 | 系统组件，不分发 |
