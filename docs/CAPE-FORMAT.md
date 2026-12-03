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

Mousecape 通过 `mousecloak` 调用
`CGSRegisterCursorWithImages(connection, name, true, true, size, hotspot, frameCount, frameDuration, images, &seed)`
把位图注册成同名光标。本仓库的 `tools/apply_cursors.c` 复刻了同样的调用，只是不需要 App。

实测（macOS 27.2.1 / arm64）得到三条与格式无关、但决定主题能否见效的结论：

1. **注册是连接级的**。注册属于发起调用的那个 CGSConnection，进程退出即失效，
   所以必须常驻一个进程（Mousecape 留 `mousecloak --listen`，本仓库装 LaunchAgent）。
2. **`Representations` 的每一项是同一帧的不同倍率**，纵向堆叠帧；
   注册时按数组顺序交给系统，`FrameCount` 单独给。
3. **`com.apple.coregraphics.Arrow` / `.IBeam` 无视用户态注册**：调用返回
   `kCGErrorSuccess`，但系统继续用内置位图（换尺寸、换倍率均无效）。
   这两个由 `CGSCursorID` 维护，只有 root 权限的 helper 能替换；其余
   `com.apple.cursor.NN` 与 `Move` / `Wait` / `Alias` / `IBeamXOR` 都能生效。

另外，Mousecape 的 `restore.m` 在应用前会先 `CoreCursorUnregisterAll` 再
`CoreCursorSet(0…44)` 重建内置光标表；本仓库的注入器在 apply/restore 前也做同样的事，
否则部分内置光标不会被后续注册覆盖。
