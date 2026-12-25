#!/bin/bash
# test-webapphome332.sh: 332 (Gemini's review 329 of 307, checked against the code): Web Apps' Home Screen Delete App / Rename on the 1.9.0.1
# line after 314 and 316. Site checks of the real sources (the code's shape: these paths run in SpringBoard and Settings, not on the Mac), then
# made-to-fail copies, each of which must fail. On 307 as merged onto the line (3c8e2ff1) the checks fail (F1 and the others are not there).
#  F1  SpringBoard's wait reads the request's own answer file (314 S5, MSBDWebAppAnswerPath), never 1.9.0's one file, which only gets deleted now;
#      no reader of that file anywhere in SpringBoard's or Settings' code.
#  F2  an app whose Delete runs gets no icon request from its end or its leaving the front (MSBDWebAppHomeDeleting in both).
#  F3  one Delete of an app at a time: a second request while it runs is Cancel at once (before any assertion), the set cleared at the answer.
#  F5  a notice that is not the person's own step waits while locked / covered / another alert is up (WHNotice); WHSay only from it and from
#      the Rename field's own refusal.
#  F6  the start (WHStart) listens for the tool's registrations (MSBDWebAppDockWatchIcons): with Use Stock Status Bar nothing else starts it.
#  F7  Settings' web app page: while the delete runs, no other request of the page (rename, set, icon) and no second delete.
#  F8  the uninstall completion gets the callouts' assertion for a delete only (else nil and given back here), as SpringBoard's own request.
set -u
cd "$(dirname "$0")/.." || exit 1
SELF="$(pwd)/tools/$(basename "$0")"
H=${T332_HOME:-statusbar/MSBDWebAppHome.m}; D=${T332_DOCK:-statusbar/MSBDWebAppDock.m}; S=${T332_PREFS:-statusbar/macstatusbarprefs/MSBWebAppsController.m}
q=${T332_QUIET:-}
rc=0
say() { [ -z "$q" ] && echo "$@"; return 0; }
check() { if python3 -I -c "$2" "$H" "$D" "$S" 2>/dev/null; then say "PASS  $1"; else say "FAIL  $1"; rc=1; fi; }
# (python: argv 1-3 the three files; fn(src, head) cuts one function from its head line to its closing brace at column 0)
P='import sys,re
h,d,s=[open(p,encoding="utf-8").read() for p in sys.argv[1:4]]
def fn(src, head):
    i=src.index(head); j=src.index("\n}\n", i); return src[i:j+3]
'
check "F1 the Home Screen's wait reads the request's own answer file (314 S5)" \
  "$P
w=fn(h,'static void WHWait(NSString *rid, CFAbsoluteTime lastSign, void (^done)(NSString *)) {')
assert 'MSBDWebAppAnswerLine([NSData dataWithContentsOfFile:MSBDWebAppAnswerPath(rid)], rid)' in w"
check "F1   ... and nothing in SpringBoard's or Settings' code reads 1.9.0's one answer file" \
  "$P
import glob
for p in glob.glob('statusbar/*.m')+glob.glob('statusbar/*.x')+glob.glob('statusbar/*.h')+glob.glob('statusbar/macstatusbarprefs/*.m')+[sys.argv[1],sys.argv[2],sys.argv[3]]:
    assert 'dataWithContentsOfFile:@kMSBDWebAppAnswerFile' not in open(p,encoding='utf-8',errors='replace').read(), p"
check "F2 an app being deleted: no icon request from its end or from leaving the front" \
  "$P
assert 'BOOL MSBDWebAppHomeDeleting(NSString *bundleID) { return bundleID && [gWHDeleting containsObject:bundleID]; }' in h
e=fn(d,'__attribute__((visibility(\"hidden\"))) void MSBDWebAppSiteIconNoteEnded(NSString *bundleID) {')
assert '!MSBDWebAppHomeDeleting(bundleID) && !WDAskPending(bundleID, 0)' in e
l=fn(d,'__attribute__((visibility(\"hidden\"))) void MSBDWebAppSiteIconNoteLeft(NSString *bundleID) {')
assert 'if (!MSBDWebAppIsID(bundleID) || MSBDWebAppHomeDeleting(bundleID)) return;' in l"
check "F3 one Delete at a time: a second one is Cancel before any assertion; the set taken at the choice, cleared at the answer" \
  "$P
c=fn(h,'static void WHDeleteChosen(id controller, NSString *bundleID, MSBDWebAppHomeDelete choice, WHUninstallDone completion) {')
a=c.index('if (MSBDWebAppHomeDeleting(bundleID)) {'); b=c.index('[gWHDeleting addObject:bundleID];'); t=c.index('suspendCalloutsAssertionWithReason:')
assert a < b < t and 'completion(NO, NO, nil); return; }' in c[a:b]
assert c.index('[gWHDeleting removeObject:bundleID];') > c.index('WHSend(@\"remove\"')
r=fn(h,'static void WHRequest(id self, SEL _cmd, NSString *bundleID, unsigned long long options, id completion) {')
assert 'if (MSBDWebAppHomeDeleting(b)) {' in r and r.index('if (MSBDWebAppHomeDeleting(b)) {') < r.index('WHAskDelete(self, b,')"
check "F5 a later notice waits while locked, covered or another alert is up; WHSay only from it and the Rename field's refusal" \
  "$P
