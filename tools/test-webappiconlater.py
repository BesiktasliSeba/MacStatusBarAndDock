# test-webappiconlater.py -- the wiring checks of tools/test-webappiconlater.sh (291d, F-A): a web app's new icon is registered only once the app
# has ended. Arguments: MSBDForceQuit.x, MSBDWebAppDock.m, MSBWebAppsController.m, WebAppRecord.h (the real files, or a made-to-fail copy of one).
import re, sys

fq, wd, st, rh = (open(p).read() for p in sys.argv[1:5])
fails = 0


def check(cond, what):
    global fails
    if not cond:
        fails += 1
        print("FAIL  " + what)


def body(src, start, end):   # the text from `start` up to the next `end` (a function's body as these files lay them out)
    i = src.find(start)
    if i < 0:
        return ""
    j = src.find(end, i + len(start))
    return src[i:j if j >= 0 else len(src)]


# SpringBoard's exit callback (every end passes it, every engine and none) asks for a web app's icon once the app has ended
exitcb = body(fq, "- (void)_didExitWithContext:(id)context {", "%end")
check("DMNoteAppExit(" in exitcb, "wiring: SpringBoard's exit callback does not note the end (DMNoteAppExit)")
note = body(fq, "static void DMNoteAppExit(NSString *bid, id context) {", "static void DMNoteAppQuitting(")
k_log, k_ask = note.find("[switchergc] %@ ended"), note.find('if ([b hasPrefix:@"local.webapp."]) MSBDWebAppSiteIconNoteEnded(b);')
check(k_ask > k_log >= 0 and note.find("};", k_ask) > k_ask, "wiring: DMNoteAppExit's note does not ask for a web app's icon after its end")
check("void MSBDWebAppSiteIconNoteEnded(NSString *bundleID);" in fq, "wiring: MSBDForceQuit.x does not declare MSBDWebAppSiteIconNoteEnded")

# MSBDWebAppDock.m: at the end, "pending" when the bundle has the mark, else the site's icon as at leaving the front
ended = body(wd, "void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {", "\n}")
# (332, review 329 307-F2: an app a Home Screen Delete is removing asks nothing at its end)
check("if (MSBDWebAppIsID(bundleID) && !MSBDWebAppHomeDeleting(bundleID) && !WDAskPending(bundleID, 0)) MSBDWebAppSiteIconNoteLeft(bundleID);" in ended,
      "the end: not 'pending' first, then the site's icon")
pend = body(wd, "static BOOL WDAskPending(NSString *bundleID, int tries) {", "\n}")
k_mark = pend.find("kMSBDWebAppIconPendingFile].fileSystemRepresentation, &st) != 0) return NO;")
k_ask = pend.find('WDAskIcon(bundleID, @"pending")')
check(0 <= k_mark < k_ask, "'pending' asked without the bundle's mark")
check("else if (tries >= 10)" in pend and re.search(r"dispatch_after\(dispatch_time\(DISPATCH_TIME_NOW, 2 \* NSEC_PER_SEC\), dispatch_get_main_queue\(\), \^\{ WDAskPending\(bundleID, tries \+ 1\); \}\);", pend),
      "the 'pending' ask while another request waits: not every 2 s for at most 10 tries")
left = body(wd, "void MSBDWebAppSiteIconNoteLeft(NSString *bundleID) {", "\n}")
check('if (!WDAskIcon(bundleID, @"site-auto"))' in left, "leaving the front no longer asks for the site's icon")
# (307: WDAskIcon asks through MSBDWebAppAsk, the one request place's writer the icon menus' Rename and Delete App use too)
ask = body(wd, 'NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) {\n', "\n}")
check("if (MSBDAskedWaiting(kMSBDAskWebApp)) return nil;" in ask
      and 'static BOOL WDAskIcon(NSString *bundleID, NSString *from) { return MSBDWebAppAsk(@"icon", @{ @"app": bundleID, @"from": from }) != nil; }' in wd,
      "WDAskIcon: not one request at a time, or not the asked source")
check(wd.count("void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {}") == 1, "the held build (no Web Apps) has no MSBDWebAppSiteIconNoteEnded")

# Settings: an icon changed while the app runs says when it shows
check(re.search(r'else if \(\[line hasPrefix:@"ok later"\]\) MSBWAAlert\(me, TX\(@"The new icon is saved"\), .*once it has closed', st) is not None,
      "Settings: no note when the new icon waits for the app to close")

# the record: the mark's name and the "pending" source
check('#define kMSBDWebAppIconPendingFile "WebAppIcon.pending"' in rh, "WebAppRecord.h: the pending mark's name changed (test-webapptool.py checks WebAppIcon.pending)")
check('[args0[@"from"] isEqual:@"pending"]' in rh, "WebAppRecord.h: the request 'pending' is refused")

print("test-webappiconlater: wiring %s" % ("PASS" if not fails else "FAILED (%d)" % fails))
sys.exit(1 if fails else 0)
