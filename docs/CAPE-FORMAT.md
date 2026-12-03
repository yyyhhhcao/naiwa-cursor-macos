# `.cape` 格式备忘

记录本仓库依据的 Mousecape 主题格式，来源是其源码
[`MCDefs.m`](https://github.com/alexzielenski/Mousecape/blob/master/Mousecape/mousecloak/MCDefs.m)、
[`MCCursor.m`](https://github.com/alexzielenski/Mousecape/blob/master/Mousecape/Mousecape/src/models/MCCursor.m)、
[`MCLibraryViewController.m`](https://github.com/alexzielenski/Mousecape/blob/master/Mousecape/Mousecape/src/controllers/MCLibraryViewController.m)。
仓库里另有一份官方示例 `com.maxrudberg.svanslosbluehazard.cape` 可作对照。

## 文件位置

`~/Library/Application Support/Mousecape/capes/<Identifier>.cape`

**文件名必须等于 `Identifier`**：Mousecape 用 `URLForCape:` 以 `identifier + ".cape"` 定位主题，
名字对不上时导入会静默失败（GUI 导入会自动改名，手工 `cp` 不会）。

## 顶层结构（plist，XML 或二进制均可）

| 键 | 类型 | 说明 |
| --- | --- | --- |
| `Version` | real | 文档版本，解析器要求 ≥ `2.0` |
| `MinimumVersion` | real | 解析所需最低版本，取 `2.0` |
| `CapeVersion` | real | 主题自身版本，示例为 `1.0` |
| `Author` | string | 作者 |
| `CapeName` | string | 显示名 |
| `Identifier` | string | 唯一标识，同时是文件名 |
| `Cloud` | bool | 是否来自云端同步，本地主题填 `false` |
| `HiDPI` | bool | 是否包含高倍位图 |
| `Cursors` | dict | 光标标识符 → 光标定义 |

## 单个光标

| 键 | 类型 | 说明 |
| --- | --- | --- |
| `FrameCount` | int | 帧数，静态图填 `1` |
| `FrameDuration` | real | 每帧时长（秒），静态图填 `1.0` |
| `HotSpotX` / `HotSpotY` | real | 热点，单位是 **point**，不是像素 |
| `PointsWide` / `PointsHigh` | real | 画布尺寸，单位 point |
| `Representations` | array<data> | 位图数组，每项是 PNG 或 TIFF 原始字节 |

解析时的关键推导（`_readFromDictionary:ofVersion:`）：

```objc
scale = rep.pixelsWide / PointsWide;      // 倍率由宽度反推
rep.size = (PointsWide, PointsHigh * FrameCount);  // 单帧高度 = PointsHigh
hotSpot  = (HotSpotX, HotSpotY);          // 直接就是 point 坐标
```

于是三档 1x/2x/3x、画布 32 pt 的静态光标，位图尺寸必须是：

| 倍率 | 宽 | 高 |
| --- | --- | --- |
| 1 | 32 | 32 |
| 2 | 64 | 64 |
| 3 | 96 | 96 |

动画则纵向堆叠：`FrameCount = 15`、画布 32 pt、2x 时，位图为 `64 × 960`。

## 光标标识符

两类命名：

- `com.apple.coregraphics.*` —— 有语义，跨版本稳定：`Arrow`、`IBeam`、`IBeamXOR`、`Alias`、
  `Copy`、`Move`、`ArrowCtx`、`Wait`、`Empty`。
- `com.apple.cursor.NN` —— 系统内序号，Apple 会增删。Mousecape 的 `MCDefs.m` 里有一张
  2014 年整理的表（`.3` Forbidden、`.4` Busy、`.13` Pointing、`.19` Resize W-E、
  `.23` Resize N-S、`.30` Window NE-SW、`.34` Window NW-SE、`.40` Help …）。

序号表会漂移，所以本仓库提供 `probe_cursors.c`：用 SkyLight 的
`CGSCreateRegisteredCursorImage` / `CGSCopyRegisteredCursorImages` 只读枚举本机光标，
核对完成后再改 `theme.json`。

## 如何应用

Mousecape 通过 `mousecloak`（特权 helper）调用
`CGSRegisterCursorWithImages(connection, name, true, true, size, hotspot, frameCount, frameDuration, images, &seed)`
把位图注册成同名光标。未注册的名字会在系统首次使用时惰性注册，`mousecloak` 的 listen 模式
负责在那之后补写。
