# 奶蛙 macOS 光标主题 · Naiwa Cursors for macOS

把 [65636/naiwa-cursor](https://github.com/65636/naiwa-cursor)（Windows 的 17 状态奶蛙指针）转成
macOS 能用的 [Mousecape](https://github.com/alexzielenski/Mousecape) 主题：解包 `.cur`、按 1024 px
母版重采样、换算热点、生成 `.cape`，并附带构建、校验、安装脚本。

**[下载 Mac 安装包（DMG，v1.0.0）](https://github.com/yyyhhhcao/naiwa-cursor-macos/releases/download/v1.0.0/Naiwa-Cursors-1.0.0-universal.dmg)** · [观看 19 秒全屏教程（普通话男声、中文字幕）](https://yyyhhhcao.github.io/naiwa-cursor-macos/tutorial.mp4?v=5a214e16) · macOS 15 或更新版本 · Apple Silicon / Intel

1. 打开 DMG，把「奶蛙光标」拖到「应用程序」，然后从「应用程序」打开。
2. 点击「启用主题」。首次使用会从本仓库的固定版本下载约 1.2 MB 的 macOS 主题并校验 SHA-256。DMG 只含程序、映射和授权说明。缓存成功后可离线启用，关闭应用、弹出 DMG 后仍然生效。
3. 点击「试用 17 款」，把鼠标移到各个名称上。要卸载，先点「停用并还原」，再将应用移到废纸篓。

v1.0.0 使用本地 ad-hoc 签名，未通过 Apple 公证。若首次打开被系统拦截，请先核对下载来源，按 [Apple 的首次打开说明](https://support.apple.com/zh-cn/102445) 操作。Release 同时提供镜像的 SHA-256 校验文件。

![预览](assets/preview.png)

## 为什么需要转换

上游是 Windows 专用素材：

- `.cur` 文件只能被 Windows 的 `SystemParametersInfo` / 注册表 `HKCU\Control Panel\Cursors` 识别；
- macOS 没有“光标主题”这个系统设置项，能换光标的只有 Mousecape 这类接管 `CGSRegisterCursorWithImages` 的工具；
- Mousecape 只吃自己的 `.cape`（一份 plist，内含每个光标标识符的 PNG 数据与热点），不认 `.cur`。

所以本仓库做的就是这条链路的中间层：**`.cur` / 母版 PNG → `.cape`**。

## 从源码使用

维护者可在配有 macOS 15+ SDK 和 Swift 编译器的 Mac 上运行 `make dmg`，产物位于 `dist/`。如有 Developer ID Application 证书，构建时可设置 `SIGN_IDENTITY` 选择签名身份；公证需另行完成。

### 路线 A · 当前用户直接安装

在 Mac 的图形登录会话运行。需要 Xcode 命令行工具。仓库已附带构建好的主题，安装和原生验证都可以直接运行。

```bash
git clone https://github.com/yyyhhhcao/naiwa-cursor-macos.git
cd naiwa-cursor-macos
make install
make verify-native
make try
```

试用窗口里每格调用一个标准 AppKit 光标。将鼠标移到名称或说明上就能逐款试用。Finder 中也可双击 `scripts/试用奶蛙光标.command`。窗口关闭后，其他应用继续使用已安装的主题。

安装器会备份光标，并写入用户级 LaunchAgent，登录时自动应用。请保留仓库所在目录。卸载运行 `make uninstall`。修改素材后重新构建需要 Python 3.9+ 和 Pillow。

### 路线 B · Mousecape（Intel Mac 或已装 Rosetta 时）

1. 安装 [Mousecape](https://github.com/alexzielenski/Mousecape/releases)（拖进「应用程序」并首次打开，
   按提示在「系统设置 → 隐私与安全性」放行）。
2. `make install-mousecape`，或直接把 `dist/Naiwa-macOS.cape` 拖进 Mousecape 窗口。
3. 在 Mousecape 左侧选中 **奶蛙 Naiwa**，点 **Apply**。
4. 想换回来：Mousecape 菜单 **Cape → Restore System Cursors**。

> 注意：Mousecape 最后一版是 2020 年的 x86_64 构建。**没有 Rosetta 2 的 Apple Silicon 机器
> 上它根本无法运行**（`arch -x86_64` 会报 `Bad CPU type in executable`），这条路走不通。

## 这份主题包含什么

| 项 | 值 |
| --- | --- |
| 画布 | 32 × 32 pt（与 Windows 版 32 px 视觉一致） |
| 位图 | `@1x` / `@2x` / `@3x` → 32 / 64 / 96 px，Retina 不虚 |
| 映射指针 | **17 / 17 全部映射**（`location_select`、`person_select` 借用两个手形槽位） |
| 热点 | 取自 `.cur` 最大尺寸项，按画布等比换算并取整 |
| 静态 / 动画 | 全静态（Mac 的 Wait / Busy 原生是动画，这里以静态图替代） |
| 本机验证 | macOS 27.2.1 / arm64，当前用户，**17/17** 款与 AppKit 返回的图像和热点一致 |

尺寸与热点可以改：直接编辑 `theme.json` 的 `canvas`（如 `24`）或 `scales`，再 `make build` 即可。

**发布到你自己的仓库前，请先改 `theme.json` 顶部的两行**：把 `author` 换成你的名字或 ID，
把 `identifier` 换成你自己的反向域名（如 `com.yourname.naiwa-cursors`）。
`identifier` 同时决定 Mousecape 里的主题文件名，改完重新 `make build`。

## 状态映射表

每款奶蛙都有一个可直接试用的原生角色。下表中的操作取决于应用是否使用该系统角色。为了让少见的图案也能在日常操作中触发，后台运行、帮助、忙碌等素材同时用于复制拖放、放大和缩小。

| 奶蛙素材 | 哪里可以看到 | 本机验证的 AppKit 角色 |
| --- | --- | --- |
| 正常选择 | 普通界面箭头 | `arrowCursor` |
| 文本选择 | 横排文本 | `IBeamCursor` |
| 链接选择 | 链接 | `pointingHandCursor` |
| 后台运行 | 复制拖放（如 Finder 中按住 Option 拖动文件） | `dragCopyCursor` |
| 垂直调整 | 上下分隔线及窗口上下边缘 | `resizeUpDownCursor` |
| 水平调整 | 左右分隔线及窗口左右边缘 | `resizeLeftRightCursor` |
| 斜向调整 1 | 窗口左上角或右下角 | `frameTopLeft` |
| 斜向调整 2 | 窗口右上角或左下角 | `frameTopRight` |
| 移动 | 拖出可移除的工具栏项目 | `disappearingItemCursor` |
| 帮助选择 | 放大工具 | `zoomInCursor` |
| 不可用 | 禁止放置的区域 | `operationNotAllowedCursor` |
| 忙碌 | 缩小工具 | `zoomOutCursor` |
| 候选选择 | 创建链接或替身的拖放操作 | `dragLinkCursor` |
| 精确选择 | 十字准星 | `crosshairCursor` |
| 手写 | 竖排文本 | `IBeamCursorForVerticalLayout` |
| 位置选择 | 抓紧并拖动画布 | `closedHandCursor` |
| 个人选择 | 可抓取的画布 | `openHandCursor` |

两个 `frameTop…` 项分别使用 AppKit 的左上、右上双向窗口缩放角色。主题保留旧映射，并补充窗口四边及四角的单向槽位。17 款素材共覆盖 40 个标识符，完整分配见 [槽位表](docs/SLOTS.md)。

### 默认箭头与文本光标

原配置只写入 `Arrow` 和 `IBeam`。在本机补上 `com.apple.coregraphics.ArrowS` 和 `com.apple.coregraphics.IBeamS` 后，新的 AppKit 进程以普通用户身份读到了奶蛙箭头与文本光标。兼容别名也见 [macOS 26 Mousecape alias fix](https://github.com/Lancelaut/mousecape-macos26-cursor-alias-fix)。

## 自定义与排查流程

改映射、加指针、换画布都走同一条链路：

```bash
make probe        # ① 导出本机可读槽位的 PNG 与尺寸 → build/live/
$EDITOR theme.json # ② 改 macos 字段：字符串 / null / 数组均可
make build        # ③ 重建 .cape、@1x@2x@3x 位图与预览图
launchctl kickstart -k "gui/$UID/com.github.naiwa-cursor-macos.agent"   # ④ 重载常驻 agent
make verify-native # ⑤ 在新 AppKit 进程中比对各款素材
```

`build/live/` 里是每个槽位在当前系统上的**真实图像**，命名就是标识符——图钉槽位漂移、
某个 `.cursor.NN` 换了含义时，看图就能认出来，不必猜。完整槽位表见 [docs/SLOTS.md](docs/SLOTS.md)。

## 自检

```bash
make verify         # 1) 校验 .cape 结构  2) 核对标识符在本机是否存在
make verify-native  # 逐款比较 AppKit 的位图、逻辑尺寸与热点
make probe          # 导出本机全部光标 PNG 到 build/live/，可人工比对
```

`verify` 会按 Mousecape 解析器（`MCCursor.m` 的 `_readFromDictionary:ofVersion:`）的规则检查：
七个必需键是否齐全、`pixelsWide / PointsWide` 得到的倍率是否为整数、位图高度是否等于
`PointsHigh × FrameCount × scale`、热点是否落在画布内。

## 已知限制

- **macOS 没有原生光标主题**，只能靠私有 API 往会话里注册光标。本仓库走原生注入，
  不依赖 Mousecape，也不需要 root；代价是要常驻一个用户级 agent。
- 应用可能缓存先前取得的光标。如果试用窗口已显示奶蛙，某个已打开的应用仍显示旧图，可退出并重新打开该应用。
- 原生试用和验证工具建议在 macOS 15+ 使用。较早系统缺少部分 AppKit 角色，验证会逐款报告。验证通过的门槛是 15 款独立素材，每个槽位别名只计入所属素材一次。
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
│   ├── verify_native.py        # 原生角色自检入口
│   ├── native_roles.m          # AppKit 图像核对与悬停试用
│   ├── probe_cursors.c         # SkyLight 光标枚举（只读）
│   └── apply_cursors.c         # 原生注入器（dump / restore / apply / serve）
├── docs/
│   ├── CAPE-FORMAT.md          # .cape 格式与实测结论
│   └── SLOTS.md                # 本机光标槽位与映射
├── assets/                     # 生成的位图与预览图
├── dist/Naiwa-macOS.cape       # 可直接拖进 Mousecape 的主题包
└── scripts/                    # 原生安装 / 卸载、Mousecape 安装、双击入口
```

## 致谢与授权

- 原始美术与 Windows 实现：[@65636](https://github.com/65636) 的 [naiwa-cursor](https://github.com/65636/naiwa-cursor)。
  上游仓库目前**没有 LICENSE 文件**，按默认版权规则素材仍归作者所有，公开分发前请先征得同意，
  或只公开代码、把 `source/masters` 与 `source/cur` 换成用户自行下载的步骤。详见 [NOTICE.md](NOTICE.md)。
- `.cape` 格式与光标标识符表参考 [Mousecape](https://github.com/alexzielenski/Mousecape)
  （BSD-2-Clause）的 `MCDefs.m` / `MCCursor.m` / `restore.m`；`tools/apply_cursors.c` 是本仓库
  自行实现的注入器，不含其代码，只调用同一条公开可枚举的系统私有 API。
- 本仓库的脚本与工具以 MIT 许可发布（见 [LICENSE](LICENSE)），不覆盖上游美术素材。
