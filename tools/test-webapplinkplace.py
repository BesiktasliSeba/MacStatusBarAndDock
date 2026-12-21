# test-webapplinkplace.py -- the wiring checks of tools/test-webapplinkplace.sh (291f, 1.9.0 Web Apps: a link's place on the Web Apps page with
# Web Apps' own row in Settings' main list). Arguments: MSBWebAppsController.m, StatusBarSettingsRow.x (the real files, or a made-to-fail copy).
import sys

pg, sr = (open(p).read() for p in sys.argv[1:3])
rl = open(sys.argv[3] if len(sys.argv) > 3 else "../statusbar/macstatusbarprefs/MSBRootListController.m").read()
fails = 0


def check(cond, what):
    global fails
    if not cond:
        fails += 1
        print("FAIL  " + what)


def body(src, start, end):
    i = src.find(start)
    if i < 0:
        return ""
    j = src.find(end, i + len(start))
    return src[i:j if j >= 0 else len(src)]


# ---- the page: a place kept until shown, shown only on screen and settled, a new number per new link, the person's own step ends it ----
take = body(pg, "void MSBWebAppsTakeLinkPath(NSString *path) {", "\n}\n")
check("gMSBWALinkSerial++; gMSBWALinkShown = NO;" in take, "the page: a new link's place is not a new, unshown place")
k_copy = take.find("MSBDWebAppLinkIsCopy(MSBWALinkPlace(), gMSBWALinkCopies, CFAbsoluteTimeGetCurrent() - gMSBWALastLinkAt)) {")
check(0 <= k_copy < take.find("gMSBWALinkSerial++"), "the page: the same link again (its copy) makes a new place, or a new pick after Cancel / Add / Back is dropped (315)")
check("gMSBWALastLinkAt = CFAbsoluteTimeGetCurrent(); gMSBWALinkCopies = 1;" in take and "gMSBWALinkCopies++;" in take[k_copy:k_copy + 200],
      "the page: the link's copies not counted (315: a pick's two copies, then a new pick)")
k_list = take.find('if ([path isKindOfClass:[NSString class]] && [path isEqualToString:@"WEB_APPS"]) {')
check(0 <= k_list < k_copy and 'MSBWALinkEnd(@"the Web Apps list\'s own link"); gMSBWALastLink = nil; gMSBWALinkCopies = 0; return;' in take[k_list:k_copy],
      "the page: the Web Apps list's own link leaves an earlier link's place (315, 310 F1.1.2: the sheet shown again over the list)")
tp = body(pg, "- (void)msb_takeLinkPlace:(int)attempt {", "\n}\n")
check(tp.startswith("- (void)msb_takeLinkPlace:(int)attempt {\n    if (!MSBDWebAppLinkTakes(MSBWALinkStateNow(), _msbLinkShown == gMSBWALinkSerial)) return;"),
      "the page: the place shown without asking the rule (common/WebAppLinkPlace.h), or by the page that showed it")
check("nav.topViewController != MSBSSEntryOf(self, nav) || nav.transitionCoordinator || self.presentedViewController || _adding" in tp and "!self.view.window" in tp
      and "if (attempt < 16) dispatch_after(" in tp and "[ws msb_takeLinkPlace:attempt + 1]" in tp,
      "the page: the place shown while the page is not on screen and settled, or not tried again (16 x 0.25 s)")
# 291h: on top = the stack's top entry is the page's own entry (itself on 15-17, its hosting controller on 18; test-webapplinkstack.sh runs it)
check('#import "MSBSettingsStack.h"' in pg, "the page: its place in Settings' stack read without MSBSettingsStack.h (18's hosted pages)")
k_show = tp.find("_msbLinkShown = serial; gMSBWALinkShown = YES; gMSBWALinkShownAt = CFAbsoluteTimeGetCurrent();")
check(k_show > tp.find("[self tableView:t didSelectRowAtIndexPath:ip];") > 0 and k_show > tp.find("if (!self.presentedViewController) {") > 0,
      "the page: the place counted as shown before it was (the sheet up, the app's page pushed)")
check("gMSBWAPendingApp = nil" not in tp and "gMSBWAPendingAddress = nil" not in tp, "the page: showing the place uses it up (a new page for the same link would show only the list)")
da = body(pg, "- (void)viewDidAppear:(BOOL)animated {", "\n}\n")
check("if (_msbLinkShown && _msbLinkShown == gMSBWALinkSerial && !self.presentedViewController) {" in da
      and '} else MSBWALinkEnd(@"Back to the list");' in da and da.find("MSBWALinkEnd(") < da.find("[self msb_takePending];"),
      "the page: Back to the list from the link's app page does not end the place (it would be shown again)")
