// test-textclose.m -- TextEdit's window closed right after the last key (statusbar/MSBDNativeWindowFinder.m, direct-linked, Mac Catalyst): what was
// typed is in the file before the window goes, or the window stays and asks. And a link: the file it leads to is saved, the link stays a link.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/xattr.h>
#include <unistd.h>
#include <signal.h>
#include <execinfo.h>

#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gNativeRotator (*MSBDNativeRotatorPtr())
#define gNativeActive (*MSBDNativeActivePtr())

static int gFail = 0;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFail++; }
static void Pump(double s) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (end.timeIntervalSinceNow > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
static BOOL PumpUntil(double s, BOOL (^there)(void)) { NSDate *end = [NSDate dateWithTimeIntervalSinceNow:s]; while (!there() && end.timeIntervalSinceNow > 0) Pump(0.02); return there(); }

static NSString *Text(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil]; }
static NSString *File(NSString *dir, NSString *name) {
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *p = [dir stringByAppendingPathComponent:name];
    [@"old" writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil];
    return p;
}
static DMTextWindow *Shown(void) { for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMTextWindow class]]) return (DMTextWindow *)w; return nil; }
static DMTextWindow *Open(NSString *p) {
    MSBDFinderTextWindowOpen(p, ^{ printf("FAIL  not opened as text\n"); gFail++; });
    PumpUntil(5, ^BOOL { return Shown() != nil; });
    return Shown();
}
static void Collect(UIView *v, NSMutableArray<NSString *> *t, NSMutableArray<UIButton *> *b) {
    if ([v isKindOfClass:[UIButton class]]) { [b addObject:(UIButton *)v]; return; }
    if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text) [t addObject:((UILabel *)v).text];
    for (UIView *s in v.subviews) Collect(s, t, b);
}
static UIView *Sheet(DMTextWindow *w) { UIView *s = nil; for (UIView *v in w.subviews) if ([NSStringFromClass([v class]) isEqualToString:@"DMNativeSheet"] && v.alpha > 0) s = v; return s; }   // (alpha 0: on its way out)
static NSString *Asks(DMTextWindow *w) {   // (its question and its buttons, in a line)
    NSMutableArray *t = [NSMutableArray array]; NSMutableArray<UIButton *> *b = [NSMutableArray array];
    UIView *s = Sheet(w); if (!s) return @"";
    Collect(s, t, b);
    for (UIButton *x in b) if (!x.hidden) [t addObject:[NSString stringWithFormat:@"[%@]", [x titleForState:UIControlStateNormal]]];
    return [t componentsJoinedByString:@" "];
}
static void Press(DMTextWindow *w, NSString *button) { UIView *s = Sheet(w); if (s) ((void (*)(id, SEL))objc_msgSend)(s, NSSelectorFromString(button)); }   // (nil: the row after it says so)
static void Lock(NSString *file, BOOL on) {   // (the folder takes nothing: an atomic save needs a file of its own beside the old one)
    if (!on) chmod(file.stringByDeletingLastPathComponent.fileSystemRepresentation, 0755);
    chmod(file.fileSystemRepresentation, on ? 0444 : 0644);
    if (on) chmod(file.stringByDeletingLastPathComponent.fileSystemRepresentation, 0555);
}
// A write that does not come back until it is let go: a save that hangs.
static dispatch_semaphore_t gHang;
dispatch_queue_t MSBDTestTextQueue(void);
static void HangWrite(void) { dispatch_semaphore_t h = gHang; if (h) dispatch_semaphore_wait(h, DISPATCH_TIME_FOREVER); }   // (the new text is written beside the file, not yet in its place)
static BOOL NoKeyboard(id self, SEL _cmd) { return NO; }   // (in a program without an application AppKit's keyboard helpers end it; the rows type through -dm_debugType:)

