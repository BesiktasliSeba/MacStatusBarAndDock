// Mac test of common/BannerActions.h (the button at the right end of a Mac banner, 1.9.6): which button, whether the text is shown, when a banner
// keeps a touch, where its menu hangs and how wide it is, what can be sent, the mute dates and the link to an app's notification settings.
#import <Foundation/Foundation.h>
#include BANNERACTIONS_H
static int bad = 0;
#define CHECK(name, cond) do { if (cond) printf("PASS  %s\n", name); else { printf("FAIL  %s\n", name); bad = 1; } } while (0)
static NSDate *At(NSCalendar *c, int y, int mo, int d, int h, int mi) {
    NSDateComponents *x = [NSDateComponents new]; x.year = y; x.month = mo; x.day = d; x.hour = h; x.minute = mi;
    return [c dateFromComponents:x];
}
int main(void) { @autoreleasepool {
    CHECK("one action: its name is on the button", MSBDBannerButton(1, 1, 0, 40) == kMSBDBannerButtonOne && MSBDBannerButton(1, 1, 0, kMSBDBannerOneTitleMax) == kMSBDBannerButtonOne);
    CHECK("one action and more to see than the banner has: Options, with Show in its menu", MSBDBannerButton(1, 1, 1, 40) == kMSBDBannerButtonOptions);
    CHECK("the second click of a double one runs nothing, a later one does", !MSBDBannerRanJustNow(-1) && MSBDBannerRanJustNow(0) && MSBDBannerRanJustNow(0.4) && !MSBDBannerRanJustNow(kMSBDBannerRunGap));
    CHECK("one action with a long name: Options, the name whole in the menu", MSBDBannerButton(1, 1, 0, kMSBDBannerOneTitleMax + 1) == kMSBDBannerButtonOptions);
    CHECK("two and more: Options", MSBDBannerButton(2, 1, 0, 0) == kMSBDBannerButtonOptions && MSBDBannerButton(7, 1, 1, 0) == kMSBDBannerButtonOptions);
    CHECK("no action: Show, whatever is known of the larger view (828: an app's own view there is told by nothing)", MSBDBannerButton(0, 1, 1, 0) == kMSBDBannerButtonShow && MSBDBannerButton(0, 1, 0, 0) == kMSBDBannerButtonShow);
    CHECK("a hidden preview: only Show, whatever the actions are", MSBDBannerButton(0, 0, 0, 0) == kMSBDBannerButtonShow && MSBDBannerButton(1, 0, 0, 40) == kMSBDBannerButtonShow && MSBDBannerButton(3, 0, 1, 0) == kMSBDBannerButtonShow);
    CHECK("previews always: shown, locked or not", MSBDBannerContentShown(0, 0, 0) && MSBDBannerContentShown(0, 1, 0) && MSBDBannerContentShown(0, -1, 0));
    CHECK("previews when unlocked: only on an unlocked iPad, not when that is not known", MSBDBannerContentShown(1, 1, 0) && !MSBDBannerContentShown(1, 0, 0) && !MSBDBannerContentShown(1, -1, 0));
    CHECK("previews never, or a setting not known: hidden", !MSBDBannerContentShown(2, 1, 0) && !MSBDBannerContentShown(-1, 1, 0) && !MSBDBannerContentShown(7, 1, 0));
    CHECK("an app locked with Face ID: hidden", !MSBDBannerContentShown(0, 1, 1) && !MSBDBannerContentShown(1, 1, 1));
    CHECK("a banner keeps a touch while its menu is open or a reply is typed", MSBDBannerKeepsTouch(1, 0, -1) && MSBDBannerKeepsTouch(0, 1, -1) && MSBDBannerKeepsTouch(0, 1, 100));
    CHECK("... and the secondary click that opens its rows, not the click after it", MSBDBannerKeepsTouch(0, 0, 0) && MSBDBannerKeepsTouch(0, 0, 0.3) && !MSBDBannerKeepsTouch(0, 0, kMSBDBannerSecondaryGap));
    CHECK("a plain click is iPadOS's", !MSBDBannerKeepsTouch(0, 0, -1) && !MSBDBannerKeepsTouch(0, 0, 5));
    CHECK("the menu's right edge at the button's; the left one in a right-to-left language", MSBDBannerMenuX(1100, 1176, 230, 1194, 0) == 946 && MSBDBannerMenuX(18, 90, 230, 1194, 1) == 18);
    CHECK("the menu whole on the screen, at both ends", MSBDBannerMenuX(1150, 1194, 230, 1194, 0) == 958 && MSBDBannerMenuX(2, 60, 230, 1194, 0) == 6 && MSBDBannerMenuX(1100, 1176, 230, 1194, 1) == 958);
    CHECK("the menu is as wide as its longest name, between a menu's width and the banner's", MSBDBannerMenuWidth(50, 230, 360) == 230 && MSBDBannerMenuWidth(250, 230, 360) == 282 && MSBDBannerMenuWidth(900, 230, 360) == 360 && MSBDBannerMenuWidth(900, 380, 360) == 380);
    CHECK("nothing but spaces cannot be sent; anything else can", !MSBDBannerCanSend(@"") && !MSBDBannerCanSend(nil) && !MSBDBannerCanSend(@"  \n ") && MSBDBannerCanSend(@" a ") && MSBDBannerCanSend(@"👍"));
    NSCalendar *c = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian]; c.timeZone = [NSTimeZone timeZoneWithName:@"Europe/Zurich"];
    NSDate *noon = At(c, 2026, 12, 24, 12, 30);
    CHECK("Mute for 1 Hour ends one hour on", [MSBDBannerMuteUntil(NO, noon, c) timeIntervalSinceDate:noon] == 3600.0);
    CHECK("Mute for Today ends at midnight", [MSBDBannerMuteUntil(YES, noon, c) isEqualToDate:At(c, 2026, 12, 25, 0, 0)] && [MSBDBannerMuteUntil(YES, At(c, 2026, 12, 31, 23, 59), c) isEqualToDate:At(c, 2027, 1, 1, 0, 0)]);
    CHECK("... also on the days with 23 and 25 hours", [MSBDBannerMuteUntil(YES, At(c, 2026, 3, 29, 1, 0), c) isEqualToDate:At(c, 2026, 3, 30, 0, 0)] && [MSBDBannerMuteUntil(YES, At(c, 2026, 10, 25, 1, 0), c) isEqualToDate:At(c, 2026, 10, 26, 0, 0)]);
    CHECK("the link to an app's notification settings", [MSBDBannerSettingsLink(@"com.apple.tips") isEqualToString:@"prefs:root=NOTIFICATIONS_ID&path=com.apple.tips"] && [MSBDBannerSettingsLink(@"a&b=c d/e") isEqualToString:@"prefs:root=NOTIFICATIONS_ID&path=a%26b%3Dc%20d%2Fe"] && !MSBDBannerSettingsLink(@""));
} return bad; }
