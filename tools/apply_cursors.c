/*
 * apply_cursors.c —— 原生把 .cape 里的光标注册进当前登录会话
 *
 * 为什么需要它：Mousecape 最后发布于 2020 年，可执行文件是 x86_64；Apple Silicon 上
 * 没有 Rosetta 2 就完全跑不起来。这里用与 Mousecape 相同的一条私有 API
 * （SkyLight 的 CGSRegisterCursorWithImages）直接注册，原生 arm64、不依赖第三方 App。
 *
 * 三个子命令：
 *     apply_cursors dump    <dir>         # 备份当前光标（每帧 PNG + metadata.tsv）
 *     apply_cursors restore <dir>         # 从备份还原
 *     apply_cursors apply   <cape> [前缀] # 应用 .cape，可选只应用某些标识符
 *
 * 注册是会话级的：不写任何系统文件，注销/重启后系统自动恢复默认光标。
 * 本工具不含 Mousecape 代码，只调用 CGS API。
 */

#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

typedef int CGSConnectionID;
typedef CGError (*MainConnFn)(void);
typedef CGError (*RegisterFn)(CGSConnectionID, const char *, bool, bool, CGSize, CGPoint,
                              size_t, CGFloat, CFArrayRef, int *);
typedef CGImageRef (*CreateImageFn)(CGSConnectionID, const char *, CGPoint *);
typedef CGError (*CopyImagesFn)(CGSConnectionID, const char *, CGSize *, CGPoint *, size_t *,
                                CGFloat *, CFArrayRef *);
typedef CGError (*UnregisterAllFn)(CGSConnectionID);
typedef CGError (*CoreCursorSetFn)(CGSConnectionID, int);

static MainConnFn mainConnection;
static RegisterFn registerCursor;
static CreateImageFn createImage;
static CopyImagesFn copyImages;
static UnregisterAllFn unregisterAll;
static CoreCursorSetFn coreCursorSet;
static CGSConnectionID connection;

static const char *CORE_NAMES[] = {
    "com.apple.coregraphics.Arrow",    "com.apple.coregraphics.IBeam",
    "com.apple.coregraphics.ArrowS",   "com.apple.coregraphics.IBeamS",
    "com.apple.coregraphics.IBeamXOR", "com.apple.coregraphics.Alias",
    "com.apple.coregraphics.Copy",     "com.apple.coregraphics.Move",
    "com.apple.coregraphics.ArrowCtx", "com.apple.coregraphics.Wait",
    "com.apple.coregraphics.Empty",
};
static const size_t CORE_COUNT = sizeof(CORE_NAMES) / sizeof(CORE_NAMES[0]);

static int loadSkyLight(void) {
    void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
    if (!sky) {
        fprintf(stderr, "加载 SkyLight 失败：%s\n", dlerror());
        return 0;
    }
    mainConnection = (MainConnFn)dlsym(sky, "CGSMainConnectionID");
    registerCursor = (RegisterFn)dlsym(sky, "CGSRegisterCursorWithImages");
    createImage = (CreateImageFn)dlsym(sky, "CGSCreateRegisteredCursorImage");
    copyImages = (CopyImagesFn)dlsym(sky, "CGSCopyRegisteredCursorImages");
    /* CoreCursor* 属于公开伞形框架 ApplicationServices，不在 SkyLight 里 */
    void *services = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
                            RTLD_LAZY);
    unregisterAll = services ? (UnregisterAllFn)dlsym(services, "CoreCursorUnregisterAll") : NULL;
    coreCursorSet = services ? (CoreCursorSetFn)dlsym(services, "CoreCursorSet") : NULL;
    if (!unregisterAll) unregisterAll = (UnregisterAllFn)dlsym(RTLD_DEFAULT, "CoreCursorUnregisterAll");
    if (!coreCursorSet) coreCursorSet = (CoreCursorSetFn)dlsym(RTLD_DEFAULT, "CoreCursorSet");
    if (!mainConnection || !registerCursor || !createImage || !copyImages) {
        fprintf(stderr, "SkyLight 中缺少所需符号。\n");
        return 0;
    }
    connection = mainConnection();
    return 1;
}

/*
 * 与 Mousecape applyCape 的前置步骤等价：先清空已注册光标，再用 CoreCursorSet
 * 把 45 个系统内置光标重新注册一遍。少了这一步，com.apple.coregraphics.Arrow /
 * IBeam 这两个“指针 + 文本”内置光标不会接受新的位图（注册返回成功但系统仍用旧图）。
 */
static void resetCursorTable(void) {
    if (!unregisterAll || !coreCursorSet) {
        fprintf(stderr, "缺少 CoreCursor API，跳过重置\n");
        return;
    }
    CGError err = unregisterAll(connection);
    printf("重置光标表：%s\n", err == kCGErrorSuccess ? "ok" : "失败");
    if (err != kCGErrorSuccess) return;
    for (int i = 0; i < 45; i++) coreCursorSet(connection, i);
}

