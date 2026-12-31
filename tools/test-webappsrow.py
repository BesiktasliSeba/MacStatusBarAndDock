# test-webappsrow.py -- the wiring checks of tools/test-webappsrow.sh (1.9.0, 291e ADD 1: Web Apps gets its own row in Settings' main list, directly
# under Optimize Performance on 15-17, after it in our group in General on 18; the Status Bar page keeps its Web Apps row only while that row is
# not listed; Web Apps links reach the Web Apps page). Arguments: StatusBarSettingsRow.x, MSBRootListController.m (the real files or a copy).
import re, sys

sr, rl = (open(p).read() for p in sys.argv[1:3])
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


# ---- 15-17: the main list ----
ins = body(sr, "static void InsertWebAppsRow(PSListController *list) {", "\n}")
check("NSArray *ids = MSBDMLIdentifiers(list, [list specifiers]);" in ins and "NSInteger at = MSBDMLWebAppsAnchor(ids);" in ins
      and "if (at == NSNotFound || !detail) return;" in ins and "MSBDMLInsertRow(list, MakeWebAppsRow(detail), at, nil)" in ins
      and ins.find("gWebAppsRowListed = YES;", ins.find("MSBDMLInsertRow")) > 0,
      "the row: not placed by MSBDMLWebAppsAnchor from the identifiers read once (never at NSNotFound: GitHub #27's rule), or not marked listed")
check("if (MSBDMLIndexOf(ids, kWebAppsRowID, NO) != NSNotFound) { gWebAppsRowListed = YES; return; }" in ins, "the row: put in twice")
row = body(sr, "static void InsertRow(PSListController *list) {", "\n}\n")
check(row.count("InsertOptPerfRow(list); InsertWebAppsRow(list);") == 1 and row.count("    InsertOptPerfRow(list);\n    InsertWebAppsRow(list);\n") == 1,
      "InsertRow: the Web Apps row not put in right after Optimize Performance on both of its paths")
check('#define kWebAppsRowID @"MAC_WEB_APPS"' in sr and "[identifier isEqualToString:kWebAppsRowID]" in body(sr, "- (id)specifierForID:(NSString *)identifier {", "%end"),
      "a link asking for the row before the list appeared does not put the rows in (specifierForID)")
check("- (void)viewDidAppear:(BOOL)animated {\n    %orig;\n    InsertRow((PSListController *)self);" in sr, "GitHub #27's guard missing: no second insert once the list has its rows (-viewDidAppear:)")
mk = body(sr, "static PSSpecifier *MakeWebAppsRow(Class detail) {", "\n}")
check('preferenceSpecifierNamed:TX(@"Web Apps")' in mk and "cell:kPSLinkCell" in mk and "MakeWebAppsIcon()" in mk, "the row: not a link row named Web Apps with its icon")
check("MSBDDrawWebAppsIcon(ctx.CGContext, 29.0);" in body(sr, "static UIImage *MakeWebAppsIcon(void) {", "\n}"), "the icon: not common/WebAppsIcon.h's at 29 pt")
check('NSClassFromString(@"MSBWebAppsController")' in body(sr, "static Class WebAppsPage(void) {", "\n"), "the row's page: not the Web Apps page (held: none)")

# ---- 18: our group in General ----
r18 = body(sr, "static void InsertRow18(PSListController *page) {", "\n}\n")
check(r18.count("InsertOptPerfRow18(page); InsertWebAppsRow18(page);") == 1 and r18.count("    InsertOptPerfRow18(page);\n    InsertWebAppsRow18(page);") == 1,
      "18: the Web Apps row not put in after Optimize Performance on both paths")
check("kLockScreenRowID, kOptPerfRowID]);" in body(sr, "static void InsertWebAppsRow18(PSListController *page) {", "\n}"), "18: not after Optimize Performance in our group")
gen = body(sr, "%hook PSGGeneralController", "%end")
check("webApps = !WebAppsPage();" in gen and "isEqualToString:kWebAppsRowID]) webApps = YES;" in gen and "&& lockScreen && webApps && displays == (MSBDDisplayThere() && DisplaysPage() != Nil)) return specs;" in gen,
      "18: General's list is not checked for the Web Apps row")
check("gWebAppsRowListed = WebAppsPage() != Nil;" in body(sr, "static void General18TryInit(void) {", "\n}"), "18: the row not counted as listed with General's group")

# ---- the page request and the exports ----
check('target == 6 ? @"MSBWebAppsController"' in sr and "target == 6 ? kWebAppsRowID" in sr and "target == 5 || target == 6) {" in sr, "the page request: no place 6 (the Web Apps page)")
op = body(sr, 'BOOL MSBDOpenWebAppsRow(void) {', "\n}")
check(op.startswith("BOOL MSBDOpenWebAppsRow(void) {\n    if (MSBDG18Root() || !gWebAppsRowListed || !gRowList) return NO;") and "OpenPage(0, 6);" in op,
      "MSBDOpenWebAppsRow: not the main list's row on 15-17 only")
for name in ("BOOL MSBDOpenWebAppsRow(void)", "BOOL MSBDWebAppsRowListed(void)"):
    check('__attribute__((visibility("default"))) ' + name in sr, "%s not exported (the Status Bar page finds it by name)" % name)
    check('dlsym(RTLD_DEFAULT, "%s")' % name.split()[1].split("(")[0] in rl, "the Status Bar page does not look up %s" % name)

# ---- the Status Bar page ----
blk = body(rl, "if (!MSBWebAppsRowListed()) {   // (1.9.0 WA3: Settings > Web Apps", "#endif")
check('link.identifier = @"WEB_APPS";' in blk, "the Status Bar page: its Web Apps row not kept only while the main list has none (a row twice)")
check(rl.count('link.identifier = @"WEB_APPS";') == 2, "the Status Bar page: a Web Apps row somewhere else")
url = body(rl, '([path isEqualToString:@"WEB_APPS"] || [path hasPrefix:@"WEB_APPS/"])) {', "\n\t}\n")
k_take, k_fwd = url.find("MSBWebAppsTakeLinkPath(path);"), url.find("if (MSBWebAppsRowListed()) dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openWebAppsPage:0]; });")
check(0 <= k_take < k_fwd and 'else dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openRowForPath:@"WEB_APPS" attempt:0]; });' in url,
      "a Web Apps link: not kept for the page, then sent to the Web Apps row's page (or this page's row while it has one)")
pg = body(rl, "- (void)msb_openWebAppsPage:(int)attempt {", "\n}\n")
check("if (attempt == 0 && openRow && openRow())" in pg and 'NSSelectorFromString(@"controllerForSpecifier:")' in pg and "[self showController:(PSViewController *)page animate:NO];" in pg
      and pg.find("BOOL settled =") < pg.find("showController:"), "the Web Apps page from a link: not the row's page first, else pushed once settled")

print("test-webappsrow: wiring %s" % ("PASS" if not fails else "FAILED (%d)" % fails))
sys.exit(1 if fails else 0)
