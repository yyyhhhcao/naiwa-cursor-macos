/*
 * probe_cursors.c —— 枚举当前 macOS 实际注册的光标
 *
 * 用途：Mousecape 主题里的 `com.apple.cursor.NN` 是**系统内序号**，
 * 会随 macOS 版本漂移。本工具通过 SkyLight 私有 API 读出本机真实光标：
 * 名称、像素尺寸、热点、帧数，并可选把图像导成 PNG，方便核对 theme.json
 * 里的映射是否仍然正确。
 *
 * 构建（不修改任何系统文件）：
 *     clang -O2 -o build/probe_cursors tools/probe_cursors.c \
 *           -F/System/Library/PrivateFrameworks -framework SkyLight \
 *           -framework CoreFoundation -framework CoreGraphics -framework ImageIO
 *
 * 运行：
 *     build/probe_cursors                     # 扫 1..60 并打印表格
 *     build/probe_cursors build/live          # 同时把 PNG 导出到 build/live/
 *     build/probe_cursors "" 1 300            # 只打印 1..300 的表格
 *
 * 说明：只读取光标位图，不注册、不替换、不写注册表。
 */

#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

typedef int CGSConnectionID;
typedef CGError (*CGSMainConnectionFn)(void);
typedef CGImageRef (*CGSCreateCursorFn)(CGSConnectionID, const char *, CGPoint *);
typedef CGError (*CGSCopyImagesFn)(CGSConnectionID, const char *, CGSize *, CGPoint *,
                                   size_t *, CGFloat *, CFArrayRef *);

static CGSCreateCursorFn createCursor;
static CGSCopyImagesFn copyImages;
static CGSConnectionID connection;

static int writePNG(CGImageRef image, const char *path) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)path, (CFIndex)strlen(path), false);
    if (!url) return 0;
    CGImageDestinationRef destination =
        CGImageDestinationCreateWithURL(url, CFSTR("public.png"), 1, NULL);
    CFRelease(url);
    if (!destination) return 0;
    CGImageDestinationAddImage(destination, image, NULL);
    bool ok = CGImageDestinationFinalize(destination);
    CFRelease(destination);
    return ok ? 1 : 0;
}

int main(int argc, char **argv) {
    void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
                       RTLD_LAZY);
    if (!sky) {
        fprintf(stderr, "无法加载 SkyLight：%s\n", dlerror());
        return 1;
    }
    CGSMainConnectionFn mainConnection = (CGSMainConnectionFn)dlsym(sky, "CGSMainConnectionID");
    createCursor = (CGSCreateCursorFn)dlsym(sky, "CGSCreateRegisteredCursorImage");
    copyImages = (CGSCopyImagesFn)dlsym(sky, "CGSCopyRegisteredCursorImages");
    if (!mainConnection || !createCursor || !copyImages) {
        fprintf(stderr, "SkyLight 中缺少所需符号（系统版本可能已变更）\n");
        return 1;
    }
    connection = mainConnection();

    const char *outDir = argc > 1 && argv[1][0] ? argv[1] : NULL;
    int scanFrom = argc > 2 ? atoi(argv[2]) : 1;
    int scanTo = argc > 3 ? atoi(argv[3]) : 60;
    if (outDir) {
        mkdir(outDir, 0755);
        printf("导出目录: %s\n", outDir);
    }
    printf("name\twidth\theight\tframes\thotspot_x\thotspot_y\n");

    const char *names[] = {
        "com.apple.coregraphics.Arrow",   "com.apple.coregraphics.IBeam",
        "com.apple.coregraphics.ArrowS",   "com.apple.coregraphics.IBeamS",
        "com.apple.coregraphics.IBeamXOR", "com.apple.coregraphics.Alias",
        "com.apple.coregraphics.Copy",    "com.apple.coregraphics.Move",
        "com.apple.coregraphics.ArrowCtx", "com.apple.coregraphics.Wait",
        "com.apple.coregraphics.Empty",
    };
    char indexed[64];
    for (int i = scanFrom; i <= scanTo; i++) {
        char *line = NULL;
        int needed = snprintf(NULL, 0, "%d", i);
        line = malloc(needed + 32);
        sprintf(line, "com.apple.cursor.%d", i);
        (void)indexed;

        CGPoint hotSpot = CGPointZero;
        CGImageRef image = createCursor(connection, line, &hotSpot);
        if (!image) {
            free(line);
            continue;
        }
        size_t frames = 1;
        CGSize size = CGSizeZero;
        CGPoint copiedHot = CGPointZero;
        CGFloat duration = 0;
        CFArrayRef reps = NULL;
        if (copyImages(connection, line, &size, &copiedHot, &frames, &duration, &reps) == kCGErrorSuccess) {
            if (copiedHot.x != 0 || copiedHot.y != 0) hotSpot = copiedHot;
            if (reps) CFRelease(reps);
        }
        printf("%s\t%zu\t%zu\t%zu\t%.0f\t%.0f\n", line, (size_t)CGImageGetWidth(image),
               (size_t)CGImageGetHeight(image), frames, hotSpot.x, hotSpot.y);
        if (outDir) {
            char path[1024];
            snprintf(path, sizeof(path), "%s/%s.png", outDir, line + 17); /* 去掉 com.apple.cursor. */
            writePNG(image, path);
        }
        CGImageRelease(image);
        free(line);
    }

    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
        CGPoint hotSpot = CGPointZero;
        CGImageRef image = createCursor(connection, names[i], &hotSpot);
        if (!image) {
            printf("%s\t-\t-\t-\t-\t-\n", names[i]);
            continue;
        }
        size_t frames = 1;
        CGSize size = CGSizeZero;
        CGPoint copiedHot = CGPointZero;
        CGFloat duration = 0;
        CFArrayRef reps = NULL;
        if (copyImages(connection, names[i], &size, &copiedHot, &frames, &duration, &reps) == kCGErrorSuccess) {
            if (copiedHot.x != 0 || copiedHot.y != 0) hotSpot = copiedHot;
            if (reps) CFRelease(reps);
        }
        printf("%s\t%zu\t%zu\t%zu\t%.0f\t%.0f\n", names[i], (size_t)CGImageGetWidth(image),
               (size_t)CGImageGetHeight(image), frames, hotSpot.x, hotSpot.y);
        if (outDir) {
            char path[1024];
            snprintf(path, sizeof(path), "%s/coregraphics-%s.png", outDir, names[i] + strlen("com.apple.coregraphics."));
            writePNG(image, path);
        }
        CGImageRelease(image);
    }
    return 0;
}