static int writePNG(CGImageRef image, const char *path) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)path, (CFIndex)strlen(path), false);
    if (!url) return 0;
    CGImageDestinationRef dest = CGImageDestinationCreateWithURL(url, CFSTR("public.png"), 1, NULL);
    CFRelease(url);
    if (!dest) return 0;
    CGImageDestinationAddImage(dest, image, NULL);
    int ok = CGImageDestinationFinalize(dest) ? 1 : 0;
    CFRelease(dest);
    return ok;
}

static CGImageRef loadPNG(const char *path) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)path, (CFIndex)strlen(path), false);
    if (!url) return NULL;
    CGImageSourceRef source = CGImageSourceCreateWithURL(url, NULL);
    CFRelease(url);
    if (!source) return NULL;
    CGImageRef image = CGImageSourceCreateImageAtIndex(source, 0, NULL);
    CFRelease(source);
    return image;
}

static CGError describeCursor(const char *name, CGSize *size, CGPoint *hot, size_t *frames,
                              CGFloat *duration, CFArrayRef *reps) {
    CGPoint unused = CGPointZero;
    CGImageRef probe = createImage(connection, name, &unused);
    if (!probe) return kCGErrorIllegalArgument;
    CGImageRelease(probe);
    return copyImages(connection, name, size, hot, frames, duration, reps);
}

static const char *baseName(const char *identifier) {
    return strncmp(identifier, "com.apple.cursor.", 17) == 0 ? identifier + 17 : identifier + 21;
}

/* ---------------------------------------------------------------- dump */

static int dumpOne(const char *name, void *ctx) {
    const char *dir = (const char *)ctx;
    CGSize size = CGSizeZero;
    CGPoint hot = CGPointZero;
    size_t frames = 1;
    CGFloat duration = 0;
    CFArrayRef reps = NULL;
    if (describeCursor(name, &size, &hot, &frames, &duration, &reps) != kCGErrorSuccess) return 0;

    int saved = 0;
    if (reps && CFArrayGetCount(reps) > 0) {
        CFIndex count = CFArrayGetCount(reps);
        for (CFIndex i = 0; i < count; i++) {
            CGImageRef image = (CGImageRef)CFArrayGetValueAtIndex(reps, i);
            if (!image || CFGetTypeID(image) != CGImageGetTypeID()) continue;
            char path[1400];
            snprintf(path, sizeof(path), "%s/%s.%ld.png", dir, baseName(name), (long)i);
            saved += writePNG(image, path) ? 1 : 0;
        }
    } else {
        CGPoint unused = CGPointZero;
        CGImageRef image = createImage(connection, name, &unused);
        if (image) {
            char path[1400];
            snprintf(path, sizeof(path), "%s/%s.0.png", dir, baseName(name));
            saved += writePNG(image, path) ? 1 : 0;
            CGImageRelease(image);
        }
    }
    if (reps) CFRelease(reps);

    char indexPath[1400];
    snprintf(indexPath, sizeof(indexPath), "%s/metadata.tsv", dir);
    if (saved == 0) return 0;
    FILE *out = fopen(indexPath, "a");
    if (!out) return 0;
    fprintf(out, "%s\t%.0f\t%.0f\t%.0f\t%.0f\t%zu\t%.4f\t%d\n", name, size.width, size.height,
                hot.x, hot.y, frames, duration, saved);
    if (fclose(out) != 0) return 0;
    printf("  dump %-40s %3.0fx%-3.0f hot=(%.0f,%.0f) frames=%zu reps=%d\n", name, size.width,
           size.height, hot.x, hot.y, frames, saved);
    return saved > 0;
}

static int doDump(const char *dir) {
    mkdir(dir, 0755);
    char indexPath[1400];
    snprintf(indexPath, sizeof(indexPath), "%s/metadata.tsv", dir);
    remove(indexPath);

    int count = 0;
    for (size_t i = 0; i < CORE_COUNT; i++) count += dumpOne(CORE_NAMES[i], (void *)dir) > 0;
    for (int i = 1; i <= 300; i++) {
        char name[64];
        snprintf(name, sizeof(name), "com.apple.cursor.%d", i);
        count += dumpOne(name, (void *)dir) > 0;
    }
    printf("\n已备份 %d 个光标 → %s\n", count, dir);
    return count > 0 ? 0 : 1;
}

