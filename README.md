# 奶蛙 macOS 光标主题 · Naiwa Cursors for macOS

把 [65636/naiwa-cursor](https://github.com/65636/naiwa-cursor)（Windows 的 17 状态奶蛙指针）转成
macOS 能用的 [Mousecape](https://github.com/alexzielenski/Mousecape) 主题：解包 `.cur`、按 1024 px
母版重采样、换算热点、生成 `.cape`，并附带构建、校验、安装脚本。

![预览](assets/preview.png)

## 为什么需要转换

上游是 Windows 专用素材：

- `.cur` 文件只能被 Windows 的 `SystemParametersInfo` / 注册表 `HKCU\Control Panel\Cursors` 识别；
- macOS 没有“光标主题”这个系统设置项，能换光标的只有 Mousecape 这类接管 `CGSRegisterCursorWithImages` 的工具；
- Mousecape 只吃自己的 `.cape`（一份 plist，内含每个光标标识符的 PNG 数据与热点），不认 `.cur`。

所以本仓库做的就是这条链路的中间层：**`.cur` / 母版 PNG → `.cape`**。

## 快速开始

需要 macOS 10.13+；构建需要 Python 3.9+ 与 Pillow。

```bash
git clone <你的仓库地址> naiwa-cursor-macos
cd naiwa-cursor-macos
python3 -m pip install pillow      # 仅构建需要
make build                         # 生成 dist/Naiwa-macOS.cape 与 assets/
```

装进系统：

1. 安装 [Mousecape](https://github.com/alexzielenski/Mousecape/releases)（拖进「应用程序」并首次打开，
   按提示在「系统设置 → 隐私与安全性」放行）。
2. `make install`，或直接把 `dist/Naiwa-macOS.cape` 拖进 Mousecape 窗口。
3. 在 Mousecape 左侧选中 **奶蛙 Naiwa**，点 **Apply**。
4. 想换回来：Mousecape 菜单 **Cape → Restore System Cursors**。

> 也可以在 Finder 里双击 `scripts/安装奶蛙光标.command`：它会复制主题并唤起 Mousecape。

## 这份主题包含什么

| 项 | 值 |
| --- | --- |
| 画布 | 32 × 32 pt（与 Windows 版 32 px 视觉一致） |
| 位图 | `@1x` / `@2x` / `@3x` → 32 / 64 / 96 px，Retina 不虚 |
| 映射指针 | 17 个状态中 **15 个**（`location_select`、`person_select` 在 macOS 无对应角色，素材仍导出） |
| 热点 | 取自 `.cur` 最大尺寸项，按画布等比换算并取整 |
| 静态 / 动画 | 全静态（Mac 的 Wait / Busy 原生是动画，这里以静态图替代） |

尺寸与热点可以改：直接编辑 `theme.json` 的 `canvas`（如 `24`）或 `scales`，再 `make build` 即可。

**发布到你自己的仓库前，请先改 `theme.json` 顶部的两行**：把 `author` 换成你的名字或 ID，
把 `identifier` 换成你自己的反向域名（如 `com.yourname.naiwa-cursors`）。
`identifier` 同时决定 Mousecape 里的主题文件名，改完重新 `make build`。

## 状态映射表

macOS 的光标名分两类：`com.apple.coregraphics.*`（有语义名）和 `com.apple.cursor.NN`（系统内序号）。
序号表来自 Mousecape 源码 `MCDefs.m`，本仓库用 `tools/probe_cursors.c` 在你自己的机器上复核过。

| 序号 | 上游 `.cur` | 中文状态 | macOS 标识符 | 说明 |
| --- | --- | --- | --- | --- |
| 1 | `normal_select.cur` | 正常选择 | `com.apple.coregraphics.Arrow` | 默认箭头 |
| 2 | `text_select.cur` | 文本选择 | `com.apple.coregraphics.IBeam` | 文本光标，热点居中 |
| 3 | `link_select.cur` | 链接选择 | `com.apple.cursor.13` | Pointing 手形指针 |
| 4 | `working_in_background.cur` | 后台运行 | `com.apple.cursor.4` | 箭头 + 转圈（原生 15 帧动画） |
| 5 | `vertical_resize.cur` | 垂直调整 | `com.apple.cursor.23` | Resize N-S |
| 6 | `horizontal_resize.cur` | 水平调整 | `com.apple.cursor.19` | Resize W-E |
| 7 | `diagonal_resize_nwse.cur` | 斜向调整 1 | `com.apple.cursor.34` | Window NW-SE |
| 8 | `diagonal_resize_nesw.cur` | 斜向调整 2 | `com.apple.cursor.30` | Window NE-SW |
| 9 | `move.cur` | 移动 | `com.apple.coregraphics.Move` | 抓手 |
| 10 | `help_select.cur` | 帮助选择 | `com.apple.cursor.40` | Help |
| 11 | `unavailable.cur` | 不可用 | `com.apple.cursor.3` | Forbidden |
| 12 | `busy.cur` | 忙碌 | `com.apple.coregraphics.Wait` | 原生是旋转风车（30 帧） |
| 13 | `alternate_select.cur` | 候选选择 | `com.apple.coregraphics.Alias` | macOS 无 UpArrow 角色，取“箭头 + 符号”的 Alias |
| 14 | `precision_select.cur` | 精确选择 | `com.apple.cursor.7` | Crosshair，**按需注册**，见下方说明 |
| 15 | `handwriting.cur` | 手写 | `com.apple.coregraphics.IBeamXOR` | macOS 无钢笔指针，挂在反色文本光标上 |
| 16 | `location_select.cur` | 位置选择 | —（未映射） | macOS 无“图钉”指针 |
| 17 | `person_select.cur` | 个人选择 | —（未映射） | macOS 无“人物”指针 |

想重新分配，直接改 `theme.json` 里对应条目的 `macos` 字段：填标识符字符串即可生效，
填 `null` 表示只导出素材不安装；写数组（如 `["com.apple.cursor.2", "com.apple.cursor.13"]`）
可以把同一张图写进多个槽位。

## 自检

```bash
make verify      # 1) 校验 .cape 结构  2) 核对标识符在本机是否存在
make probe       # 额外导出本机全部光标 PNG 到 build/live/，可人工比对
```

`verify` 会按 Mousecape 解析器（`MCCursor.m` 的 `_readFromDictionary:ofVersion:`）的规则检查：
七个必需键是否齐全、`pixelsWide / PointsWide` 得到的倍率是否为整数、位图高度是否等于
`PointsHigh × FrameCount × scale`、热点是否落在画布内。

## 已知限制

- **macOS 没有原生光标主题**。换光标依赖 Mousecape；它会往系统里装一个特权 helper
  （需要你输入密码），并在系统更新后偶尔失效，重装 Mousecape 即可。
- **`com.apple.cursor.7`（十字准星）默认不注册**。系统会在某个应用第一次用到它时惰性注册，
  Mousecape 的 `mousecloak` 带 listen 守护会补上；若某些截图/取色软件仍显示系统准星，
  多半是被该应用自绘光标覆盖。
- **序号会随 macOS 版本漂移**。本仓库在 macOS 26/27 上核对过；换系统后先跑 `make verify`。
  `com.apple.cursor.14 / .15 / .16`（计数指针）在这些版本上已不存在。
- **全静态**。忙碌/等待类指针不会转动；上游素材本身也是静态图。
- 少数 App（游戏、Electron、部分设计软件）自绘光标，不受主题影响。

## 目录结构

```
.
├── theme.json                  # 唯一配置：画布、倍率、17 个状态的映射
├── source/
│   ├── masters/*.png           # 上游 1024×1024 母版（构建输入）
│   ├── cur/*.cur               # 上游 .cur，用于核对热点
│   └── manifest.json           # 上游状态表
├── tools/
│   ├── cur_decode.py           # .cur 解析（BMP + AND mask 解码）
│   ├── build_theme.py          # 构建 .cape / PNG / 预览图
│   ├── validate_cape.py        # 结构自检
│   ├── verify_mapping.py       # 标识符本机核对
│   └── probe_cursors.c         # SkyLight 光标枚举（只读）
├── assets/                     # 生成的位图与预览图
├── dist/Naiwa-macOS.cape       # 可直接拖进 Mousecape 的主题包
└── scripts/                    # 安装 / 卸载 / 双击安装入口
```

## 致谢与授权

- 原始美术与 Windows 实现：[@65636](https://github.com/65636) 的 [naiwa-cursor](https://github.com/65636/naiwa-cursor)。
  上游仓库目前**没有 LICENSE 文件**，按默认版权规则素材仍归作者所有，公开分发前请先征得同意，
  或只公开代码、把 `source/masters` 与 `source/cur` 换成用户自行下载的步骤。详见 [NOTICE.md](NOTICE.md)。
- macOS 侧的光标注入由 [Mousecape](https://github.com/alexzielenski/Mousecape)（BSD-2-Clause）提供；
  `.cape` 格式与光标标识符表参考其源码 `MCDefs.m` / `MCCursor.m`。
- 本仓库的脚本与工具以 MIT 许可发布（见 [LICENSE](LICENSE)），不覆盖上游美术素材。