# 291g (S7): Settings' own step back for the same link keeps the place and has this page show it again
k_sb = da.find("if (MSBDWebAppLinkSettingsBack(MSBWALinkStateNow(), gMSBWALinkShownAt, gMSBWALinkAgainAt, CFAbsoluteTimeGetCurrent())) {")
check(0 <= k_sb < da.find("_msbLinkShown = 0;") < da.find('} else MSBWALinkEnd(@"Back to the list");'),
      "the page: Settings' own step back for the same link taken for the person's Back (the candidate's S7), or the page not let show it again")
arr = body(pg, "static void MSBWALinkArriving(NSString *url) {", "\n}\n")
check('[root isEqualToString:@"MAC_STATUS_BAR"]' in arr and "[path isEqualToString:gMSBWALastLink]" in arr and "!MSBWALinkPlace()) return;" in arr
      and "gMSBWALinkAgainAt = CFAbsoluteTimeGetCurrent();" in arr and arr.find("return;", arr.find("[path isEqualToString:gMSBWALastLink]")) < arr.find("gMSBWALinkAgainAt = "),
      "the page: any link (another place, another page, no place) noted as the same link again")
check("stringByRemovingPercentEncoding" in arr, "the page: the link's path compared without its escapes")
check("+ (void)msb_linkArriving:(NSString *)url { MSBWALinkArriving(url); }" in pg, "the page: no +msb_linkArriving: for Settings' URL handler")
nl = body(sr, "static void WebAppsNoteLink(NSURL *url) {", "\n}\n")
check('class_getClassMethod(c, sel_registerName("msb_linkArriving:"))' in nl and '!strcmp(method_getTypeEncoding(m), "v24@0:8@16")' in nl,
      "Settings' URL handler: the page told in another shape")
hk = body(sr, "%group WebAppsLinkAgain", "%end\n%end")
check("- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {" in hk
      and 0 <= hk.find("WebAppsNoteLink(url);") < hk.find("%orig;"), "Settings' URL handler: the page told after Settings followed the link (too late), or not at all")
ini = sr[sr.find("%ctor {"):]
check("%init(WebAppsLinkAgain);" in ini and "if (!MSBDG18Root() && app && (MSBDG18Types(app, NSSelectorFromString(@\"processURL:animated:fromSearch:withCompletion:\")" in ini,
      "Settings' URL handler: the note hooked without its types checked, or on 18")
check('handler:^(UIAlertAction *x) { MSBWALinkEnd(@"the sheet\'s Cancel"); }' in pg and 'MSBWALinkEnd(@"the sheet\'s Add");' in pg,
      "the page: the sheet's Add or Cancel does not end the place")
check("+ (int)msb_linkPlaceState { return MSBWALinkStateNow(); }" in pg, "the page: no +msb_linkPlaceState for the row request")
check('#include "../../common/WebAppLinkPlace.h"' in pg, "the page: not the shared rule")

# ---- the row request: place 6 keeps a place just shown, has a waiting one shown, else back to the page ----
op = body(sr, "static void OpenPage(int attempt, uint32_t target) {", "\n}\n")
k_act = op.find("int act = target == 6 ? MSBDWebAppRowAct(WebAppsLinkState()) : MSBDWebAppRowBackToPage;")
k_keep = op.find("if (act == MSBDWebAppRowKeep) {")
k_pop = op.find("[nav popToViewController:pg animated:NO]; }")
check(0 <= k_act < k_keep < k_pop, "the row request: the Web Apps page's link place not asked before going back to the page (it popped the app's page)")
check(op[k_keep:k_pop].count("return;") == 1, "the row request: a place just shown is not left as it is")
# 291h (ADD 1): kept, but the page asked to show it again when what it showed is gone (Settings takes the sheet down for the link's next copy)
check('WebAppsPageCall(pg, "msb_takeAgain"); return; }' in op[k_keep:k_pop], "the row request: a kept place whose sheet Settings took down is never shown again")
ha = body(pg, "- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {", "\n}\n")
check("MSBWebAppsTakeLinkPath(full);" in ha and "[self msb_takeAgain];" in ha and "[super handleURL:url withCompletion:completion];" in ha
      and ha.find("MSBWebAppsTakeLinkPath(full);") < ha.find("[self msb_takeAgain];"),
      "the page: the rest of a link Settings hands to it (a warm Settings) is not its place, or other links do not go on to Settings")