/* Older backups predate ArrowS and IBeamS. Keep every existing entry intact. */
static int backupMissingAliases(const char *dir) {
    char indexPath[1400];
    snprintf(indexPath, sizeof(indexPath), "%s/metadata.tsv", dir);
    FILE *index = fopen(indexPath, "r");
    if (!index) return 1;
    const char *aliases[] = {"com.apple.coregraphics.ArrowS", "com.apple.coregraphics.IBeamS"};
    bool present[2] = {false, false};
    char line[1024];
    while (fgets(line, sizeof(line), index)) {
        line[strcspn(line, "\t")] = '\0';
        for (int i = 0; i < 2; ++i)
            if (strcmp(line, aliases[i]) == 0) present[i] = true;
    }
    fclose(index);
    for (int i = 0; i < 2; ++i) {
        if (present[i]) continue;
        CGPoint hot;
        CGImageRef original = createImage(connection, aliases[i], &hot);
        if (!original) continue;  /* Absent on some releases. */
        CGImageRelease(original);
        if (!dumpOne(aliases[i], (void *)dir)) return 1;
    }
    return 0;
}

/* ---------------------------------------------------------------- restore */

static int restoreOne(const char *line, void *ctx) {
    const char *dir = (const char *)ctx;
    char name[128] = {0};
    double width = 0, height = 0, hotX = 0, hotY = 0, duration = 0;
    int frames = 1, reps = 0;
    if (sscanf(line, "%127s\t%lf\t%lf\t%lf\t%lf\t%d\t%lf\t%d", name, &width, &height, &hotX, &hotY,
               &frames, &duration, &reps) != 8)
        return 0;

    CFMutableArrayRef images = CFArrayCreateMutable(NULL, reps > 0 ? reps : 1, &kCFTypeArrayCallBacks);
    for (int i = 0; i < (reps > 0 ? reps : 1); i++) {
        char path[1600];
        snprintf(path, sizeof(path), "%s/%s.%d.png", dir, baseName(name), i);
        CGImageRef image = loadPNG(path);
        if (!image) continue;
        CFArrayAppendValue(images, image);
        CGImageRelease(image);
    }
    if (CFArrayGetCount(images) == 0) {
        CFRelease(images);
        printf("  skip %-40s 备份图像缺失\n", name);
        return 0;
    }

    int seed = 0;
    CGError err = registerCursor(connection, name, true, true, CGSizeMake(width, height),
                                 CGPointMake(hotX, hotY), frames > 0 ? (size_t)frames : 1,
                                 (CGFloat)duration, images, &seed);
    CFRelease(images);
    printf("  %s %-40s %s\n", err == kCGErrorSuccess ? "restore" : "FAIL   ", name,
           err == kCGErrorSuccess ? "" : "注册失败");
    return err == kCGErrorSuccess;
}

static int doRestore(const char *dir) {
    char indexPath[1400];
    snprintf(indexPath, sizeof(indexPath), "%s/metadata.tsv", dir);
    FILE *in = fopen(indexPath, "r");
    if (!in) {
        fprintf(stderr, "找不到备份索引 %s\n", indexPath);
        return 1;
    }
    char line[1024];
    int ok = 0, total = 0;
    resetCursorTable();
    while (fgets(line, sizeof(line), in)) {
        total++;
        ok += restoreOne(line, (void *)dir) > 0;
    }
    fclose(in);
    printf("\n已还原 %d/%d 个光标\n", ok, total);
    return ok > 0 ? 0 : 1;
}

/* ---------------------------------------------------------------- apply */

