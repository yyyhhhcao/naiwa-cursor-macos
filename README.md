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

装进系统有两条路。**Apple Silicon 上推荐原生注入**，因为它不需要 Mousecape、也不依赖 Rosetta：

### 路线 A · 原生注入（推荐）

仓库自带一个 `tools/apply_cursors.c`：直接调 SkyLight 的 `CGSRegisterCursorWithImages`
把 `.cape` 里的位图注册进当前登录会话，和 Mousecape 用的是同一条系统私有 API，
但编译产物是原生 arm64。

```bash
make build          # 生成 .cape
make install        # 编译注入器 → 备份原光标 → 装用户级 LaunchAgent
make verify-native  # 读系统光标表，确认哪些真的生效了
make uninstall      # 停止 agent 并从备份还原
```

为什么要常驻一个进程：CGS 的注册属于“发起注册的那条连接”，进程退出注册就失效。
`make install` 因此装的是一个用户级 LaunchAgent（`~/Library/LaunchAgents/`），
登录后自动生效，不需要 root、不写系统目录。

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
| 实测生效 | macOS 27.2.1 / arm64 用户态 **15 / 17**（箭头与 I 形光标需 root，见下） |

尺寸与热点可以改：直接编辑 `theme.json` 的 `canvas`（如 `24`）或 `scales`，再 `make build` 即可。

**发布到你自己的仓库前，请先改 `theme.json` 顶部的两行**：把 `author` 换成你的名字或 ID，
把 `identifier` 换成你自己的反向域名（如 `com.yourname.naiwa-cursors`）。
`identifier` 同时决定 Mousecape 里的主题文件名，改完重新 `make build`。

## 状态映射表

macOS 的光标名分两类：`com.apple.coregraphics.*`（有语义名）和 `com.apple.cursor.NN`（系统内序号）。
序号表来自 Mousecape 源码 `MCDefs.m`，本仓库用 `tools/probe_cursors.c` 在你自己的机器上复核过。

| 序号 | 上游 `.cur` | 中文状态 | macOS 标识符 | 引擎 | 生效 |
| --- | --- | --- | --- | --- | --- |
| 1 | `normal_select.cur` | 正常选择 | `com.apple.coregraphics.Arrow` | 默认箭头 | ❌ 需 root |
| 2 | `text_select.cur` | 文本选择 | `com.apple.coregraphics.IBeam` | 文本光标 | ❌ 需 root |
| 3 | `link_select.cur` | 链接选择 | `com.apple.cursor.13` | 指点手形 | ✅ |
| 4 | `working_in_background.cur` | 后台运行 | `com.apple.cursor.4` | 忙碌（箭头+转圈） | ✅ |
| 5 | `vertical_resize.cur` | 垂直调整 | `com.apple.cursor.23` | 缩放 南北 | ✅ |
| 6 | `horizontal_resize.cur` | 水平调整 | `com.apple.cursor.19` | 缩放 东西 | ✅ |
| 7 | `diagonal_resize_nwse.cur` | 斜向调整 1 | `com.apple.cursor.34` | 窗口角 西北-东南 | ✅ |
| 8 | `diagonal_resize_nesw.cur` | 斜向调整 2 | `com.apple.cursor.30` | 窗口角 东北-西南 | ✅ |
| 9 | `move.cur` | 移动 | `com.apple.coregraphics.Move` | 抓手 | ✅ |
| 10 | `help_select.cur` | 帮助选择 | `com.apple.cursor.40` | 帮助 | ✅ |
| 11 | `unavailable.cur` | 不可用 | `com.apple.cursor.3` | 禁止 | ✅ |
| 12 | `busy.cur` | 忙碌 | `com.apple.coregraphics.Wait` | 等待 | ✅ |
| 13 | `alternate_select.cur` | 候选选择 | `com.apple.coregraphics.Alias` | 快捷方式（箭头+符号） | ✅ |
| 14 | `precision_select.cur` | 精确选择 | `com.apple.cursor.7` | 十字准星 | ✅ |
| 15 | `handwriting.cur` | 手写 | `com.apple.coregraphics.IBeamXOR` | 反色文本光标 | ✅ |
| 16 | `location_select.cur` | 位置选择 | `com.apple.cursor.11` | 闭合手形（借用） | ✅ |
| 17 | `person_select.cur` | 个人选择 | `com.apple.cursor.12` | 张开手形（借用） | ✅ |

第 16、17 项在 macOS 没有原生对应角色（没有“图钉”和“人物”指针），这里**借用两个手形槽位**：
上游这两张图本身就是“手 + 小物件”，放在闭合/张开手形上视觉成立，且拖拽窗口时就能看到。
完整的 43 个槽位清单见 [docs/SLOTS.md](docs/SLOTS.md)。

想重新分配，直接改 `theme.json` 里对应条目的 `macos` 字段：填标识符字符串即可生效，
填 `null` 表示只导出素材不安装；写数组（如 `["com.apple.cursor.2", "com.apple.cursor.13"]`）
可以把同一张图写进多个槽位。

## 为什么不是 17/17 立刻全部生效

三层原因，逐层收窄：

1. **素材层** — 上游 17 个 `.cur` 都在，没有缺失。
2. **槽位层** — macOS 没有“图钉”“人物”“钢笔”这三种指针。钢笔（`handwriting`）挂到反色文本
   光标 `.IBeamXOR` 上；图钉与人物最初直接跳过，所以只能 15/17。现在把它们**借用**到闭合手形
   `.11` 与张开手形 `.12`（两张图本来就是“手 + 小物件”），**映射层面已经是 17/17**。
