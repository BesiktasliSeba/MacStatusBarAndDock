// BannerActions.h -- what the button at the right end of a Mac banner is, and the numbers of its menu and reply field (statusbar/MSBDControlCenterToday.x
// DMBannerHelper; 1.9.6). As on a Mac: a notification with one action has its name on the button ("Reply"), one with several has "Options" and
// they are in its menu, with "Show" last: iPadOS's larger view may have more than can be told here (an app's own view, 828). Plain C (the mute dates:
// Foundation), so the Mac test (tools/test-banneractions.sh) runs these very rules.
#pragma once

enum { kMSBDBannerButtonNone = 0, kMSBDBannerButtonShow, kMSBDBannerButtonOne, kMSBDBannerButtonOptions };
#define kMSBDBannerOneTitleMax 132.0   // pt: a single action's name up to this wide is on the button; a longer one is read whole in the menu
#define kMSBDBannerReplyHeight 40.0    // pt the banner grows by for the reply field: the field, and the space under it
#define kMSBDBannerReplyFieldH 28.0
#define kMSBDBannerMenuMax 540.0       // pt: the menu is as wide as its longest name needs, up to this
#define kMSBDBannerSecondaryGap 0.6    // s after a secondary click in which the same click opens neither the app nor iPadOS's larger view
#define kMSBDBannerRunGap 1.5          // s after an action's click in which another click on the same banner runs nothing: the banner is on its way out
#define kMSBDBannerReadGap 0.7         // s after an app has put another notification into the banner in which a click runs none of its actions: nobody has read it yet
#define kMSBDBannerWordsWait 30.0      // s a banner with unsent words stays held (no other one comes) once nobody types in it any more

// Which button. contentShown: iPadOS shows this notification's text now (Show Previews, the iPad unlocked, the app not locked): if not, the names of
// its actions are not shown either, and only "Show" is there -- iPadOS's own larger view, which asks for the unlock itself. moreToSee: the larger
// view has more than the banner (a picture, text that does not fit). oneTitleWidth: how wide the only action's name is.
static inline int MSBDBannerButton(int actions, int contentShown, int moreToSee, double oneTitleWidth) {
    if (!contentShown) return kMSBDBannerButtonShow;
    if (actions <= 0) return kMSBDBannerButtonShow;   // (up to 1.9.5.2 the button was always there and led to the larger view)
    if (actions == 1 && !moreToSee && oneTitleWidth <= kMSBDBannerOneTitleMax) return kMSBDBannerButtonOne;
    return kMSBDBannerButtonOptions;
}
// A second click of a double one: an action was run this many seconds ago (negative: none yet), after which its banner goes. One click, one action.
static inline int MSBDBannerRanJustNow(double sinceRun) { return sinceRun >= 0.0 && sinceRun < kMSBDBannerRunGap; }
// Is the text shown? setting: iPadOS's own for the notification (NCNotificationOptions contentPreviewSetting: 0 always, 1 when unlocked, 2 never),
// unlocked: 1 yes, 0 no, -1 not known. Anything not known counts as hidden.
static inline int MSBDBannerContentShown(long long setting, int unlocked, int appLocked) {
    if (appLocked) return 0;
    return setting == 0 || (setting == 1 && unlocked == 1);
}
// Does the banner keep a tap, a click or a swipe from iPadOS (the app would open, or the larger view)? While its menu is open or a reply is typed, and
// for the click that has just opened its menu of rows (sinceSecondary: seconds since that click went down; negative: none yet).
static inline int MSBDBannerKeepsTouch(int menuOpen, int replyOpen, double sinceSecondary) {
    return menuOpen || replyOpen || (sinceSecondary >= 0.0 && sinceSecondary < kMSBDBannerSecondaryGap);
}
// Where the menu hangs under its button (x, in a host w wide): its right edge at the button's, its left one in a right-to-left language; always whole on
// the screen.
static inline double MSBDBannerMenuX(double buttonMinX, double buttonMaxX, double menuW, double hostW, int rtl) {
    double x = rtl ? buttonMinX : buttonMaxX - menuW, most = hostW - menuW - 6.0;
    if (x > most) x = most;
    return x < 6.0 ? 6.0 : x;
}
// The menu's width: as wide as its longest name needs (16 pt at each side), never narrower than our menus are, never wider than `most`.
static inline double MSBDBannerMenuWidth(double longestName, double normal, double most) {
    double w = longestName + 32.0;
    if (w < normal) w = normal;
    return w > most ? (most > normal ? most : normal) : w;
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
// Something to send: not only spaces and line ends. What is sent is the text as typed.
static inline BOOL MSBDBannerCanSend(NSString *text) {
    return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0;
}
// Until when: one hour from now, or the end of today (the start of tomorrow, by the calendar: a day of 23 or 25 hours too).
static inline NSDate *MSBDBannerMuteUntil(BOOL today, NSDate *now, NSCalendar *cal) {
    if (!today) return [now dateByAddingTimeInterval:3600.0];
    return [cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:[cal startOfDayForDate:now] options:0];
}
// Settings' link to one app's notification page; nil without an id.
static inline NSString *MSBDBannerSettingsLink(NSString *section) {
    if (!section.length) return nil;
    NSMutableCharacterSet *ok = [[NSCharacterSet alphanumericCharacterSet] mutableCopy]; [ok addCharactersInString:@".-_"];
    return [@"prefs:root=NOTIFICATIONS_ID&path=" stringByAppendingString:[section stringByAddingPercentEncodingWithAllowedCharacters:ok]];
}
#endif