static int applyCape(const char *capePath, const char *filter) {
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        NULL, (const UInt8 *)capePath, (CFIndex)strlen(capePath), false);
    if (!url) {
        fprintf(stderr, "无法打开 %s\n", capePath);
        return 1;
    }
    CFDataRef data = NULL;
    CFReadStreamRef stream = CFReadStreamCreateWithFile(NULL, url);
    CFRelease(url);
    if (!stream) return 1;
    if (CFReadStreamOpen(stream)) {
        CFMutableDataRef buffer = CFDataCreateMutable(NULL, 0);
        UInt8 chunk[8192];
        CFIndex read;
        while ((read = CFReadStreamRead(stream, chunk, sizeof(chunk))) > 0)
            CFDataAppendBytes(buffer, chunk, read);
        data = buffer;
        CFReadStreamClose(stream);
    }
    CFRelease(stream);
    if (!data) {
        fprintf(stderr, "读取 .cape 失败\n");
        return 1;
    }

    CFPropertyListRef plist = CFPropertyListCreateWithData(NULL, data, kCFPropertyListImmutable, NULL, NULL);
    CFRelease(data);
    if (!plist || CFGetTypeID(plist) != CFDictionaryGetTypeID()) {
        fprintf(stderr, "不是合法的 plist\n");
        return 1;
    }
    CFDictionaryRef cursors = CFDictionaryGetValue(plist, CFSTR("Cursors"));
    if (!cursors || CFGetTypeID(cursors) != CFDictionaryGetTypeID()) {
        fprintf(stderr, "主题里没有 Cursors\n");
        CFRelease(plist);
        return 1;
    }

    resetCursorTable();

    CFStringRef name = CFDictionaryGetValue(plist, CFSTR("CapeName"));
    char nameBuf[256] = "cape";
    if (name) CFStringGetCString(name, nameBuf, sizeof(nameBuf), kCFStringEncodingUTF8);
    printf("应用主题「%s」\n", nameBuf);

    CFIndex total = CFDictionaryGetCount(cursors);
    const void **keys = malloc(sizeof(void *) * total);
    const void **values = malloc(sizeof(void *) * total);
    CFDictionaryGetKeysAndValues(cursors, keys, values);

    int applied = 0, failed = 0;
    for (CFIndex i = 0; i < total; i++) {
        char identifier[256] = {0};
        CFStringGetCString((CFStringRef)keys[i], identifier, sizeof(identifier), kCFStringEncodingUTF8);
        if (filter && strncmp(identifier, filter, strlen(filter)) != 0) continue;

        CFDictionaryRef cursor = (CFDictionaryRef)values[i];
        CFArrayRef reps = CFDictionaryGetValue(cursor, CFSTR("Representations"));
        if (!reps) continue;
        double width = 0, height = 0, hotX = 0, hotY = 0, duration = 1.0, frames = 1;
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("PointsWide")), kCFNumberDoubleType, &width);
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("PointsHigh")), kCFNumberDoubleType, &height);
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("HotSpotX")), kCFNumberDoubleType, &hotX);
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("HotSpotY")), kCFNumberDoubleType, &hotY);
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("FrameDuration")), kCFNumberDoubleType, &duration);
        CFNumberGetValue(CFDictionaryGetValue(cursor, CFSTR("FrameCount")), kCFNumberDoubleType, &frames);

        CFMutableArrayRef images = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
        for (CFIndex j = 0; j < CFArrayGetCount(reps); j++) {
            CFDataRef png = (CFDataRef)CFArrayGetValueAtIndex(reps, j);
            CGImageSourceRef source = CGImageSourceCreateWithData(png, NULL);
            if (!source) continue;
            CGImageRef image = CGImageSourceCreateImageAtIndex(source, 0, NULL);
            CFRelease(source);
            if (!image) continue;
            CFArrayAppendValue(images, image);
            CGImageRelease(image);
        }
        if (CFArrayGetCount(images) == 0) {
            CFRelease(images);
            failed++;
            continue;
        }

        int seed = 0;
        CGError err = registerCursor(connection, identifier, true, true, CGSizeMake(width, height),
                                     CGPointMake(hotX, hotY), (size_t)(frames > 0 ? frames : 1),
                                     (CGFloat)duration, images, &seed);
        CFRelease(images);
        if (err == kCGErrorSuccess) {
            applied++;
            printf("  ok   %-38s %2.0fx%-2.0f hot=(%.0f,%.0f) reps=%ld\n", identifier, width, height,
                   hotX, hotY, (long)CFArrayGetCount(reps));
        } else {
            failed++;
            printf("  FAIL %-38s CGError=%d\n", identifier, err);
        }
    }

    free(keys);
    free(values);
    CFRelease(plist);
    printf("\n已注册 %d 个光标，失败 %d 个\n", applied, failed);
    return applied > 0 && failed == 0 ? 0 : 1;
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr,
                "用法:\n"
                "  apply_cursors dump    <目录>                  # 备份当前光标\n"
                "  apply_cursors restore <目录>                  # 从备份还原\n"
                "  apply_cursors apply   <.cape> [标识符前缀]    # 应用主题\n");
        return 2;
    }
    if (!loadSkyLight()) return 1;

    if (strcmp(argv[1], "dump") == 0) return doDump(argv[2]);
    if (strcmp(argv[1], "backup-aliases") == 0) return backupMissingAliases(argv[2]);
    if (strcmp(argv[1], "restore") == 0) return doRestore(argv[2]);
    if (strcmp(argv[1], "apply") == 0) return applyCape(argv[2], argc >= 4 ? argv[3] : NULL);
    if (strcmp(argv[1], "serve") == 0) {
        /* 常驻：注册后保持进程存活，登录会话内的注册才会持续生效 */
        int rc = applyCape(argv[2], argc >= 4 ? argv[3] : NULL);
        fflush(stdout);
        if (rc != 0) return rc;
        printf("常驻中（Ctrl-C 结束；结束即恢复系统光标）\n");
        fflush(stdout);
        for (;;) sleep(300);
    }

    fprintf(stderr, "未知子命令 %s\n", argv[1]);
    return 2;
}
