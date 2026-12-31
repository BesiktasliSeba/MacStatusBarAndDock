# test-webappiconshown.py -- the wiring checks of tools/test-webappiconshown.sh (291e: NF-1 new icon shown at once, NF-2b Settings' Open waits for
# the real outcome, NF-4 no registration asked for an app being deleted). Arguments: webapps/helper/main.m, MSBDWebAppDock.m, MSBDCoreInit.x,
# MSBWebAppsController.m, WebAppRecord.h (the real files, or a made-to-fail copy of one).
import re, sys

tm, wd, ci, st, rh = (open(p).read() for p in sys.argv[1:6])
fails = 0


def check(cond, what):
    global fails
    if not cond:
        fails += 1
        print("FAIL  " + what)


def body(src, start, end):   # the text from `start` up to the next `end`
    i = src.find(start)
    if i < 0:
        return ""
    j = src.find(end, i + len(start))
    return src[i:j if j >= 0 else len(src)]


# ---- NF-1, the tool: SpringBoard told after each registration with a new icon, never while the app runs ----
note = body(tm, "static void IconShownNote(NSString *appID) {", "\n}")
check("MSBDWebAppIDToState(appID)" in note and "notify_set_state(t, v);" in note and "notify_post(kMSBDWebAppIconShownName);" in note
      and note.find("notify_set_state(t, v);") < note.find("notify_post(kMSBDWebAppIconShownName);"),
      "the tool's note: not the app's id as the state, set before the post")
icon = body(tm, "static NSString *Icon(NSString *appID, NSString *src) {", "\nstatic void Answer(")
pend = body(icon, 'if ([src isEqualToString:@"pending"]) {', 'BOOL site = ')
check("        if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }\n" in pend,
      "'pending' (the app has ended): a registration that worked does not tell SpringBoard")
check(pend.find("AppRunsFrom(physical, 3.0)") < pend.find("IconShownNote(appID)"), "'pending': SpringBoard told before the app was found ended")
running = body(icon, "if (AppRunsFrom(physical, 0)) {", 'return @"ok later (the web app is running)";')
check(running != "" and "IconShownNote" not in running, "the app running (ok later): SpringBoard told although nothing was registered")
tail = icon[icon.find('return @"ok later (the web app is running)";\n    }'):]
check("\n    if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }\n" in tail,
      "the app not running: a registration that worked does not tell SpringBoard")
# (307: Rename registers the same way: told only after its own registration worked, never while the app runs)
ren = body(tm, "static NSString *Rename(NSString *appID, NSString *name) {", "\n}\n")
ren_running = body(ren, "    if (AppRunsFrom(physical, 0)) {   // (291d: never registered while it runs)", 'return @"ok later (the web app is running)";')
check(ren_running != "" and "IconShownNote" not in ren_running
      and "\n    int rc = UICache(@\"-p\", physical);\n    if (rc == 0) { unlink(pending.fileSystemRepresentation); IconShownNote(appID); }\n" in ren,
      "307: Rename tells SpringBoard only after a registration that worked, never while the app runs")
check(tm.count("IconShownNote(appID)") == 3, "the tool tells SpringBoard somewhere else too (%d calls)" % tm.count("IconShownNote(appID)"))

# ---- NF-4, the tool: Delete drops a pending mark before it ends the app; a failed delete puts it back ----
rm = body(tm, "static NSString *RemoveOne(NSDictionary *rec, NSString *appID, NSDictionary **recOut, BOOL alsoEngine) {", "\nstatic NSString *Remove(")
k_drop = rm.find("BOOL hadPending = IsRealDir(physical) && Exists(pendingMark) && unlink(pendingMark.fileSystemRepresentation) == 0;")
k_end = rm.find("EndProcessesIn(physical)")
check(0 <= k_drop < k_end, "Delete: the pending mark not dropped before the app is ended (SpringBoard's exit callback asks a registration)")
check("pendingMark = [physical stringByAppendingPathComponent:@kMSBDWebAppIconPendingFile]" in rm, "Delete: not the bundle's own pending mark")
fail = body(rm, "if (Exists(physical) && !DeleteBundle(physical)) {", 'return @"error: The web app can\'t be deleted.";')
check("if (hadPending && IsRealDir(physical) && !WriteFileAtomic(pendingMark" in fail, "a failed delete: the pending mark not put back (its new icon never registered)")

# ---- NF-1, SpringBoard: listening from the first app in front; two reload passes; the front note only for web apps ----
watch = body(wd, "static void WDIconShownWatch(void) {", "\n}\n")
check("notify_register_dispatch(kMSBDWebAppIconShownName," in watch and "MSBDWebAppIDFromState(state)" in watch and "if (appID) WDIconShown(appID);" in watch,
      "SpringBoard: the note does not reach WDIconShown with the named app")
# 291f: IconServices' cached pictures of the app dropped (its own per-app clear, by that exact name) before three reload passes (1, 4, 10 s)
shown = body(wd, "static void WDIconShown(NSString *appID) {", "\n}\n")
check("for (int pass = 0; pass < 3; pass++)" in shown and "(pass == 2 ? 10.0 : pass ? 4.0 : 1.0)" in shown and "WDShowNewIcon(appID, pass);" in shown,
      "SpringBoard: the note does not reload the named app three times (1, 4 and 10 s)")
