# macOS 可用光标槽位清单

本机实测（macOS 27.2.1 / arm64）的已采样槽位。尺寸与热点取自系统原始值。
“本仓库使用”列说明该槽位被哪张奶蛙素材占用；空白代表目前空闲，可自行分配。

> 生成方式：`build/apply_cursors dump <目录>` 备份后读取 `metadata.tsv`；换系统后请重跑 `make probe` 复核。

| 标识符 | 尺寸 | 热点 | 原生角色 | 本仓库使用 |
| --- | --- | --- | --- | --- |
| `com.apple.coregraphics.Arrow` | 28×40 | 5,5 | 默认箭头 | normal_select.png（正常选择） |
| `com.apple.coregraphics.IBeam` | 23×22 | 12,11 | 文本光标 | text_select.png（文本选择） |
| `com.apple.coregraphics.ArrowS` | 28×40 | 5,5 | 默认箭头（兼容别名） | normal_select.png（正常选择） |
| `com.apple.coregraphics.IBeamS` | 23×22 | 12,11 | 文本光标（兼容别名） | text_select.png（文本选择） |
| `com.apple.cursor.7` | — | — | 旧版准星槽位 | precision_select.png（精确选择） |
| `com.apple.coregraphics.IBeamXOR` | 8×8 | 1,1 | 反色文本光标 | handwriting.png（手写） |
| `com.apple.coregraphics.Alias` | 8×8 | 1,1 | 快捷方式 | alternate_select.png（候选选择） |
| `com.apple.coregraphics.Copy` | 8×8 | 1,1 | 拷贝拖拽 |  |
| `com.apple.coregraphics.Move` | 11×16 | 1,1 | 移动/抓手 | move.png（移动） |
| `com.apple.coregraphics.ArrowCtx` | 8×8 | 1,1 | 带箭头的右键箭头 |  |
| `com.apple.coregraphics.Wait` | 24×24 | 12,11 | 等待（动画），30 帧 | busy.png（忙碌） |
| `com.apple.coregraphics.Empty` | 4×4 | 1,1 | 空光标 |  |
| `com.apple.cursor.2` | 16×21 | 11,3 | 链接（箭头+标记） | alternate_select.png（候选选择） |
| `com.apple.cursor.3` | 28×40 | 5,5 | 禁止 | unavailable.png（不可用） |
| `com.apple.cursor.4` | 28×40 | 5,5 | 忙碌（箭头+转圈，15 帧），15 帧 | working_in_background.png（后台运行） |
| `com.apple.cursor.5` | 28×40 | 5,5 | 拷贝拖拽（箭头+标记） | working_in_background.png（后台运行） |
| `com.apple.cursor.9` | 28×25 | 14,11 | 相机 2 |  |
| `com.apple.cursor.11` | 32×32 | 15,16 | 闭合手形 | location_select.png（位置选择） |
| `com.apple.cursor.12` | 32×32 | 15,16 | 张开手形 | person_select.png（个人选择） |
| `com.apple.cursor.13` | 32×32 | 12,8 | 指点手形 | link_select.png（链接选择） |
| `com.apple.cursor.17` | 24×24 | 12,12 | 缩放 西 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.18` | 24×24 | 12,12 | 缩放 东 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.19` | 30×24 | 15,12 | 缩放 东西 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.20` | 24×24 | 11,11 | AppKit 十字准星 | precision_select.png（精确选择） |
| `com.apple.cursor.21` | 24×24 | 12,13 | 缩放 北 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.22` | 24×24 | 12,11 | 缩放 南 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.23` | 24×28 | 12,14 | 缩放 南北 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.24` | 28×40 | 5,5 | 右键菜单 |  |
| `com.apple.cursor.25` | 28×40 | 5,5 | 拖离（Poof） | move.png（移动） |
| `com.apple.cursor.26` | 22×21 | 11,10 | 竖排文本光标 | handwriting.png（手写） |
| `com.apple.cursor.27` | 24×18 | 12,9 | 窗口边 东 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.28` | 24×18 | 12,9 | 窗口边 东西 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.29` | 22×22 | 11,11 | 窗口角 东北 | diagonal_resize_nesw.png（斜向调整 2） |
| `com.apple.cursor.30` | 22×22 | 11,11 | 窗口角 东北-西南 | diagonal_resize_nesw.png（斜向调整 2） |
| `com.apple.cursor.31` | 18×28 | 9,14 | 窗口边 北 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.32` | 18×28 | 9,14 | 窗口边 南北 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.33` | 22×22 | 11,11 | 窗口角 西北 | diagonal_resize_nwse.png（斜向调整 1） |
| `com.apple.cursor.34` | 22×22 | 11,11 | 窗口角 西北-东南 | diagonal_resize_nwse.png（斜向调整 1） |
| `com.apple.cursor.35` | 22×22 | 11,11 | 窗口角 东南 | diagonal_resize_nwse.png（斜向调整 1） |
| `com.apple.cursor.36` | 18×28 | 9,14 | 窗口边 南 | vertical_resize.png（垂直调整） |
| `com.apple.cursor.37` | 22×22 | 11,11 | 窗口角 西南 | diagonal_resize_nesw.png（斜向调整 2） |
| `com.apple.cursor.38` | 24×18 | 12,9 | 窗口边 西 | horizontal_resize.png（水平调整） |
| `com.apple.cursor.39` | 24×24 | 12,12 | 缩放方块 |  |
| `com.apple.cursor.40` | 18×18 | 9,9 | 帮助 | help_select.png（帮助选择） |
| `com.apple.cursor.42` | 28×26 | 12,11 | 放大 | help_select.png（帮助选择） |
| `com.apple.cursor.43` | 28×26 | 12,11 | 缩小 | busy.png（忙碌） |