tg = body(pg, "- (void)msb_takeAgain {", "\n}\n")
check("MSBDWebAppLinkShowAgain(MSBWALinkStateNow(), _msbLinkShown && _msbLinkShown == gMSBWALinkSerial, [self msb_placeUp])" in tg and "_msbLinkShown = 0;" in tg
      and tg.rstrip().endswith("[self msb_takeLinkPlace:0];"), "the page: the same link again does not ask the rule (common/WebAppLinkPlace.h MSBDWebAppLinkShowAgain)")
check('else if (act == MSBDWebAppRowTakePlace && WebAppsPageCall(pg, "msb_takePending"))' in op, "the row request: a waiting place on the page shown is not asked of it")
st = body(sr, "static int WebAppsLinkState(void) {", "\n}\n")
check('class_getClassMethod(c, sel_registerName("msb_linkPlaceState"))' in st and '"i16@0:8"' in st and ": MSBDWebAppLinkNone;" in st,
      "the row request: the page's state not asked in exactly its shape (none otherwise)")
call = body(sr, "static BOOL WebAppsPageCall(UIViewController *pg, const char *sel) {", "\n}\n")
check('strcmp(method_getTypeEncoding(m), "v16@0:8")' in call, "the row request: the page's method called in another shape")
check(sr.find("static int WebAppsLinkState(void) {") < sr.find("static void OpenPage(int attempt, uint32_t target) {"), "the row request: the helpers come after their use")

# ---- 291h ADD 3: a repeat of a place still up is left to the page (Settings' URL manager would take the sheet down), and the Status Bar
#      page hands a Web Apps link to the Web Apps page already on top above it ----
rp = body(sr, "%group WebAppsRepeat", "%end\n%end")
k_up = rp.find("if (WebAppsLinkStillUp(url)) {")
k_orig = rp.find("%orig(")   # (the link passes through MovedRowLink before Settings' own handler)
check("%hook PSURLManager" in rp and "- (void)processURL:(NSURL *)url animated:(BOOL)animated fromSearch:(BOOL)fromSearch withCompletion:(id)completion {" in rp
      and 0 <= k_up < rp.find("return;") < k_orig and "if (completion) ((void (^)(void))completion)();" in rp[k_up:k_orig],
      "Settings' URL manager: a repeat of a place still up goes on to Settings (its sheet taken down, 18.5 +4-5 s), or its completion is not called")
su = body(sr, "static BOOL WebAppsLinkStillUp(NSURL *url) {", "\n}\n")
check('class_getClassMethod(c, sel_registerName("msb_linkStillUp:"))' in su and '!strcmp(method_getTypeEncoding(m), "B24@0:8@16")' in su,
      "Settings' URL manager: the page asked in another shape")
check('%init(WebAppsRepeat);' in ini and 'Class um = objc_getClass("PSURLManager");' in ini and ini.count('MSBDG18Types(um, NSSelectorFromString(@"processURL:animated:fromSearch:withCompletion:")') == 2,
      "Settings' URL manager: hooked without its types checked")
check("+ (BOOL)msb_linkStillUp:(NSString *)url {" in pg and "gMSBWALinkShownPage = self;" in pg, "the page: no +msb_linkStillUp:, or the page that showed the place not kept")
su_page = body(pg, "+ (BOOL)msb_linkStillUp:(NSString *)url {", "\n}\n")
check("if (up) gMSBWALinkCopies++;" in su_page, "the page: a copy Settings' URL handler leaves to the page not counted (315: the pick's second copy)")
hu = body(rl, "- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {", "\n}\n")
k_take = hu.find("MSBWebAppsTakeLinkPath(path);")
k_top = hu.find("if ([self msb_webAppsPageOnTopTakes]) { if (completion) ((void (^)(void))completion)(); return; }")
check(0 <= k_take < k_top < hu.find("[weakSelf msb_openWebAppsPage:0]"),
      "the Status Bar page: a Web Apps link while the Web Apps page is on top above it waits for this page to be on top (18.5: the list only)")
ot = body(rl, "- (BOOL)msb_webAppsPageOnTopTakes {", "\n}\n")
check("MSBSSPageIn(nav.topViewController, c)" in ot and 'strcmp(method_getTypeEncoding(m), "v16@0:8")' in ot and 'sel_registerName("msb_takeAgain")' in ot,
      "the Status Bar page: the Web Apps page on top not found inside 18's hosting controller, or asked in another shape")
print("test-webapplinkplace: wiring %s" % ("PASS" if not fails else "FAILED (%d)" % fails))
sys.exit(1 if fails else 0)