check('dlsym(RTLD_DEFAULT, "_ISInvalidateCacheEntriesForBundleIdentifier")' in wd and "typedef void (*WDISClearFn)(NSString *);" in wd,
      "SpringBoard: IconServices' per-app clear not looked up by its name (void _ISInvalidateCacheEntriesForBundleIdentifier(NSString *))")
check(wd.count("_ISInvalidateCacheEntriesForBundleIdentifier\")") == 1 and "clear(appID);" in shown and shown.count("clear(") == 1,
      "SpringBoard: IconServices' clear called somewhere else, or not with the app's id")
m = re.search(r"static const double kWDClearWait = ([0-9.]+);", wd)
check(m is not None and 1.0 <= float(m.group(1)) <= 5.0, "SpringBoard: the wait for IconServices' clear is not 1-5 s (%s)" % (m.group(1) if m else "none"))
check("IconServicesAgent" not in wd and "purgeAllCachedImages" not in wd and "ISIconCache clear" not in wd,
      "SpringBoard: more than the one app's cached pictures dropped")
check("if (gWDIconShownToken != NOTIFY_TOKEN_INVALID) return;" in watch, "SpringBoard: listens more than once")
front = body(wd, "void MSBDWebAppDockNoteFront(NSString *bundleID) {", "\n}")
check(front.startswith("void MSBDWebAppDockNoteFront(NSString *bundleID) {\n    WDIconShownWatch();"), "SpringBoard: the first app in front does not start the listening")
k_v, k_ret, k_post = front.find("uint64_t v = MSBDWebAppIDToState(bundleID);"), front.find("    if (!v) return;"), front.find("notify_post(kMSBDWebAppFrontName);")
check(0 <= k_v < k_ret < k_post and front.find("notify_set_state(gWDFrontToken, v);") < k_post, "SpringBoard: the front note not only for a web app, or posted before its state")
show = body(wd, "static void WDShowNewIcon(NSString *bundleID, int pass) {", "\n}\n")
check(show.startswith("static void WDShowNewIcon(NSString *bundleID, int pass) {\n    if (!MSBDWebAppIDIsOurs(bundleID)) return;"), "SpringBoard: reloads an app that is not one of the record's")
win = body(wd, "static NSArray<UIView *> *WDDockWindows(void) {", "\n}")
check('isEqualToString:@"SBFloatingDockWindow"' in win and "connectedScenes" in win, "SpringBoard: not the floating Dock's windows")
check(wd.count("void MSBDWebAppDockNoteFront(NSString *bundleID) {}") == 1, "the held build (no Web Apps) has no MSBDWebAppDockNoteFront")
check("void MSBDWebAppDockNoteFront(NSString *bundleID);" in ci and "    if (frontChanged && bid.length) MSBDWebAppDockNoteFront(bid);" in ci,
      "MSBDCoreInit.x: the front change does not reach MSBDWebAppDockNoteFront")

# ---- NF-2b, Settings: Open waits for the web app in front, the request off the main thread ----
op = body(st, "- (void)msb_open {", "\n}\n")
k_listen = op.find("notify_register_dispatch(kMSBDWebAppFrontName, &tok, dispatch_get_main_queue(),")
k_req = op.find("BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(w, open, appID);")
check(0 <= k_listen < k_req, "Settings' Open: not listening for the app in front before the request")
check(op.find("dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{") < k_req and "dispatch_async(dispatch_get_global_queue(" in op,
      "Settings' Open: the request runs on the main thread")
check('if (v == want) finish(YES, @"in front");' in op, "Settings' Open: the app in front does not count as opened")
check('if (ok) { finish(YES, @"the request answered YES"); return; }' in op and "kMSBDWebAppOpenWait * NSEC_PER_SEC" in op,
      "Settings' Open: a NO is not waited out (kMSBDWebAppOpenWait)")
check("notify_check(since, &posted); notify_get_state(since, &v);" in op and "finish(posted && v == want," in op,
      "Settings' Open: the end of the wait does not count a note held while Settings was in the background")
fin = body(op, "void (^finish)(BOOL, NSString *) = ^(BOOL opened, NSString *how) {", "};")
check("if (settled) return;" in fin and 'if (!opened && me) MSBWAAlert(me, TX(@"The web app can\'t be opened")' in fin, "Settings' Open: the alert not only for an app that did not open, once")
check(op.count("The web app can't be opened") == 2, "Settings' Open: the alert said somewhere else (%d)" % op.count("The web app can't be opened"))

# ---- the names and the wait ----
check('#define kMSBDWebAppIconShownName "com.besiktasliseba.msbd.webapp.iconshown"' in rh and '#define kMSBDWebAppFrontName "com.besiktasliseba.msbd.webapp.front"' in rh,
      "WebAppRecord.h: the notes' names changed (test-webapptool.py reads the icon note)")
m = re.search(r"static const double kMSBDWebAppOpenWait = ([0-9.]+);", rh)
check(m is not None and float(m.group(1)) >= 15.0, "WebAppRecord.h: Settings' Open waits less than Aerial's 12 s side question plus the start (%s)" % (m.group(1) if m else "none"))

print("test-webappiconshown: wiring %s" % ("PASS" if not fails else "FAILED (%d)" % fails))
sys.exit(1 if fails else 0)
