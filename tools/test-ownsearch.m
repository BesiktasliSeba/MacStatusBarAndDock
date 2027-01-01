// test-ownsearch.m: our own pages in the Settings search of iPadOS 15 to 17, typed in English and in Chinese (1229). Built and run by
// tools/test-ownsearch.sh: the index as macsettings/TweakSearch.x builds it (our pages' list and its lines for the pages of the sidebar are cut from the
// sources), over our pages' own plists, said in Settings' language by the table of the package, and matched as the search matches. On these versions the
// matches go to Apple's results as items of their own, also when Apple has none (TweakSearch.x MTSMerge, MTSCompleted; test-searchown.sh).
// arguments: en | zh, the folder with the two bundles
#import <Foundation/Foundation.h>
#import "TweakIndex.h"
static NSString *kMTSBundleDir;
static BOOL gDevices = YES;
static BOOL MSPointerDeviceAttached(void) { return gDevices; }
static BOOL MSKeyboardAttached(void) { return gDevices; }
static BOOL MSBDG18Root(void) { return NO; }
static int fails = 0, checks = 0;
int main(int argc, char **argv) {
    @autoreleasepool {
        [NSUserDefaults standardUserDefaults];
        BOOL zh = argc > 1 && strcmp(argv[1], "zh") == 0;
        kMTSBundleDir = @(argv[2]);
        MTIConfig *c = [MTIConfig new];
        c.languages = [NSLocale preferredLanguages]; c.maxPerPane = 400; c.maxTotal = 6000; c.plDirs = @[];
#include "own.inc"
        NSMutableArray *x = [NSMutableArray arrayWithObject:@{@"id": @"SSH_TOGGLE", @"title": @"SSH"}];
#include "extras.inc"
        c.extras = x;
        NSArray<MTIEntry *> *all = MTIBuild(c), *shown = MSBDTextsOn() ? MTISpoken(all, ^NSString *(NSString *english) { return TX(english); }) : all;
        if (zh != MSBDTextsOn() || all.count < 100) { printf("FAIL not in the language asked for, or no index (%lu rows)\n", (unsigned long)all.count); return 1; }
        // (word typed, the page it has to find; "": no page of ours)
        NSMutableArray *rows = [NSMutableArray arrayWithArray:@[@[@"Dock", @"Dock"], @[@"Key", @"Keyboard"], @[@"Status Bar", @"Status Bar"], @[@"Desktop", @"Desktop"], @[@"Optimize", @"Optimize Performance"], @[@"Siri", @""], @[@"xyzzy", @""]]];
        if (zh) [rows addObjectsFromArray:@[@[@"程序坞", @"Dock"], @[@"状态栏", @"Status Bar"], @[@"桌面", @"Desktop"], @[@"序坞", @"Dock"], @[@"状态", @"Status Bar"], @[@"键盘", @"Keyboard"], @[@"chengxuwu", @""]]];
        // (since the Web Apps page is in the index)
        BOOL web = NO; for (MTIEntry *e in all) if ([e.paneID isEqualToString:@"MAC_WEB_APPS"]) web = YES;
        if (web) [rows addObjectsFromArray:@[@[@"Web Apps", @"Web Apps"], @[@"Web", @"Web Apps"], @[@"Web A", @"Web Apps"], @[@"Apps", @"Web Apps"]]];
        if (web && zh) [rows addObjectsFromArray:@[@[@"网页应用", @"Web Apps"], @[@"页应", @"Web Apps"]]];
        for (NSArray<NSString *> *r in rows) {
            NSArray<MTIEntry *> *hits = MTIMatch(shown, r[0], 0);
            NSMutableArray *pages = [NSMutableArray array];
            for (MTIEntry *e in hits) if (e.depth == 1 && ![e.paneID isEqualToString:@"ROOT"]) [pages addObject:e.title];
            BOOL ok = r[1].length ? [pages filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF == %@", TX(r[1])]].count == 1 : pages.count == 0;
            checks++; if (!ok) fails++;
            printf("%s  %-10s -> %s (%lu rows of ours)\n", ok ? "ok  " : "FAIL", r[0].UTF8String, pages.count ? [pages componentsJoinedByString:@", "].UTF8String : "no page", (unsigned long)hits.count);
        }
        printf("%s: %d words, %d wrong (%s)%s\n", fails ? "FAIL" : "PASS", checks, fails, zh ? "Chinese" : "English", web ? "" : " -- the Web Apps page is not in this index");
    }
    return fails ? 1 : 0;
}
