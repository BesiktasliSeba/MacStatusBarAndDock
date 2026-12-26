// test-slimassets.m <old.car> <new.car> <names left out, one a line> -- both catalogs read by the Mac's own CoreUI, the reader UIKit uses too:
// every name of the new one drawn at 1x and 2x (an iPad's displays) in each symbol weight and size, and compared with the old one's picture pixel by
// pixel; the names left out must be gone. "SKIP" (exit 0) where this macOS has no such reader.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <dlfcn.h>
#import <objc/message.h>
@interface NSObject (CUI)
- (id)initWithURL:(NSURL *)u error:(NSError **)e;
- (NSArray *)allImageNames;
- (id)imageWithName:(NSString *)n scaleFactor:(double)s deviceIdiom:(long long)i appearanceName:(NSString *)a;
- (id)namedVectorGlyphWithName:(NSString *)n scaleFactor:(double)s deviceIdiom:(long long)i layoutDirection:(long long)l glyphSize:(long long)gs glyphWeight:(long long)gw
                glyphPointSize:(double)p appearanceName:(NSString *)a;
- (id)colorWithName:(NSString *)n displayGamut:(long long)g deviceIdiom:(long long)i appearanceName:(NSString *)a;
- (CGColorRef)cgColor;
- (CGImageRef)image;
- (CGImageRef)rasterizeImageUsingScaleFactor:(double)s forTargetSize:(CGSize)z;
@end
static NSData *Pixels(CGImageRef im) {
    if (!im) return nil;
    size_t w = CGImageGetWidth(im), h = CGImageGetHeight(im);
    NSMutableData *d = [NSMutableData dataWithLength:w * h * 4 + 16];
    uint64_t head[2] = { w, h };
    memcpy(d.mutableBytes, head, 16);
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate((char *)d.mutableBytes + 16, w, h, 8, w * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGContextDrawImage(c, CGRectMake(0, 0, w, h), im);
    CGContextRelease(c); CGColorSpaceRelease(cs);
    return d;
}
static BOOL Ink(NSData *d) { const uint8_t *p = (const uint8_t *)d.bytes; for (NSUInteger i = 16; i < d.length; i++) if (p[i]) return YES; return NO; }
int main(int argc, char **argv) { @autoreleasepool {
    if (argc != 4) return 2;
    dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_NOW);
    Class C = NSClassFromString(@"CUICatalog");
    if (!C || ![C instancesRespondToSelector:@selector(initWithURL:error:)] || ![C instancesRespondToSelector:@selector(namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:)]
        || ![NSClassFromString(@"CUINamedVectorGlyph") instancesRespondToSelector:@selector(rasterizeImageUsingScaleFactor:forTargetSize:)]) { puts("SKIP  this macOS has no such catalog reader"); return 0; }
    id a = [[C alloc] initWithURL:[NSURL fileURLWithPath:@(argv[1])] error:nil], b = [[C alloc] initWithURL:[NSURL fileURLWithPath:@(argv[2])] error:nil];
    if (!a || !b) { puts("FAIL  a catalog can't be opened"); return 1; }
    NSMutableSet *was = [NSMutableSet setWithArray:[a allImageNames]], *now = [NSMutableSet setWithArray:[b allImageNames]];
    NSMutableSet *out = [NSMutableSet set];
    for (NSString *l in [[NSString stringWithContentsOfFile:@(argv[3]) encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@"\n"]) if (l.length) [out addObject:l];
    int bad = 0; long glyphs = 0, pictures = 0, inked = 0, ready = 0;
    NSMutableSet *expect = [was mutableCopy]; [expect minusSet:out];
    if (!was.count || ![expect isEqual:now]) { printf("FAIL  the names are not the old ones without the list (%lu -> %lu)\n", (unsigned long)was.count, (unsigned long)now.count); bad++; }
    for (NSString *n in out) if ([b imageWithName:n scaleFactor:2 deviceIdiom:2 appearanceName:nil]) { printf("FAIL  %s is still there\n", n.UTF8String); bad++; }
    for (NSString *n in now) { @autoreleasepool {
        BOOL any = [n isEqual:@"LaunchBackground"];   // (a colour: compared below)
        for (int scale = 1; scale <= 2; scale++) for (int idiom = 1; idiom <= 2; idiom++) {   // (iPhone, iPad)
            id x = [a imageWithName:n scaleFactor:scale deviceIdiom:idiom appearanceName:nil], y = [b imageWithName:n scaleFactor:scale deviceIdiom:idiom appearanceName:nil];
            NSData *p = [x respondsToSelector:@selector(image)] ? Pixels([x image]) : nil, *q = [y respondsToSelector:@selector(image)] ? Pixels([y image]) : nil;
            if (p || q) { pictures++; any = YES; if (![p isEqual:q]) { printf("FAIL  %s: its picture at %dx differs\n", n.UTF8String, scale); bad++; } }
        }
        for (int scale = 1; scale <= 2; scale++) for (int size = 1; size <= 3; size++) for (int weight = 1; weight <= 9; weight++) {
            double pt = size == 1 ? 13 : size == 2 ? 17 : 34;
            id x = [a namedVectorGlyphWithName:n scaleFactor:scale deviceIdiom:2 layoutDirection:0 glyphSize:size glyphWeight:weight glyphPointSize:pt appearanceName:nil];
            id y = [b namedVectorGlyphWithName:n scaleFactor:scale deviceIdiom:2 layoutDirection:0 glyphSize:size glyphWeight:weight glyphPointSize:pt appearanceName:nil];
            if (!x && !y) continue;
            any = YES; glyphs++;
            NSData *p = Pixels([x rasterizeImageUsingScaleFactor:scale forTargetSize:CGSizeMake(64, 64)]), *q = Pixels([y rasterizeImageUsingScaleFactor:scale forTargetSize:CGSizeMake(64, 64)]);
            if (!p || ![p isEqual:q]) { printf("FAIL  %s: the symbol at %dx, size %d, weight %d differs\n", n.UTF8String, scale, size, weight); bad++; }
            else if (Ink(p)) inked++;
            // (1.9.5.3: the symbol's own picture; in the standard size and weight that is a ready-drawn one of the catalog, each scale has its own)
            CGImageRef r = [x image], t = [y image];
            if (r || t) { ready++; if (![Pixels(r) isEqual:Pixels(t)]) { printf("FAIL  %s: its own picture at %dx, size %d, weight %d differs\n", n.UTF8String, scale, size, weight); bad++; } }
        }
        if (!any) { printf("FAIL  %s: nothing drawn\n", n.UTF8String); bad++; }
    } }
    if (!ready) { puts("FAIL  no symbol gave a picture of its own"); bad++; }
    if (inked != glyphs) { printf("FAIL  %ld of %ld symbols were drawn empty\n", glyphs - inked, glyphs); bad++; }
    for (NSString *look in @[ @"UIAppearanceAny", @"UIAppearanceDark" ]) {
        id x = [a colorWithName:@"LaunchBackground" displayGamut:0 deviceIdiom:2 appearanceName:look], y = [b colorWithName:@"LaunchBackground" displayGamut:0 deviceIdiom:2 appearanceName:look];
        if (!x || !y || !CGColorEqualToColor([x cgColor], [y cgColor])) { printf("FAIL  the launch screen's colour (%s) differs\n", look.UTF8String); bad++; }
    }
    printf("%s  CoreUI: %lu names, %ld symbols and %ld pictures the same pixel for pixel, %ld of the symbols' own pictures too\n", bad ? "FAIL" : "PASS", (unsigned long)now.count, glyphs, pictures, ready);
    return bad ? 1 : 0;
} }
