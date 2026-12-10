#!/bin/bash
# Mac test of Group Notifications by App keeping notifications iPadOS moves within its own list (1.8.9.8; macsettings/MacLockScreen.x
# MLNotifRecheckListSoon and the list's remove hook; no plain logic to run here, its wiring in text). iPadOS 18.5 moves notifications between
# its list's sections (Notification Center closing: incoming -> history) with a remove the list's hook sees and an insert it does not; the strip
# forgot them and they sat in the folded-away history until the next respring. After a remove the strip did not ask for,
# the list is looked at again on the next turn and what it still holds is held again. And the strip's own removes: the list's remove left those
# notifications in the incoming section (cards under the strip in Notification Center, counted by the strip too); a request the incoming section
# still holds after it is removed there, through the section's own method (MLNotifListRemove, every own remove site; the sections under -listModel on 18.5, -masterList on 17.5). Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
S0=../macsettings/MacLockScreen.x
RECHECK='static void MLNotifRecheckListSoon(void) {'
REMOVE='- (void)removeNotificationRequest:(id)req {'
LREM='static void MLNotifListRemove(UIViewController *vc, id req) {'
LBOOL='static BOOL MLNotifListBoolCall(id o, SEL sel, id req) {'
SREM='static void MLNotifSectionRemove(id section, id req) {'