3. **权限层（真正的卡点）** — `com.apple.coregraphics.Arrow` 与 `.IBeam` 由系统按 `CGSCursorID`
   维护。用户态调用 `CGSRegisterCursorWithImages` 会返回 `kCGErrorSuccess`，但系统继续画内置位图。
   我实测过：换尺寸、换倍率、先 `CoreCursorUnregisterAll` 再 `CoreCursorSet(0…44)` 重建内置表，
   全部无效；而**同一批调用**里 `com.apple.cursor.3` 等立刻变成 32×32。
   这两个只有 root 权限的 helper 能替换——这正是 Mousecape 要装 SMJobBless 特权 helper 的原因。
   **所以用户态的天花板是 15/17。**

### 证据链（三条路径都测过）

| 检查 | 结果 |
| --- | --- |
| `CGSCopyRegisteredCursorImages`（按名字读注册表） | `.cursor.3/4/7/11/12/13/19/23/30/34/40` 全部返回 32×32、3 档倍率 |
| `CoreCursorCopyImages`（按 **系统 CGSCursorID** 读，即绘制走的那条路） | 同上一批 ID 也全部返回 32×32，热点与我们声明的一致 |
| 箭头 / I 形光标 | 两条路径都仍是内置位图（28×40 / 23×22），且额外试过 `com.apple.cursor.0` / `.1` 名字、换尺寸、换倍率、重建内置表，均无效 |

结论：**除箭头与 I 形光标外，其余槽位确实换成了奶蛙**；日常使用中你看到的“没变化”，主要是这俩
最常出现的光标仍是系统样式。

## 如何做到 17/17（需要 root）

先用一行命令验证 root 到底管不管用。前台运行，`Ctrl-C` 结束即还原、注销后彻底复位：

```bash
cd ~/Documents/deepseek-harness/default-workspace/naiwa-cursor-macos
sudo launchctl asuser "$(id -u)" "$PWD/build/apply_cursors" serve "$PWD/dist/Naiwa-MacOS.cape"
```

然后看桌面上的箭头：

- **变成奶蛙** → root 有效，用下面的 LaunchDaemon 持久化；
- **没变** → 这台系统上 root 也覆盖不了内置箭头，就接受 15/17，或改用 Mousecape（需 Rosetta）。

确认有效后持久化（root 常驻，侵入性高于用户级 agent，请自行权衡）：

```bash
sudo tee /Library/LaunchDaemons/com.github.naiwa-cursor-macos.root.plist >/dev/null <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.github.naiwa-cursor-macos.root</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/launchctl</string><string>asuser</string><string>501</string>
    <string>/完整路径/build/apply_cursors</string><string>serve</string>
    <string>/完整路径/dist/Naiwa-MacOS.cape</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict></plist>
EOF
sudo launchctl bootstrap system /Library/LaunchDaemons/com.github.naiwa-cursor-macos.root.plist
```

把 `501` 换成 `id -u` 的输出、把两个绝对路径补全。撤销：

```bash
sudo launchctl bootout system/com.github.naiwa-cursor-macos.root
sudo rm /Library/LaunchDaemons/com.github.naiwa-cursor-macos.root.plist
```

> 这一节只写了做法、没有替你执行：本会话没有 root 权限，且 root 常驻进程属于强侵入操作，
> 应由你确认后手动装。

## 自定义与排查流程

改映射、加指针、换画布都走同一条链路：

```bash
make probe        # ① 导出本机全部 43 个槽位的 PNG 与尺寸 → build/live/
$EDITOR theme.json # ② 改 macos 字段：字符串 / null / 数组均可
make build        # ③ 重建 .cape、@1x@2x@3x 位图与预览图
launchctl kickstart -k "gui/$UID/com.github.naiwa-cursor-macos.agent"   # ④ 重载常驻 agent
make verify-native # ⑤ 读系统光标表，确认哪些真的生效
```

`build/live/` 里是每个槽位在当前系统上的**真实图像**，命名就是标识符——图钉槽位漂移、
某个 `.cursor.NN` 换了含义时，看图就能认出来，不必猜。完整槽位表见 [docs/SLOTS.md](docs/SLOTS.md)。

## 自检

```bash
make verify         # 1) 校验 .cape 结构  2) 核对标识符在本机是否存在
make verify-native  # 从系统光标表读取实际尺寸，确认哪些指针真的换掉了
make probe          # 导出本机全部光标 PNG 到 build/live/，可人工比对
```

`verify` 会按 Mousecape 解析器（`MCCursor.m` 的 `_readFromDictionary:ofVersion:`）的规则检查：
七个必需键是否齐全、`pixelsWide / PointsWide` 得到的倍率是否为整数、位图高度是否等于
`PointsHigh × FrameCount × scale`、热点是否落在画布内。

## 已知限制

- **macOS 没有原生光标主题**，只能靠私有 API 往会话里注册光标。本仓库走原生注入，
  不依赖 Mousecape，也不需要 root；代价是要常驻一个用户级 agent。
- **箭头与 I 形光标在用户态改不动**（详见上文「为什么不是 17/17」）。无 root 时实际生效
  **15 个**指针，默认箭头与 I 形文本光标仍是系统的；要连这两个一起换，需要 root helper
  或 Mousecape。
- **`com.apple.cursor.7`（十字准星）原本未注册**。它在系统里是惰性项，本仓库注入时会顺带
  把它注册出来（实测注入后尺寸变为声明的 32×32）；若某些截图/取色软件仍显示系统准星，
  多半是该应用自绘光标。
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
│   ├── verify_native.py        # 读取系统光标表，确认注入是否生效
│   ├── probe_cursors.c         # SkyLight 光标枚举（只读）
│   └── apply_cursors.c         # 原生注入器（dump / restore / apply / serve）
├── docs/
│   ├── CAPE-FORMAT.md          # .cape 格式与实测结论
│   └── SLOTS.md                # 本机 43 个可用槽位清单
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