n=fn(h,'static void WHNotice(NSString *title, NSString *message, int tries) {')
assert 'if (MSBDAlertLockedOrCovered() || gWHWindow || MSBDAlertBusy(nil)) {' in n and 'WHNotice(title, message, tries + 1)' in n
calls=[m.start() for m in re.finditer(r'\bWHSay\(@?', h)]
assert len(re.findall(r'\bWHSay\(', h)) == 4, re.findall(r'.*\bWHSay\(.*', h)   # (its prototype, its definition, WHNotice's call, the Rename field's refusal)
assert 'WHSay(@\"The web app can\\'t be renamed\", problem)' in h
for t in ('WHNotice(@\"The web app can\\'t be deleted\"', 'WHNotice(title, MSBDShownHelperText(message), 0)', 'WHNotice(@\"The new name shows after a respring\"'): assert t in h, t"
check "F6 the start listens for the tool's registrations (Use Stock Status Bar too)" \
  "$P
st=fn(h,'static void WHStart(void) {')
assert 'MSBDWebAppDockWatchIcons();' in st"
check "F7 Settings' web app page: nothing else while its delete runs" \
  "$P
assert 'BOOL _deleting;' in s
for head in ('- (void)msb_rename {', '- (void)msb_renameTo:(NSString *)name {'): assert 'if (_deleting) return;' in fn(s, head), head
assert 'if (_deleting) { [self reloadSpecifier:s]; return; }' in fn(s, '- (void)msb_set:(NSString *)key value:(NSString *)value specifier:(PSSpecifier *)s {')
assert '|| _deleting) return;' in fn(s, '- (void)msb_iconRequest:(NSDictionary *)args {')
x=fn(s, '- (void)msb_deleteNow {')
assert x.index('if (_deleting) return;') < x.index('_deleting = YES;') < x.index('[MSBWARequest send:@\"remove\"') and 's->_deleting = NO;' in x"
check "F8 the completion gets the assertion for a delete only, else nil and the callouts given back here" \
  "$P
c=fn(h,'static void WHDeleteChosen(id controller, NSString *bundleID, MSBDWebAppHomeDelete choice, WHUninstallDone completion) {')
assert 'completion(d, h, d ? assertion : nil);' in c and 'if (!d && [assertion respondsToSelector:@selector(invalidate)]) ((void (*)(id, SEL))objc_msgSend)(assertion, @selector(invalidate));' in c
assert 'completion(d, h, assertion);' not in c"
# ---- made-to-fail copies (each must fail) ----
if [ -z "$q" ]; then
    W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
    mut() {   # mut <name> <H|D|S> <from> <to>: <from> must be in that file once
        local f; case $2 in H) f=$H;; D) f=$D;; S) f=$S;; esac
        python3 -I -c 'import sys; s=open(sys.argv[1],encoding="utf-8").read(); a=sys.argv[3]; assert s.count(a)==1, "not once: "+a; open(sys.argv[2],"w",encoding="utf-8").write(s.replace(a, sys.argv[4]))' "$f" "$W/$1" "$3" "$4" 2>/dev/null \
            || { say "FAIL  made-to-fail $1: its text is not in the source once"; rc=1; return; }
        local env="T332_QUIET=1"; case $2 in H) env="$env T332_HOME=$W/$1";; D) env="$env T332_DOCK=$W/$1";; S) env="$env T332_PREFS=$W/$1";; esac
        if env $env bash "$SELF" > /dev/null 2>&1; then say "FAIL  made-to-fail $1 passed"; rc=1; else say "PASS  made-to-fail: $1 fails"; fi
    }
    mut F1-one-file H 'dataWithContentsOfFile:MSBDWebAppAnswerPath(rid)]' 'dataWithContentsOfFile:@kMSBDWebAppAnswerFile]'
    mut F2-end-asks D '!MSBDWebAppHomeDeleting(bundleID) && !WDAskPending' '!WDAskPending'
    mut F2-left-asks D 'if (!MSBDWebAppIsID(bundleID) || MSBDWebAppHomeDeleting(bundleID)) return;' 'if (!MSBDWebAppIsID(bundleID)) return;'
    mut F3-second-delete H '    if (MSBDWebAppHomeDeleting(bundleID)) { WHLog(@"%@: Delete again while its delete runs: nothing more", bundleID); completion(NO, NO, nil); return; }' ''
    mut F3-never-cleared H '            [gWHDeleting removeObject:bundleID];' ''
    mut F5-over-lock H 'if (MSBDAlertLockedOrCovered() || gWHWindow || MSBDAlertBusy(nil)) {' 'if (gWHWindow || MSBDAlertBusy(nil)) {'
    mut F5-name-check-says H 'WHNotice(@"The new name shows after a respring"' 'WHSay(@"The new name shows after a respring"'
    mut F6-no-watch H '    MSBDWebAppDockWatchIcons();
    WHLog(@"started' '    WHLog(@"started'
    mut F7-rename-while-deleting S '- (void)msb_renameTo:(NSString *)name {
    if (_deleting) return;' '- (void)msb_renameTo:(NSString *)name {'
    mut F8-assertion-on-failure H 'completion(d, h, d ? assertion : nil);' 'completion(d, h, assertion);'
fi
[ $rc = 0 ] && say "ALL PASS" || say "SOME FAILED"
exit $rc