sites() {   # $1 source; quiet with $2
    local S=$1 q=$2 fails=0
    fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
    check() { if eval "$2" 2>/dev/null; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; fails=1; fi; }
    check "the list's remove hook asks for the look again only after iPadOS's own remove ran, and only for a notification the strip held" \
      "fn '$REMOVE' | grep -qF 'wasHeld = gNotifHeldReqs[reqID] != nil;' \
       && fn '$REMOVE' | grep -qF '    if (wasHeld) MLNotifRecheckListSoon();' \
       && [ \"\$(fn '$REMOVE' | grep -nF 'wasHeld = gNotifHeldReqs[reqID]' | cut -d: -f1)\" -lt \"\$(fn '$REMOVE' | grep -nF '[gNotifHeldReqs removeObjectForKey:reqID];' | cut -d: -f1)\" ] \
       && [ \"\$(fn '$REMOVE' | grep -nF 'MLNotifRecheckListSoon();' | cut -d: -f1)\" -gt \"\$(fn '$REMOVE' | grep -nF '%orig;' | tail -1 | cut -d: -f1)\" ]"
    check "  ... never for the strip's own removes (its sync passes straight through)" \
      "fn '$REMOVE' | grep -A3 -F 'if (gNotifInOwnSync) {' | grep -qF 'return;' \
       && [ \"\$(fn '$REMOVE' | grep -nF 'if (gNotifInOwnSync) {' | cut -d: -f1)\" -lt \"\$(fn '$REMOVE' | grep -nF 'MLNotifRecheckListSoon' | cut -d: -f1)\" ]"
    check "the look comes on a later turn (after the move's insert), once for a burst of removes" \
      "fn '$RECHECK' | grep -qF 'if (queued) return;' && fn '$RECHECK' | grep -qF 'dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{' \
       && fn '$RECHECK' | grep -qF '        queued = NO;'"
    check "  ... with the feature on and no strip fault only, through the scan every appearance uses (what the list holds is held, as in the list)" \
      "fn '$RECHECK' | grep -qF 'if (!vc || !MLNotifFeatureEnabled() || MLNotifDebugFault()) return;' \
       && fn '$RECHECK' | grep -qF 'MLNotifScanStructuredVC(vc);' \
       && fn 'static void MLNotifScanObject(id obj, NSHashTable *visited, int depth) {' | grep -qF 'if (MLNotifIngestRequest(item, YES)) continue;' \
       && fn 'static void MLNotifScanObject(id obj, NSHashTable *visited, int depth) {' | grep -qF '@\"historySectionList\"'"
    check "  ... and what it holds again goes to the strip and through the usual sync (face up only, never inside the strip's own)" \
      "fn '$RECHECK' | grep -qF 'if (gNotifHeldReqs.count == before) return;' && fn '$RECHECK' | grep -qF 'MLNotifRefreshStrip(NO);' \
       && fn '$RECHECK' | grep -qF 'MLNotifHostSync(\"moved-in-list\");' \
       && fn 'void MLNotifHostSync(const char *why) {' | grep -qF 'if (gFaceUp && !gNotifInOwnSync) MLNotifSyncSLVC(why);'"
    check "a held notification's suppression (a dismissed group) still wins: the scan ingests through the model's suppression check" \
      "fn 'static BOOL MLNotifIngestRequest(id req, BOOL alreadyInSLVC) {' | grep -qF 'if ([gNotifModel isRequestSuppressed:reqID sectionID:secID requestTimestamp:ts now:now]) return NO;'"
    check "the strip's own remove: the list's remove first, then the incoming section's own remove only for a request that section still holds" \
      "[ \"\$(fn '$LREM' | grep -nF 'MLNotifCallSLVCRequest(vc, @selector(removeNotificationRequest:), req);' | cut -d: -f1)\" = 2 ] \
       && fn '$LREM' | grep -qF 'id incoming = MLObjCall(model, NSSelectorFromString(@\"incomingSectionList\"));' \
       && fn '$LREM' | grep -qF 'if (!MLNotifListBoolCall(incoming, NSSelectorFromString(@\"containsNotificationRequest:\"), req)) return;' \
       && fn '$LREM' | grep -qF '    MLNotifSectionRemove(incoming, req);' \
       && [ \"\$(fn '$LREM' | grep -nF 'if (!MLNotifListBoolCall(incoming' | cut -d: -f1)\" -lt \"\$(fn '$LREM' | grep -nF 'MLNotifSectionRemove(incoming, req);' | cut -d: -f1)\" ]"
    check "  ... the sections found on every iPadOS: the list's model is -listModel on 18.5, -masterList on 17.5" \
      "fn '$LREM' | grep -qF 'id model = MLObjCall(vc, NSSelectorFromString(@\"listModel\")) ?: MLObjCall(vc, NSSelectorFromString(@\"masterList\"));'"
    check "  ... the contains test through a type-checked call (a BOOL method taking one object; nothing where it does not exist)" \
      "fn '$LBOOL' | grep -qF 'if (!o || !req || ![o respondsToSelector:sel]) return NO;' \
       && fn '$LBOOL' | grep -qF \"if (!e || e[0] != 'B' || method_getNumberOfArguments(m) != 3) return NO;\""
    check "  ... the section's remove type-checked too: called when it returns BOOL (18) or nothing, never another shape" \
      "fn '$SREM' | grep -qF 'if (!section || !req || ![section respondsToSelector:sel]) return;' \
       && fn '$SREM' | grep -qF 'if (!e || method_getNumberOfArguments(m) != 3) return;' \
       && fn '$SREM' | grep -qF \"if (e[0] == 'B') (void)((BOOL (*)(id, SEL, id))objc_msgSend)(section, sel, req);\" \
       && fn '$SREM' | grep -qF \"else if (e[0] == 'v') ((void (*)(id, SEL, id))objc_msgSend)(section, sel, req);\" \
       && [ \"\$(fn '$SREM' | grep -cF 'objc_msgSend')\" = 2 ]"
    check "  ... at every own remove site: no direct list remove is left outside the helper" \
      "[ \"\$(grep -cF 'MLNotifCallSLVCRequest(slvc, @selector(removeNotificationRequest:)' '$S')\" = 0 ] \
       && [ \"\$(grep -cF 'MLNotifCallSLVCRequest(vc, @selector(removeNotificationRequest:)' '$S')\" = 1 ] \
       && [ \"\$(grep -cE 'MLNotifListRemove\\(slvc, (req|gNotifHeldReqs\\[rid\\])\\);' '$S')\" = 4 ]"
    return $fails
}

echo "-- 1. The source as built"
sites "$S0" "" || { echo "test-locknotifmove: site checks FAILED"; exit 1; }

