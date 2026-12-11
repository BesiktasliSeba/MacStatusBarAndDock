#!/bin/bash
# FEATURE: crash-reporter
# test-crashnotice.sh -- 1.8.9.9 (182): the crash notices are a card of ours, never a UIAlertController (SpringBoard counts those as system modal
# alerts and holds every app inactive while one is up). The rules (common/CrashNotice.h) built and run; then the card's wiring in
# statusbar/MSBDCrashReporter.m: the same marked alert window and level, no dim, touches beside the card go below, never the key window, closed
# at the lock, follows Light / Dark, the three notices and the coalesce update take it with the hold on, the 1.8.9.8 alerts stay behind the hold.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-crashnotice.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
if ! xcrun clang -std=c11 -Wall -Wextra -Werror -o "$W/t" test-crashnotice.c 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  test-crashnotice.c does not build"; exit 1; fi
"$W/t" || fails=1
M=../statusbar/MSBDCrashReporter.m; H=../common/CrashNotice.h
# the card's code: from its section line to DMCrashReportOpen
awk '/^\/\/ ---- The crash notice card/{f=1} /^static void DMCrashReportOpen\(/{f=0} f' $M > "$W/card.m"
awk '/^static void DMCrashPresentAlert\(/{f=1} f; f&&/^}/{exit}' $M > "$W/present.m"
check "card: drawn by us, no UIAlertController / presentViewController in its code" \
  "[ -s $W/card.m ] && ! grep -q '\[UIAlertController\|UIAlertController \*\|presentViewController:' $W/card.m"
check "card window: the alert rule's mark and level (one at a time: MSBDAlertBusy), the iPad's own screen, no dim" \
  "grep -q 'w.accessibilityIdentifier = MSBD_ALERT_ID;' $W/card.m && grep -q 'w.windowLevel = UIWindowLevelAlert + 9.0;' $W/card.m \
   && grep -q 'UIWindowScene \*scene = MSBDMainWindowScene();' $W/card.m && grep -q 'w.backgroundColor = \[UIColor clearColor\];' $W/card.m \
   && grep -q 'host.backgroundColor = \[UIColor clearColor\];' $W/card.m && ! grep -q 'colorWithWhite:0.0 alpha:0\.[1-9]' $W/card.m"
check "card window: touches beside the card go below (hitTest nil outside it), never the key window" \
  "grep -q 'return (h && c && \[h isDescendantOfView:c\]) ? h : nil;' $W/card.m && grep -q '^- (BOOL)canBecomeKeyWindow { return NO; }' $W/card.m \
   && ! grep -q 'makeKeyWindow\|makeKeyAndVisible\|becomeFirstResponder' $W/card.m"
check "card: follows Light / Dark (style named at open and re-checked twice a second only while it is up; layer colours re-resolved)" \
  "grep -q 'w.overrideUserInterfaceStyle = DMCrashNoticeStyle();' $W/card.m && grep -q 'if (ww.overrideUserInterfaceStyle != s) { ww.overrideUserInterfaceStyle = s;' $W/card.m \
   && grep -q 'if (!ww || ww.hidden) { follow = nil; return; }' $W/card.m && grep -q 'traitCollectionDidChange' $W/card.m \
   && [ \$(grep -c 'resolvedColorWithTraitCollection' $W/card.m) -ge 2 ] && grep -q 'colorWithDynamicProvider' $W/card.m"
check "card: a button acts once, after the window is hidden; VoiceOver stays in the card" \
  "grep -q 'self.tapped = nil; if (t) t((int)b.tag);' $W/card.m && grep -q 'ww.hidden = YES; if (tapped) tapped(ww, b);' $W/card.m \
   && grep -q 'self.accessibilityViewIsModal = YES;' $W/card.m"
check "the three notices take the card with the hold on, each closed at the lock (MSBDAlertCloseOnLock), the alerts after it unchanged" \
  "[ \$(grep -c '^ *if (MSBD_CRASH_NOTICE_CARD) {' $M) = 3 ] && [ \$(grep -c 'DMCrashNoticeShow(' $M) = 4 ] \
   && [ \$(grep -c 'MSBDAlertCloseOnLock(cw' $M) = 3 ] && grep -q 'MSBDCrashNoticeButtons(kMSBDCNFallback, 0, 0, bs)' $M \
   && grep -q 'MSBDCrashNoticeButtons(kMSBDCNStorm, 0, 0, bs)' $M && grep -q 'MSBDCrashNoticeButtons(kMSBDCNApp, hasReport, canReopen, bs)' $M \
   && [ \$(grep -c 'alertControllerWithTitle' $M) = 3 ]"
check "app notice: the alert's conditions for Report... and Reopen, its handlers (Report window, MSBDOpenApp), the default" \
  "grep -q 'BOOL hasReport = ipsPath.length || ipsData.length || summary.isLaunchRefusal || summary.isForegroundJetsam;' $W/present.m \
   && grep -q 'BOOL canReopen = summary.canReopen && summary.bundleID.length;' $W/present.m \
   && grep -q 'if (btn == kMSBDCNReport) DMCrashReportOpen(summary, ipsPath, ipsData);' $W/present.m && grep -q 'else if (btn == kMSBDCNReopen) MSBDOpenApp(reopenBid);' $W/present.m \
   && grep -q 'MSBDCrashNoticeDefault(kMSBDCNApp, canReopen, defaultIgnore), &card,' $W/present.m"
check "coalesce: the same app again writes the card's text \"(N times) ...\" and flips the default to Ignore (no second notice)" \
  "grep -q 'MSBDCrashNoticeCountPrefix(pre, sizeof pre, crashCount);' $W/present.m && grep -q '\[card setMessage:msg\];' $W/present.m \
   && grep -q 'if (defaultIgnore) \[card setDefaultButton:kMSBDCNIgnore\];' $W/present.m && grep -q 'return; // Always suppress opening a second modal' $W/present.m"
check "state: the card's references are cleared on every way it goes (button, lock)" \
  "[ \$(grep -c 'gCrashAlertWindow = nil; gCrashOpenCard = nil; gCrashOpenAlertBundle = nil;' $M) = 2 ]"
check "hold: one switch, MSBD_CRASH_NOTICE_CARD 1 in common/CrashNotice.h" "grep -q '^#define MSBD_CRASH_NOTICE_CARD 1\$' $H"
EM=$(printf '\342\200\224')
check "no em dash in what the user reads" "! grep -n \"\\\"[^\\\"]*\$EM\" $M $H | grep -q ."
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