// (a crash says where: this Mac writes no report for every one)
static void Crashed(int sig) { void *f[40]; int n = backtrace(f, 40); backtrace_symbols_fd(f, n, 1); signal(sig, SIG_DFL); raise(sig); }

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        setvbuf(stdout, NULL, _IOLBF, 0); signal(SIGSEGV, Crashed); signal(SIGABRT, Crashed); signal(SIGBUS, Crashed); signal(SIGTRAP, Crashed); signal(SIGILL, Crashed);
        char real[PATH_MAX]; mkdir(argv[1], 0755); if (!realpath(argv[1], real)) return 2;
        NSString *root = @(real);
        gMSBDTestFinderAlwaysWritable = YES;
        gNativeWindows = [NSMutableArray array];
        gNativeLayer = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        gNativeRotator = [[UIView alloc] initWithFrame:gNativeLayer.bounds];
        [gNativeLayer addSubview:gNativeRotator];
        *MSBDFinderOnPtr() = YES;
        gMSBDTestCopiedFn = HangWrite;
        class_replaceMethod([UITextView class], @selector(becomeFirstResponder), (IMP)NoKeyboard, method_getTypeEncoding(class_getInstanceMethod([UITextView class], @selector(becomeFirstResponder))));

        NSString *p = File([root stringByAppendingPathComponent:@"a"], @"a.txt");
        DMTextWindow *w = Open(p);
        Check(w != nil, @"a text file opens in its window");
        [w close]; Check(!Shown(), @"nothing typed: closed at once, as before");

        w = Open(p); [w dm_debugType:@"new "]; [w close];
        BOOL gone = PumpUntil(5, ^BOOL { return !Shown(); });
        Check(gone && [Text(p) isEqualToString:@"new old"], [NSString stringWithFormat:@"closed right after the last key: it goes, and the file has it (\"%@\")", Text(p)]);

        // (what belongs to the file stays with it, and nothing of the saving is left beside it)
        chmod(p.fileSystemRepresentation, 0640); setxattr(p.fileSystemRepresentation, "x.tag", "1", 1, 0, 0); struct stat st0, st1; struct timeval old[2] = { { 1000000000, 0 }, { 1000000000, 0 } }; utimes(p.fileSystemRepresentation, old); stat(p.fileSystemRepresentation, &st0);
        w = Open(p); [w dm_debugType:@"tagged "]; [w close]; PumpUntil(5, ^BOOL { return !Shown(); }); stat(p.fileSystemRepresentation, &st1); char v[4] = "";
        Check([Text(p) hasPrefix:@"tagged "] && (st1.st_mode & 0777) == 0640 && getxattr(p.fileSystemRepresentation, "x.tag", v, 3, 0, 0) == 1 && st1.st_mtimespec.tv_sec > st0.st_mtimespec.tv_sec && [[NSFileManager defaultManager] contentsOfDirectoryAtPath:p.stringByDeletingLastPathComponent error:nil].count == 1,
              @"saved: the file keeps its permissions and its tags, has a new time, and stands alone in its folder");
        // the folder swapped for a link, as whoever owns it can: before the save, in the middle of it, and with the file itself gone
        {
            NSString *there = [root stringByAppendingPathComponent:@"theirs"]; void (^swap)(NSString *) = ^(NSString *dir) { rename(dir.fileSystemRepresentation, [dir stringByAppendingString:@".away"].fileSystemRepresentation); symlink(there.fileSystemRepresentation, dir.fileSystemRepresentation); };
            for (int k = 0; k < 3; k++) {
                NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"s%d", k]], *away = [dir stringByAppendingString:@".away/s.txt"]; p = File(dir, @"s.txt"); NSString *other = File(there, @"s.txt");
                w = Open(p); [w dm_debugType:@"mine "];
                if (k == 1) { dispatch_semaphore_t h = dispatch_semaphore_create(0); gHang = h; [w dm_save]; Pump(0.2); swap(dir); gHang = nil; dispatch_semaphore_signal(h); PumpUntil(5, ^BOOL { return [Text(away) isEqualToString:@"mine old"]; }); }
                else { if (k == 2) unlink(p.fileSystemRepresentation); swap(dir); [w dm_save]; PumpUntil(2, ^BOOL { return [Text(away) isEqualToString:@"mine old"]; }); }
                Check([Text(other) isEqualToString:@"old"] && [[NSFileManager defaultManager] contentsOfDirectoryAtPath:there error:nil].count == 1 && (k == 2 || [Text(away) isEqualToString:@"mine old"]),
                      [NSString stringWithFormat:@"the folder swapped for a link %s: the file of that name where it leads is as it was", k == 0 ? "before a save" : k == 1 ? "in the middle of a save" : "and the file itself deleted"]);
                if (k == 2) { [w close]; Pump(0.6); Check(Shown() == w && [Asks(w) containsString:@"no longer there"], @"  ... and the window stays and asks"); Press(w, @"dm_ok"); } else [w close];
                PumpUntil(5, ^BOOL { return !Shown(); });
            }
        }
        // another file takes the name (700): while an earlier save is written, and while this one is
        for (int k = 0; k < 2; k++) {
            NSString *dir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"t%d", k]], *moved = [dir stringByAppendingPathComponent:@"moved.txt"]; p = File(dir, @"s.txt"); void (^taken)(void) = ^{ rename(p.fileSystemRepresentation, moved.fileSystemRepresentation); [@"another file" writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; };
            w = Open(p); [w dm_debugType:@"mine "]; dispatch_semaphore_t h = dispatch_semaphore_create(0); __block int n = 0;
            if (k == 0) { dispatch_suspend(MSBDTestTextQueue()); [w dm_save]; taken(); dispatch_resume(MSBDTestTextQueue()); } else { gHang = h; [w dm_save]; Pump(0.2); taken(); gHang = nil; dispatch_semaphore_signal(h); } (void)n;
            PumpUntil(5, ^BOOL { return Sheet(w) != nil; });
            Check([Text(p) isEqualToString:@"another file"] && [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil].count == 2, [NSString stringWithFormat:@"another file takes its name %s: that one is as it was", k ? "while it is saved" : "before the save's turn"]);
            Check([Asks(w) containsString:@"couldn't be saved"] && [w.dm_debugState containsString:@"edited 1"], [NSString stringWithFormat:@"  ... and it is said (%@)", Asks(w)]); Press(w, @"dm_ok"); Pump(0.4);
            [w dm_save]; PumpUntil(5, ^BOOL { return [Text(moved) isEqualToString:@"mine old"]; }); Check([Text(moved) isEqualToString:@"mine old"] && [Text(p) isEqualToString:@"another file"], @"  ... the next save finds its own file under its new name");
            [w close]; PumpUntil(5, ^BOOL { return !Shown(); });
        }
        // a folder above it renamed: the file opened again is the same window
        {
            NSString *top = [root stringByAppendingPathComponent:@"up"], *top2 = [root stringByAppendingPathComponent:@"up2"]; p = File([top stringByAppendingPathComponent:@"in"], @"u.txt");
            w = Open(p); [w dm_debugType:@"mine "]; rename(top.fileSystemRepresentation, top2.fileSystemRepresentation); NSString *now = [top2 stringByAppendingPathComponent:@"in/u.txt"];
            MSBDFinderTextWindowOpen(now, nil); Pump(0.5); int windows = 0; for (DMNativeWindow *x in gNativeWindows) windows += [x isKindOfClass:[DMTextWindow class]];
            [w close]; PumpUntil(5, ^BOOL { return !Shown(); });
            Check(windows == 1 && [Text(now) isEqualToString:@"mine old"], [NSString stringWithFormat:@"a folder above it renamed: opened again it is the same window (%d), and its text is saved there", windows]);
        }
        // the disk full, a drive read only, a folder that takes nothing
        p = File([root stringByAppendingPathComponent:@"b"], @"b.txt");
        w = Open(p); [w dm_debugType:@"mine "]; Lock(p, YES); [w close]; Pump(0.6);
        Check(Shown() == w && !w.hidden, @"the save fails as it closes: the window is still there");
        Check([Asks(w) containsString:@"b.txt"] && [Asks(w) containsString:@"couldn't be saved"] && [Asks(w) containsString:@"[Close Without Saving]"] && [Asks(w) containsString:@"[Cancel]"],
              [NSString stringWithFormat:@"  ... and asks: %@", Asks(w)]);
        Check([w.dm_debugState containsString:@"edited 1"] && [w.dm_debugState containsString:@"chars 8"], [NSString stringWithFormat:@"  ... with the text in it (%@)", w.dm_debugState]);
        Press(w, @"dm_cancel"); Pump(0.4);
        Check(Shown() == w && !Sheet(w), @"  ... Cancel: it stays");
        Pump(1.0); Check(!Sheet(w), @"  ... and the save after the last key, a second later, does not ask once more");
        [w close]; Pump(0.6);
        Check(Shown() == w && [Asks(w) containsString:@"Close Without Saving"], @"  ... closed again, still nothing to save to: asked again");
        Lock(p, NO); [w close]; gone = PumpUntil(5, ^BOOL { return !Shown(); });
        Check(gone && [Text(p) isEqualToString:@"mine old"], [NSString stringWithFormat:@"  ... the place takes it again: closed, and the file has it (\"%@\")", Text(p)]);

        p = File([root stringByAppendingPathComponent:@"c"], @"c.txt");
        w = Open(p); [w dm_debugType:@"mine "]; Lock(p, YES); [w close]; Pump(0.6);
        Press(w, @"dm_ok"); gone = PumpUntil(5, ^BOOL { return !Shown(); }); Lock(p, NO);
        Check(gone && [Text(p) isEqualToString:@"old"], @"Close Without Saving: it goes, the file is as it was");

        p = File([root stringByAppendingPathComponent:@"d"], @"d.txt");
        w = Open(p); [w dm_debugType:@"mine "]; Lock(p, YES); [w dm_save]; [w close]; Pump(0.6);
        Check(Shown() == w && [Asks(w) containsString:@"Close Without Saving"], @"closed while its own save was being written, and that one fails: it stays and asks");
        Lock(p, NO); [w close]; PumpUntil(5, ^BOOL { return !Shown(); });

        p = File([root stringByAppendingPathComponent:@"e"], @"e.txt");
        w = Open(p); [w dm_debugType:@"mine "]; unlink(p.fileSystemRepresentation); [w close]; Pump(0.6);
        Check(Shown() == w && [Asks(w) containsString:@"no longer there"] && [w.dm_debugState containsString:@"chars 8"], [NSString stringWithFormat:@"the file deleted, or its drive pulled out: it stays and asks (%@)", Asks(w)]);
        Press(w, @"dm_ok"); gone = PumpUntil(5, ^BOOL { return !Shown(); });
        Check(gone && access(p.fileSystemRepresentation, F_OK) != 0, @"  ... Close Without Saving: it goes, and makes no file where it was");

        // Finder switched off in Settings (its own code, 672): every window of its goes, this one with its text in the file; it stays and asks when that fails
        extern int gMSBDTestFinderPrefOverride;
        void (^Finder)(BOOL) = ^(BOOL on) { gMSBDTestFinderPrefOverride = on; MSBDFinderApplyPref(); };
        DMTextWindow *(^First)(NSString *) = ^DMTextWindow *(NSString *path) { DMTextWindow *t = Open(path); [t dm_debugType:@"mine "]; return t; };
        BOOL (^There)(DMTextWindow *) = ^BOOL(DMTextWindow *t) {   // (on the screen, in front, and its buttons take a tap)
            UIView *hit = MSBDNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), [t convertPoint:CGPointMake(CGRectGetMidX(t.bounds), CGRectGetMidY(t.bounds)) toView:gNativeLayer], nil); return Shown() == t && !t.hidden && !gNativeLayer.hidden && gNativeActive == t && [hit isDescendantOfView:t];
        };
        Finder(YES);
        p = File([root stringByAppendingPathComponent:@"f0"], @"f0.txt");
        w = First(p); Finder(NO); gone = PumpUntil(5, ^BOOL { return !Shown() && !w.superview && [Text(p) isEqualToString:@"mine old"]; });
        Check(gone && [Text(p) isEqualToString:@"mine old"], [NSString stringWithFormat:@"Finder switched off with typing not saved yet: the window goes, and the file has it (\"%@\")", Text(p)]);
        Finder(YES);
        p = File([root stringByAppendingPathComponent:@"f"], @"f.txt");
        w = First(p); Lock(p, YES); MSBDNativeStepBack(@"the test"); Finder(NO); Pump(0.6);   // (Settings is in front as the switch is turned)
        Check(There(w) && [Asks(w) containsString:@"Close Without Saving"], [NSString stringWithFormat:@"Finder switched off, and the save fails: the window comes forward and asks (%@)", Asks(w)]);
        Lock(p, NO); [w close]; PumpUntil(5, ^BOOL { return !Shown(); });
        Finder(YES);
        p = File([root stringByAppendingPathComponent:@"f2"], @"f2.txt");
        w = First(p); unlink(p.fileSystemRepresentation); MSBDNativeStepBack(@"the test"); Finder(NO); Pump(0.6);
        Check(There(w) && [Asks(w) containsString:@"Close Without Saving"], [NSString stringWithFormat:@"Finder switched off with the file deleted: the window comes forward and asks (%@)", Asks(w)]);
        Press(w, @"dm_cancel"); Pump(0.4); Check(There(w), @"  ... Cancel: it stays, and can still be used");
        [w close]; Pump(0.4); Press(w, @"dm_ok"); gone = PumpUntil(5, ^BOOL { return !Shown() && !w.superview; });
        Check(gone && gNativeLayer.hidden, @"  ... Close Without Saving: it goes, nothing of it is left on the screen");
        Finder(YES);
        // (a window of ours that is not Finder's stays; behind the apps, it does not come forward)
        DMNativeWindow *am = [[DMNativeWindow alloc] initWithTitle:@"Activity Monitor" frame:CGRectMake(50, 50, 400, 300)]; am.appName = @"Activity Monitor"; [am show]; MSBDNativeStepBack(@"the test");   // (a plain window that calls itself Finder is one of Finder's questions)
        w = Open(p = File([root stringByAppendingPathComponent:@"f3"], @"f3.txt")); MSBDNativeStepBack(@"the test"); Finder(NO); PumpUntil(5, ^BOOL { return !Shown(); }); Pump(0.3);
        Check(!Shown() && [gNativeWindows containsObject:am] && !gNativeActive, @"Finder switched off with Activity Monitor behind the apps: Activity Monitor stays, and stays behind them, as before");
        [am close]; Finder(YES); Pump(0.3);

        // a save that hangs
        p = File([root stringByAppendingPathComponent:@"g"], @"g.txt");
        w = Open(p); [w dm_debugType:@"mine "]; gHang = dispatch_semaphore_create(0); [w close]; Pump(0.5);
        Check(Shown() == w, @"a save that hangs: the window waits for it");
        [w close]; Pump(0.1); Check(Shown() == w, @"  ... a second press right after changes nothing");
        Pump(3.0); [w close]; Check(!Shown(), @"  ... closed again 3 s later: it goes, never a window that cannot be closed");
        dispatch_semaphore_signal(gHang); PumpUntil(5, ^BOOL { return [Text(p) isEqualToString:@"mine old"]; });
        Check([Text(p) isEqualToString:@"mine old"], @"  ... and the save still ends in the file");
        p = File([root stringByAppendingPathComponent:@"h"], @"h.txt"); gHang = nil;
        w = Open(p); [w dm_debugType:@"mine "]; gHang = dispatch_semaphore_create(0); [w close]; [w show]; dispatch_semaphore_signal(gHang); Pump(0.6);
        Check(Shown() == w && [Text(p) isEqualToString:@"mine old"], @"opened again while its close waited: it stays, saved");
        gHang = nil; [w close]; PumpUntil(5, ^BOOL { return !Shown(); });

        // a link
        p = File([root stringByAppendingPathComponent:@"real"], @"real.txt");
        NSString *l = [root stringByAppendingPathComponent:@"link.txt"]; symlink("real/real.txt", l.fileSystemRepresentation);
        w = Open(l); [w dm_debugType:@"mine "]; [w close]; gone = PumpUntil(5, ^BOOL { return !Shown(); });
        struct stat st; BOOL still = lstat(l.fileSystemRepresentation, &st) == 0 && S_ISLNK(st.st_mode);
        Check(gone && still && [Text(p) isEqualToString:@"mine old"], [NSString stringWithFormat:@"a link opened, typed in and closed: the real file has it (\"%@\"), the link is still a link (%d)", Text(p), still]);
        printf(gFail ? "test-textclose: %d FAILED\n" : "test-textclose: all pass\n", gFail);
        return gFail ? 1 : 0;
    }
}