echo "-- 2. Made-to-fail copies (each must be caught)"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-locknotifmove.XXXXXX"); trap 'rm -rf "$W"' EXIT
caught=0 total=0
mtf() {   # $1 name, $2 perl substitution
    total=$((total + 1))
    cp "$S0" "$W/S"; perl -0pi -e "$2" "$W/S"
    if cmp -s "$W/S" "$S0"; then echo "MTF-NOOP  $1 (the substitution changed nothing)"; return; fi
    if sites "$W/S" q; then echo "MISSED  $1"; else echo "caught  $1"; caught=$((caught + 1)); fi
}
mtf "no look again after iPadOS's remove (1.8.9.7)" 's/\n    if \(wasHeld\) MLNotifRecheckListSoon\(\);[^\n]*//'
mtf "the look asked before iPadOS's remove ran" 's/(\n    %orig;)(\n    if \(wasHeld\) MLNotifRecheckListSoon\(\);[^\n]*)/$2$1/'
mtf "held read after the strip forgot it (never asks)" 's/(        wasHeld = gNotifHeldReqs\[reqID\] != nil;\n)(        \[gNotifHeldReqs removeObjectForKey:reqID\];\n)/$2$1/'
mtf "the look at once, before the move's insert" 's/dispatch_after\(dispatch_time\(DISPATCH_TIME_NOW, \(int64_t\)\(0\.25 \* NSEC_PER_SEC\)\), dispatch_get_main_queue\(\), \^\{\n        queued = NO;/dispatch_async(dispatch_get_main_queue(), ^{\n        queued = NO;/'
mtf "never queued again after the first" 's/(MLNotifRecheckListSoon\(void\) \{.*?)\n        queued = NO;/$1/s'
mtf "the look with the feature off" 's/if \(!vc \|\| !MLNotifFeatureEnabled\(\) \|\| MLNotifDebugFault\(\)\) return;/if (!vc) return;/'
mtf "what it holds again is not synced" 's/        MLNotifHostSync\("moved-in-list"\);\n//'
mtf "the scan no longer reads the history" 's/\@"incomingSectionList", \@"historySectionList", \@"notificationSections"/\@"incomingSectionList", \@"notificationSections"/'
mtf "own removes through the list only (1.8.9.7)" 's/\n    id incoming = MLObjCall\(model, NSSelectorFromString\(\@"incomingSectionList"\)\);[^\n]*\n    if \(!MLNotifListBoolCall[^\n]*\n/\n    id incoming = nil; (void)incoming; return;\n/'
mtf "the sections looked for under -listModel only (17.5: nothing found)" 's/ \?: MLObjCall\(vc, NSSelectorFromString\(\@"masterList"\)\);/;/'
mtf "the section's remove skipped where it returns nothing" "s/    else if \\(e\\[0\\] == 'v'\\) [^\\n]*\\n//"
mtf "the section's remove not called at all" 's/\n    MLNotifSectionRemove\(incoming, req\);//'
mtf "the incoming section's remove for every request (not only the ones it still holds)" 's/    if \(!MLNotifListBoolCall\(incoming, NSSelectorFromString\(\@"containsNotificationRequest:"\), req\)\) return;\n//'
mtf "the contains test called untyped" "s/    if \\(!e \\|\\| e\\[0\\] != 'B' \\|\\| method_getNumberOfArguments\\(m\\) != 3\\) return NO;\\n//"
mtf "the section's remove called whatever it returns" "s/    if \\(e\\[0\\] == 'B'\\) \\(void\\)\\(\\(BOOL/    if (1) (void)((BOOL/"
mtf "one own remove site left on the list's remove alone" 's/            if \(req\) MLNotifListRemove\(slvc, req\);/            if (req) MLNotifCallSLVCRequest(slvc, \@selector(removeNotificationRequest:), req);/'
echo "made-to-fail: $caught / $total caught"
[ "$caught" = "$total" ] || { echo "test-locknotifmove: a made-to-fail copy was not caught"; exit 1; }
echo "test-locknotifmove: PASS"
