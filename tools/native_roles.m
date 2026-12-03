// Read the cursors an AppKit client receives, or try them in native cursor rectangles.
#import <AppKit/AppKit.h>

static NSCursor *systemCursor(NSString *role) {
    if ([role isEqual:@"frameTopLeft"] || [role isEqual:@"frameTopRight"]) {
        if (@available(macOS 15.0, *)) {
            NSCursorFrameResizePosition corner = [role isEqual:@"frameTopLeft"]
                ? NSCursorFrameResizePositionTopLeft : NSCursorFrameResizePositionTopRight;
            return [NSCursor frameResizeCursorFromPosition:corner inDirections:NSCursorFrameResizeDirectionsAll];
        }
        return nil;
    }
    NSArray *selectors = @[@"arrowCursor", @"IBeamCursor", @"pointingHandCursor", @"dragCopyCursor",
        @"resizeUpDownCursor", @"resizeLeftRightCursor", @"disappearingItemCursor", @"zoomInCursor",
        @"operationNotAllowedCursor", @"zoomOutCursor", @"dragLinkCursor", @"crosshairCursor",
        @"IBeamCursorForVerticalLayout", @"closedHandCursor", @"openHandCursor"];
    if (!role || ![selectors containsObject:role]) return nil;
    SEL selector = NSSelectorFromString(role);
    if (![NSCursor respondsToSelector:selector]) return nil;
    NSCursor *(*factory)(id, SEL) = (void *)[NSCursor methodForSelector:selector];
    return factory(NSCursor.class, selector);
}

static NSData *pixels(CGImageRef image) {
    if (!image) return nil;
    size_t w = CGImageGetWidth(image), h = CGImageGetHeight(image);
    NSMutableData *data = [NSMutableData dataWithLength:w * h * 4];
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(data.mutableBytes, w, h, 8, w * 4, rgb,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(rgb);
    if (!ctx) return nil;
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), image);
    CGContextRelease(ctx);
    return data;
}

static BOOL matches(NSCursor *cursor, NSDictionary *definition, NSData *file) {
    if (!cursor || !definition) return NO;
    NSSize size = NSMakeSize([definition[@"PointsWide"] doubleValue], [definition[@"PointsHigh"] doubleValue]);
    NSPoint hot = NSMakePoint([definition[@"HotSpotX"] doubleValue], [definition[@"HotSpotY"] doubleValue]);
    if (!NSEqualSizes(cursor.image.size, size) || !NSEqualPoints(cursor.hotSpot, hot)) return NO;

    NSBitmapImageRep *expected = file ? [NSBitmapImageRep imageRepWithData:file] : nil;
    if (!expected) return NO;
    NSData *reference = pixels(expected.CGImage);
    for (NSImageRep *rep in cursor.image.representations) {
        if (![rep isKindOfClass:NSBitmapImageRep.class] || rep.pixelsWide != expected.pixelsWide ||
            rep.pixelsHigh != expected.pixelsHigh) continue;
        if ([reference isEqualToData:pixels(((NSBitmapImageRep *)rep).CGImage)]) return YES;
    }
    return NO;
}

@interface RoleTile : NSView
@property (strong) NSCursor *roleCursor;
@end
@implementation RoleTile
- (void)resetCursorRects {
    [super resetCursorRects];
    if (self.roleCursor) [self addCursorRect:self.bounds cursor:self.roleCursor];
}
@end

static void showRoles(NSArray *entries) {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    CGFloat width = 680, rowHeight = 46;
    CGFloat height = ((entries.count + 1) / 2) * rowHeight;
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, width, height)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    window.title = @"奶蛙光标 · 移到名称上试用";
    window.releasedWhenClosed = NO;
    for (NSUInteger i = 0; i < entries.count; i++) {
        NSDictionary *entry = entries[i];
        NSRect rect = NSMakeRect((i % 2) * width / 2, height - (i / 2 + 1) * rowHeight, width / 2, rowHeight);
        RoleTile *tile = [[RoleTile alloc] initWithFrame:rect];
        tile.roleCursor = systemCursor(entry[@"appkit"]);
        NSTextField *label = [NSTextField labelWithString:entry[@"name_zh"]];
        label.frame = NSMakeRect(12, 23, rect.size.width - 18, 19);
        [tile addSubview:label];
        NSTextField *hint = [NSTextField labelWithString:tile.roleCursor ? entry[@"trigger"] : @"此 macOS 版本缺少该角色"];
        hint.font = [NSFont systemFontOfSize:11];
        hint.textColor = NSColor.secondaryLabelColor;
        hint.frame = NSMakeRect(12, 5, rect.size.width - 18, 16);
        [tile addSubview:hint];
        [window.contentView addSubview:tile];
    }
    [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowWillCloseNotification object:window
        queue:nil usingBlock:^(NSNotification *note) { [NSApp terminate:nil]; }];
    [window center];
    [window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    [NSApp run];
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        BOOL bundled = argc == 4 && !strcmp(argv[1], "verify-cape");
        if (argc != 3 && !bundled) return 2;
        NSString *root = @(argv[2]);
        NSData *json = [NSData dataWithContentsOfFile:[root stringByAppendingPathComponent:@"theme.json"]];
        NSDictionary *theme = json ? [NSJSONSerialization JSONObjectWithData:json options:0 error:nil] : nil;
        NSArray *entries = theme[@"cursors"];
        if (!entries.count) return 2;
        [NSApplication sharedApplication];
        if (!strcmp(argv[1], "try")) {
            showRoles(entries);
            return 0;
        }
        if (!bundled && strcmp(argv[1], "verify")) return 2;
        NSString *cape = [@"dist" stringByAppendingPathComponent:theme[@"cape_file"] ?: @"Naiwa-macOS.cape"];
        NSDictionary *definitions = [NSDictionary dictionaryWithContentsOfFile:
            (bundled ? @(argv[3]) : [root stringByAppendingPathComponent:cape])][@"Cursors"];
        NSMutableSet *matched = [NSMutableSet set];
        for (NSDictionary *entry in entries) {
            id targets = entry[@"macos"];
            NSString *target = [targets isKindOfClass:NSArray.class] ? [targets firstObject] : targets;
            NSCursor *cursor = systemCursor(entry[@"appkit"]);
            NSString *source = entry[@"source"];
            NSString *asset = [NSString stringWithFormat:@"assets/cursors/%@@%@x.png", source, [theme[@"scales"] firstObject]];
            NSDictionary *definition = [target isKindOfClass:NSString.class] ? definitions[target] : nil;
            NSData *reference = bundled ? [definition[@"Representations"] firstObject] :
                [NSData dataWithContentsOfFile:[root stringByAppendingPathComponent:asset]];
            BOOL ok = matches(cursor, definition, reference);
            if (ok) [matched addObject:source];
            printf("%s  %s  %s\n", ok ? "匹配" : "未匹配", source.UTF8String, [entry[@"trigger"] UTF8String]);
        }
        printf("\n%lu/%lu 款素材与 AppKit 光标的像素、尺寸及热点一致（目标 ≥15）。\n",
               (unsigned long)matched.count, (unsigned long)entries.count);
        return matched.count >= 15 ? 0 : 1;
    }
}
