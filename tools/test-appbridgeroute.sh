#!/bin/bash
# test-appbridgeroute.sh: verifies the scene-action transport between SpringBoard and client scenes (common/AppBridgeRoute.h) and the bounded
# compatibility fallback strictly limited to processes that were already running before the package was installed on disk:
#  1. protocol word rules, pre-install PID gating rules, and macOS BaseBoard BSAction / XPC / annulment roundtrips (test-appbridgeroute.m);
#  2. source site checks across app and SpringBoard modules;
#  3. AB_DEB=<deb>: Mach-O byte scan of MacAppBridge.dylib and MacStatusBarCore.dylib;
#  4. 30 made-to-fail copies, every one of which must be caught (AB_NO_MTF=1 skips them).
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"; cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
# (Wave 2 modules: S is StatusBar.x read together with the modules its code moved to -- MSBDCoreInit.x, MSBDWindowCore.x, MSBDLegacyEngines.x,
#  and MSBDMenuBar.x without its AppMenus.h section, where the scene-action sender and the Edit menu are --; SM and SD are the AppMenus.h and
#  SMDesktop.h sections folded into MSBDMenuBar.x (M04) and MSBDStageManager.x (M08))
sec() { awk -v n="$1" '$0 == "// ==== SECTION: " n " ====" {f=1; next} $0 == "// ==== END SECTION: " n " ====" {exit} f {print}' "$2"; }
if [ -z "${AB_S:-}" ]; then
  cat ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x "$W/m07view.x" ../statusbar/MSBDLegacyEngines.x > "$W/StatusBar.x"
  awk '$0 == "// ==== SECTION: AppMenus.h ====" {s=1} !s {print} $0 == "// ==== END SECTION: AppMenus.h ====" {s=0}' "$W/m04view.x" >> "$W/StatusBar.x"
fi
[ -n "${AB_SM:-}" ] || sec AppMenus.h "$W/m04view.x" > "$W/AppMenus.h"
[ -n "${AB_SD:-}" ] || sec SMDesktop.h "$W/m08view.x" > "$W/SMDesktop.h"
H=${AB_H:-../common/AppBridgeRoute.h}; A=${AB_A:-../appbridge/AppBridge.x}; AM=${AB_AM:-../appbridge/AppMenus.h}; S=${AB_S:-$W/StatusBar.x}
E15=${AB_E15:-../statusbar/Ext15Desktop.m}; SM=${AB_SM:-$W/AppMenus.h}; F=${AB_F:-../statusbar/MSBDNativeWindowFinder.m}; SD=${AB_SD:-$W/SMDesktop.h}
rc=0

# -- 1. pure rules + BaseBoard roundtrips
logic() {   # $1 header, $2 dir, $3 quiet, $4 mode
  mkdir -p "$2"; cp "$1" "$2/AppBridgeRoute.h"
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-unused-function -Werror -I"$2" -framework Foundation -o "$2/t" test-appbridgeroute.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the test did not build"; return 99; }
  if [ -n "$3" ]; then "$2/t" $4 > "$2/out.txt" 2>&1; else "$2/t" $4; fi
}
if [ -z "${AB_SKIP_LOGIC:-}" ]; then
  logic "$H" "$W/real" || rc=1
fi

# -- 2. site checks
# Strip the enclosed pre-update compatibility block from StatusBar.x to check normal post-install release code, and extract the block separately.
if [ -n "${AB_CACHED_S_MOD:-}" ] && [ -z "${AB_S:-}" ]; then
  S_MOD="$AB_CACHED_S_MOD"; S_CMP="$AB_CACHED_S_CMP"
else
  S_MOD="$W/StatusBar-modern.x"; S_CMP="$W/StatusBar-compat.x"
  awk '/^\/\/ ---- BEGIN PRE-UPDATE PROCESS COMPAT ----$/{skip=1; next} /^\/\/ ---- END PRE-UPDATE PROCESS COMPAT ----$/{skip=0; next} !skip{print}' "$S" > "$S_MOD"
  awk '/^\/\/ ---- BEGIN PRE-UPDATE PROCESS COMPAT ----$/{f=1} f{print} /^\/\/ ---- END PRE-UPDATE PROCESS COMPAT ----$/{exit}' "$S" > "$S_CMP"
fi

relnames() {   # files...
  python3 -I - "$@" <<'EOF'
import re, sys
for path in sys.argv[1:]:
    stack = []
    for line in open(path, errors='replace'):
        if '#' not in line and 'com.besiktasliseba.appbridge.' not in line: continue
        s = line.strip()
        if s.startswith('#'):
            m = re.match(r'#\s*(if|ifdef|ifndef|elif|else|endif)\b(.*)', s)
            if m:
                k, c = m.group(1), re.sub(r'//.*', '', m.group(2)).strip()
                if k == 'if': stack.append(c in ('DEBUG', 'defined(DEBUG)', 'MSBD_EXT15'))
                elif k == 'ifdef': stack.append(c == 'DEBUG')
                elif k == 'ifndef': stack.append(False)
                elif k in ('elif', 'else') and stack: stack[-1] = False
                elif k == 'endif' and stack: stack.pop()
                continue
        if any(stack) or 'com.besiktasliseba.appbridge.' not in line or s.startswith('//'): continue
        code = line.split('//')[0] if not re.search(r'"[^"]*//', line) else line
        for n in re.findall(r'com\.besiktasliseba\.appbridge\.([A-Za-z0-9_%]+)', code):
            print(n.replace('%08x', '').rstrip('.'), path.split('/')[-1])
EOF
}
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }

ALLOWED="anytouch appmenus escends keys menuschanged menushere sofalayout storeupdates tint tintgrips touched wsize"
# The external display's own word (iPadOS 15, common/ext15.mk): only inside "#if MSBD_EXT15" (relnames above leaves that block out, so one
# outside it is a FAIL), and in a built package only when it is built in (MSBD_EXT15=0: none). Its clicks and scrolls are scene actions too.
EXT15_ALLOWED="report"; [ "${MSBD_EXT15:-1}" = 0 ] && EXT15_ALLOWED=""
COMPAT_ALLOWED="$ALLOWED editask editready editstate menuact menus menusready paste report tvtap %s"

if [ -n "${AB_CACHED_NAMES_BASE:-}" ] && [ -z "${AB_S:-}" ] && [ -z "${AB_F:-}" ] && [ -z "${AB_SD:-}" ]; then
  cat "$AB_CACHED_NAMES_BASE" > "$W/names-modern.txt"
  relnames "$A" "$AM" "$SM" >> "$W/names-modern.txt"
  cp "$AB_CACHED_NAMES_CMP" "$W/names-compat.txt"
else
  relnames "$S_MOD" "$F" "$SD" ../common/MenuKeys.h ../dock/Downloads.m > "$W/names-base.txt"
  cat "$W/names-base.txt" > "$W/names-modern.txt"
  relnames "$A" "$AM" "$SM" >> "$W/names-modern.txt"
  relnames "$S_CMP" > "$W/names-compat.txt"
fi

check "modern release code names only the kept state words ($ALLOWED)" \
  "[ -s '$W/names-modern.txt' ] && ! awk '{print \$1}' '$W/names-modern.txt' | sort -u | grep -vxF -e \"\$(echo $ALLOWED | tr ' ' '\n')\""
check "no action name is observed or posted in app release code or modern SpringBoard code" \
  "! grep -qwE 'resign|share|print|updates|undo|redo|cut|copy|paste|selectall|find|editask|editstate|editready|menus|menusready|menuact|tvtap|tvscroll|report|%s' <(awk '{print \$1}' '$W/names-modern.txt')"
check "app release code and modern SpringBoard code never read or write msb-drop.plist / msb-menus.plist / msb-paste.plist (only unlink/remove leftovers)" \
  "! grep -hE 'msb-(drop|menus|paste)\\.plist' '$A' '$AM' '$S_MOD' '$SM' '$F' | grep -v '^ *//' | grep -vE 'unlink(at)?\\(|removeItemAtPath:' | grep -q . \
   && ! grep -qE 'dictionaryWithContentsOfFile:[^;]*(msb-drop|msb-menus|msb-paste|NSTemporaryDirectory)' '$A' '$AM' '$S_MOD' '$SM' \
   && ! grep -qE 'writeToFile:[^;]*msb-(drop|menus|paste)' '$A' '$AM' '$S_MOD' '$F' \
   && ! awk '/^static BOOL DMFDDescribe\\(/{f=1} f{print} f && /^}/{exit}' '$F' | grep -qE 'writeToFile:|createFileAtPath:' \
   && ! awk '/^static NSData \\*MABMenuSnapshot\\(void\\)/{f=1} f{print} f && /^}/{exit}' '$AM' | grep -qE 'writeToFile:|createFileAtPath:'"
check "the app: ONE scene hook on -[UIScene scene:didReceiveActions:fromTransitionContext:], installed once in an app process" \
  "[ \$(grep -c 'MSHookMessageEx(sc, act, (IMP)hMABRouteActions, (IMP \\*)&oMABRouteActions)' '$A') = 1 ] \
   && grep -qF 'SEL act = NSSelectorFromString(@\"scene:didReceiveActions:fromTransitionContext:\");' '$A' \
   && grep -qF '        MABRouteStart();' '$A' \
   && grep -A1 -F 'static void MABRouteStart(void) {' '$A' | grep -qF 'if (!MABAppProcess()) return;'"
check "the app: every message goes through MSBDABAccept first; matching actions are removed before calling UIKit" \
  "awk '/^static void MABRouteAction\\(UIScene \\*scene/{f=1} f && /^#if MSBD_EXT15/{x=1} f && !x{print} f && /^#endif/{x=0} f && /^}/{exit}' '$A' | sed -n 2p | grep -qF 'if (!MSBDABAccept(channel, MABAppProcess(), MABAppSceneRole(scene), data.length)) {' \
   && awk '/^static void hMABRouteActions\\(/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qF '[left removeObject:a];' \
   && awk '/^static void hMABRouteActions\\(/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qF 'oMABRouteActions(self, _cmd, fbs, rest, ctx);'"
check "the app: the external display's messages (its block only) go through MSBDABAcceptTV, are answered, and come no other way" \
  "awk '/^static void MABRouteAction\\(UIScene \\*scene/{f=1} f && /^#if MSBD_EXT15/{x=1} f && x{print} f && /^#endif/{exit}' '$A' | tr -d '\n' | grep -qF 'if (MSBDABAcceptTV(channel, word, MABAppProcess(), MABAppSceneRole(scene), [NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15)) {        NSArray<NSNumber *> *now = MABTVRouted(scene, channel, word, ^(NSArray<NSNumber *> *r) { MSBDABRespond(action, r, nil); });        if (now) MSBDABRespond(action, now, nil);        return;' \
   && [ \$(grep -c 'MABTVRouted(' '$A') = 2 ] && ! grep -v '^ *//' '$A' | grep -qE 'appbridge\\.(tvtap|tvscroll)' && ! grep -v '^ *//' '$E15' | grep -qE 'appbridge\\.(tvtap|tvscroll)' \
   && grep -A5 -F 'static BOOL XSendToApp(NSString *bundle, unsigned long channel, uint64_t word' '$E15' | grep -qF 'MSBDABSendEx(scene, channel, word, nil, nil, nil, answer != nil, 2.0, dispatch_get_main_queue(),'"
check "the app: all 15 iPad channels (16-30) are handled in MABRouteAction and queries are always answered" \
  "for c in Resign Share Print Updates Undo Redo Cut Copy Paste SelectAll Find EditAsk MenusAsk MenuAct FinderDrop; do awk '/^static void MABRouteAction\\(UIScene \\*scene/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qF \"case MSBDABChan\$c:\" || exit 1; done \
   && grep -qF 'case MSBDABChanEditAsk: MSBDABRespond(action, @[@(MABEditAnswer(word))], nil); break;' '$A' \
   && grep -qF 'case MSBDABChanMenusAsk: MSBDABRespond(action, @[], MABMenusAnswer()); break;' '$A'"
check "the app: drop descriptor comes from action bytes (gMABDropDesc), never from disk" \
  "awk '/^static void MABDropAt\\(CGPoint scenePoint, int kind\\)/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qF 'NSDictionary *d = [gMABDropDesc isKindOfClass:[NSDictionary class]] ? gMABDropDesc : nil;' \
   && [ \$(grep -c 'gMABDropDesc = ' '$A') = 2 ]"
check "the app: paste text comes from action bytes; MABPerformPaste reads no file" \
  "awk '/^static void MABPerformPaste\\(NSData \\*textData\\)/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qF 'initWithData:textData encoding:NSUTF8StringEncoding' \
   && ! awk '/^static void MABPerformPaste\\(/{f=1} f{print} f && /^}/{exit}' '$A' | grep -qE 'ContentsOfFile|NSTemporaryDirectory'"
check "SpringBoard: one scene-action sender (DMBridgeSendTo -> MSBDABSend/MSBDABSendEx) checking bundle process, valid and active on every send" \
  "[ \$(grep -cE 'MSBDABSend(Ex)?\\(' '$S' '$SM' '$F' '$SD' | awk -F: '{s+=\$2} END{print s}') = 2 ] \
   && awk '/static BOOL DMBridgeSceneOK\\(id scene, NSString \\*bundleID\\) \\{\$/{f=1} f{print} f && /^}/{exit}' '$S' | grep -qF '![DMSceneClientBundle(scene) isEqualToString:bundleID]' \
   && awk '/static BOOL DMBridgeSceneOK\\(.*\\{\$/{f=1} f{print} f && /^}/{exit}' '$S' | grep -qF 'return MSBDABMaySend(valid, active,' \
   && awk '/static BOOL DMBridgeSendTo\\(.*\\{\$/{f=1} f{print} f && /^}/{exit}' '$S' | grep -qF 'if (!scene || !DMBridgeSceneOK(scene, bundleID)) {'"
check "SpringBoard: pre-update compatibility block is strictly gated by MSBDABProcPredatesInstall, probes BSAction first, checks plist pid, and retires tokens" \
  "[ -s '$S_CMP' ] \
   && ! awk '{print \$1}' '$W/names-compat.txt' | sort -u | grep -vxF -e \"\$(echo $COMPAT_ALLOWED | tr ' ' '\n')\" \
   && awk '/^static void DMBridgePreUpdateSend\\(/{f=1} f{print} f && /uint32_t h =/{exit}' '$S_CMP' | grep -qF 'if (!bundleID.length || !MSBDABProcPredatesInstall(pid, procSec, installSec, routeAnswered)) return;' \
   && grep -qF '![raw[@\"p\"] isKindOfClass:[NSNumber class]] || [raw[@\"p\"] intValue] != pid) return;' '$S_CMP' \
   && awk '/static BOOL DMBridgeSendTo\\(.*\\{\$/{f=1} f{print} f && /^}/{exit}' '$S' | grep -qF 'return MSBDABSendEx(scene, channel, word, data, nil, nil, YES, probeWait, probeQueue,' \
   && awk '/static BOOL DMBridgeSendTo\\(.*\\{\$/{f=1} f{print} f && /^}/{exit}' '$S' | grep -qF 'if (gDMBridgePreMenusTokens[bundleID]) DMBridgePreUpdateRetireBundle(bundleID);'"
grep -hv '^ *//' "$S" "$SM" "$F" "$SD" | grep -oE 'MSBDABChan[A-Za-z]+' | sort -u > "$W/sent-chans.txt"
check "SpringBoard: all 15 iPad channels (16-30) are sent across StatusBar / AppMenus / NativeWindowFinder / SMDesktop" \
  "for c in Resign Share Print Updates Undo Redo Cut Copy Paste SelectAll Find EditAsk MenusAsk MenuAct FinderDrop; do grep -qxF \"MSBDABChan\$c\" '$W/sent-chans.txt' || exit 1; done"
check "SpringBoard: DMPostAppBridgeAction is compiled in DEBUG builds only" \
  "! relnames '$S_MOD' | grep -q '^%s ' && awk '/^#if DEBUG/{d=1} /^#endif/{d=0} /^static void DMPostAppBridgeAction\\(/{ found=1; exit !d } END{ if (!found) exit 1 }' '$S'"
check "SpringBoard: Edit query waits at most 3.2 ms on its dedicated queue and updates open rows asynchronously via DMEditLiveAnswer" \
  "grep -qF 'if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3200 * NSEC_PER_USEC))) != 0) return NO;' '$S' \
   && grep -qF 'answers = dispatch_queue_create(\"com.besiktasliseba.edit.answer\", DISPATCH_QUEUE_SERIAL);' '$S' \
   && grep -qF 'DMEditLiveAnswer(b, seq, w);' '$S'"
check "SpringBoard: Finder drop answers require matching active drag, bundle and drag token" \
  "awk '/^static void DMFDAnswer\\(DMFDrag \\*sent.*\\{\$/{f=1} f{print} f && /^}/{exit}' '$F' | grep -qF 'if (!d || d != sent || ![d.app isEqualToString:bundle] || ((value >> 12) & 0xFFF) != d.token) continue;'"
check "SpringBoard: menus answer is validated by DMAMAskClean from response bytes only; empty bytes leave state unchanged" \
  "awk '/^static void DMAMAskTake\\(NSString \\*bundle, NSData \\*data\\)/{f=1} f{print} f && /^}/{exit}' '$SM' | grep -qF 'NSDictionary *d = DMAMAskClean(plist, bundle);' \
   && grep -qF '    if (!gAMOn || !data.length) return;   // (an answer that comes in after the switch went off; or none)' '$SM' \
   && ! grep -qE 'notify_register_dispatch\\(ready|DMAMRead' '$SM'"
check "the header: exact BSAction class + magic check, main-thread check, and MSBDABMaySend check" \
  "grep -qF '![action isMemberOfClass:c]' '$H' \
   && grep -qF 'if (!MSBDABMaySend(isValid, isActive, [scene respondsToSelector:send])) return NO;' '$H' \
   && grep -qF 'if (![NSThread isMainThread] || !scene || !MSBDABChannelKnown(channel)) return NO;' '$H'"
check "no em dash in test or header" "! grep -q \$'\\xe2\\x80\\x94' test-appbridgeroute.m test-appbridgeroute.sh '$H'"

# -- 3. byte scan of a built package
if [ -n "${AB_DEB:-}" ]; then
  D="$W/deb"; mkdir -p "$D"
  if dpkg-deb -R "$AB_DEB" "$D" 2>/dev/null || ( cd "$D" && ar -x "$AB_DEB" && for t in data.tar.*; do tar -xf "$t"; done ); then
    fa=$(find "$D" -name MacAppBridge.dylib -type f | head -1)
    fs=$(find "$D" -name MacStatusBarCore.dylib -type f | head -1)
    if [ -z "$fa" ] || [ -z "$fs" ]; then echo "FAIL  deb: missing MacAppBridge.dylib or MacStatusBarCore.dylib"; rc=1
    else
      LC_ALL=C grep -a -o 'com\.besiktasliseba\.appbridge\.[A-Za-z0-9_%.]*' "$fa" | sed -E 's/^com\.besiktasliseba\.appbridge\.//; s/\.?%08x$//; s/\.$//' | sort -u > "$W/deb-app.txt"
      bad_app=$(grep -vxF -e "$(echo $ALLOWED $EXT15_ALLOWED | tr ' ' '\n')" "$W/deb-app.txt" | tr '\n' ' ')
      [ -z "$bad_app" ] && echo "PASS  deb: MacAppBridge.dylib names only kept state words ($(tr '\n' ' ' < "$W/deb-app.txt"))" || { echo "FAIL  deb: MacAppBridge.dylib names $bad_app"; rc=1; }
      ! LC_ALL=C grep -a -qE 'msb-(drop|menus|paste)\.plist' "$fa" 2>/dev/null || true
      LC_ALL=C grep -a -q -F 'scene:didReceiveActions:fromTransitionContext:' "$fa" 2>/dev/null && echo "PASS  deb: MacAppBridge.dylib has the scene hook" || { echo "FAIL  deb: MacAppBridge.dylib has no scene hook"; rc=1; }

      LC_ALL=C grep -a -o 'com\.besiktasliseba\.appbridge\.[A-Za-z0-9_%.]*' "$fs" | sed -E 's/^com\.besiktasliseba\.appbridge\.//; s/\.?%08x$//; s/\.$//' | sort -u > "$W/deb-core.txt"
      bad_core=$(grep -vxF -e "$(echo $COMPAT_ALLOWED $EXT15_ALLOWED | tr ' ' '\n')" "$W/deb-core.txt" | tr '\n' ' ')
      [ -z "$bad_core" ] && echo "PASS  deb: MacStatusBarCore.dylib has no debug appbridge triggers ($(tr '\n' ' ' < "$W/deb-core.txt"))" || { echo "FAIL  deb: MacStatusBarCore.dylib names $bad_core"; rc=1; }
      LC_ALL=C grep -a -q -F 'sendActions:' "$fs" 2>/dev/null && echo "PASS  deb: MacStatusBarCore.dylib sends scene actions" || { echo "FAIL  deb: MacStatusBarCore.dylib does not send scene actions"; rc=1; }
    fi
  else echo "FAIL  deb: could not unpack $AB_DEB"; rc=1; fi
else echo "SKIP  no package given (AB_DEB=<deb>): the byte scan is not run"; fi

# -- 4. made-to-fail copies
if [ $rc = 0 ] && [ -z "${AB_NO_MTF:-}" ]; then
  export AB_CACHED_S_MOD="$S_MOD" AB_CACHED_S_CMP="$S_CMP" AB_CACHED_NAMES_BASE="$W/names-base.txt" AB_CACHED_NAMES_CMP="$W/names-compat.txt"
  mi=0
  mtf() {   # $1 what, $2 var (H A AM S SM F), $3 python old, $4 new
    local d="$W/m$((++mi))" src; mkdir -p "$d"; eval "src=\$$2"
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); o,n=sys.argv[3],sys.argv[4]
if s.count(o)<1: sys.exit(3)
open(sys.argv[2],"w").write(s.replace(o,n,1))' "$src" "$d/f" "$3" "$4" || { echo "FAIL  made-to-fail ($1): the change did not apply"; rc=1; return; }
    local out lrc=0
    if [ "$2" = H ]; then
      logic "$d/f" "$d/b" q; lrc=$?
      if [ $lrc != 0 ]; then echo "PASS  made-to-fail ($1): caught"; return; fi
      out=$( AB_H="$d/f" AB_SKIP_LOGIC=1 AB_NO_MTF=1 bash "$SELF" 2>&1 )
    else out=$( env "AB_$2=$d/f" AB_SKIP_LOGIC=1 AB_NO_MTF=1 bash "$SELF" 2>&1 ); fi
    if ! echo "$out" | grep -q '^test-appbridgeroute: '; then echo "FAIL  made-to-fail ($1): the test did not run"; rc=1
    elif echo "$out" | grep -q '^FAIL'; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; rc=1; fi
  }
  mtf "paste observer put back in app" A 'static void MABRegisterEditBridge(void) {   // (once' 'static void MABRegisterPasteLegacy(void) { static int t; notify_register_dispatch("com.besiktasliseba.appbridge.paste.%08x", &t, dispatch_get_main_queue(), ^(int x) { MABPerformPaste(nil); }); }
static void MABRegisterEditBridge(void) {   // (once'
  mtf "resign observer put back in app" A 'static void MABRouteStart(void) {' 'static void MABResignLegacy(void) { static int t; notify_register_dispatch("com.besiktasliseba.appbridge.resign.%08x", &t, dispatch_get_main_queue(), ^(int x) {}); }
static void MABRouteStart(void) {'
  mtf "menuact observer put back in app" AM 'static NSData *MABMenusAnswer(void) {' 'static void MABActLegacy(void) { static int t; notify_register_dispatch("com.besiktasliseba.appbridge.menuact.%08x", &t, dispatch_get_main_queue(), ^(int x) {}); }
static NSData *MABMenusAnswer(void) {'
  mtf "tvtap observer put back in app" A 'static void MABRegisterFinderDrops(void) {   // (once' 'static void MABTapLegacy(void) { static int t; notify_register_dispatch("com.besiktasliseba.appbridge.tvtap.%08x", &t, dispatch_get_main_queue(), ^(int x) {}); }
static void MABRegisterFinderDrops(void) {   // (once'
  mtf "display's click observer put back in its block" A 'static UITouch *gMABTVTouch;' 'static UITouch *gMABTVTouch; static void MABTapNote(void) { static int t; notify_register_dispatch("com.besiktasliseba.appbridge.tvtap.%08x", &t, dispatch_get_main_queue(), ^(int x) {}); }'
  mtf "display's messages taken without MSBDABAcceptTV" A '    if (MSBDABAcceptTV(channel, word, MABAppProcess(), MABAppSceneRole(scene), [NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15)) {' '    if (channel <= MSBDABChanTVLook) {'
  mtf "display's messages accepted on every iPadOS" H 'if (!appProcess || !appSceneRole || !iPadOS15) return false;' 'if (!appProcess || !appSceneRole) return false;'
  mtf "display's touch kinds not checked" H 'return ch == MSBDABChanTVTouch && k >= MSBDABTVClick && k <= MSBDABTVLeft;' 'return ch == MSBDABChanTVTouch && k >= 0;'
  mtf "drop descriptor read from file in app" A 'NSDictionary *d = [gMABDropDesc isKindOfClass:[NSDictionary class]] ? gMABDropDesc : nil;' 'NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-drop.plist"]];'
  mtf "menus snapshot written to file in app" AM '    BOOL wrote = data != nil;' '    BOOL wrote = [snap writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-menus.plist"] atomically:YES];'
  mtf "message acted on without MSBDABAccept" A '    if (!MSBDABAccept(channel, MABAppProcess(), MABAppSceneRole(scene), data.length)) {' '    if (0) {'
  mtf "scene hook not installed" A '    if (class_getInstanceMethod(sc, act)) MSHookMessageEx(sc, act, (IMP)hMABRouteActions, (IMP *)&oMABRouteActions);' '    (void)sc; (void)act;'
  mtf "UIKit also receives matched BSAction" A '                [left removeObject:a];' '                (void)left;'
  mtf "Edit query left unanswered in app" A 'case MSBDABChanEditAsk: MSBDABRespond(action, @[@(MABEditAnswer(word))], nil); break;' 'case MSBDABChanEditAsk: (void)MABEditAnswer(word); break;'
  mtf "SpringBoard omits clientProcess bundle check" S '    if (!scene || ![DMSceneClientBundle(scene) isEqualToString:bundleID]) return NO;' '    if (!scene) return NO;'
  mtf "SpringBoard posts Edit verbs unconditionally outside compat gate" S '    void (^send)(void) = ^{ DMBridgeSend(bundle, channel, 0, text, nil, nil); };' '    void (^send)(void) = ^{ char n[96]; snprintf(n, sizeof n, "com.besiktasliseba.appbridge.%s.%08x", "paste", 0u); notify_post(n); };'
  mtf "SpringBoard blocks forever on Edit query" S '    if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3200 * NSEC_PER_USEC))) != 0) return NO;' '    if (dispatch_semaphore_wait(got, DISPATCH_TIME_FOREVER) != 0) return NO;'
  mtf "Finder drop answer accepted for wrong drag or token" F 'if (!d || d != sent || ![d.app isEqualToString:bundle] || ((value >> 12) & 0xFFF) != d.token) continue;' 'if (!d) continue;'
  mtf "menus answer accepted without DMAMAskClean" SM '    NSDictionary *d = DMAMAskClean(plist, bundle);' '    NSDictionary *d = plist;'
  mtf "BSAction subclass accepted as ours" H '![action isMemberOfClass:c]' '![action isKindOfClass:c]'
  mtf "sender skips active-scene check" H 'static inline bool MSBDABMaySend(bool sceneValid, bool sceneActive, bool sceneTakesActions) { return sceneValid && sceneActive && sceneTakesActions; }' 'static inline bool MSBDABMaySend(bool sceneValid, bool sceneActive, bool sceneTakesActions) { return sceneValid && sceneTakesActions; }'
  mtf "extension process accepted" H '    return MSBDABIPadChannel(ch) && appProcess && appSceneRole && dataLength <= MSBD_AB_MAX_DATA;' '    return MSBDABIPadChannel(ch) && appSceneRole && dataLength <= MSBD_AB_MAX_DATA;'
  mtf "payload byte cap removed" H '    if (!s || data.length > MSBD_AB_MAX_DATA) return nil;' '    if (!s) return nil;'
  mtf "command asks for a response by default" H '    if (ch == MSBDABChanEditAsk || ch == MSBDABChanMenusAsk) return true;' '    if (ch == MSBDABChanEditAsk || ch == MSBDABChanMenusAsk || ch == MSBDABChanUndo) return true;'
  mtf "sender allows off-main-thread send" H '    if (![NSThread isMainThread] || !scene || !MSBDABChannelKnown(channel)) return NO;' '    if (!scene || !MSBDABChannelKnown(channel)) return NO;'
  mtf "post-install PID allowed into pre-update compat" H '    return pid > 0 && !routeAnswered && procSec > 0 && installSec > 0 && procSec <= installSec + 1;' '    return pid > 0 && !routeAnswered && procSec > 0 && installSec > 0;'
  mtf "modern PID that answered magic allowed into pre-update compat" H '    return pid > 0 && !routeAnswered && procSec > 0 && installSec > 0 && procSec <= installSec + 1;' '    return pid > 0 && procSec > 0 && installSec > 0 && procSec <= installSec + 1;'
  mtf "pre-update compat skips MSBDABProcPredatesInstall guard" S '    if (!bundleID.length || !MSBDABProcPredatesInstall(pid, procSec, installSec, routeAnswered)) return;' '    if (!bundleID.length) return;'
  mtf "pre-update menusready accepts stale plist from another PID" S 'if (![raw isKindOfClass:[NSDictionary class]] || ![raw[@"p"] isKindOfClass:[NSNumber class]] || [raw[@"p"] intValue] != pid) return;' 'if (![raw isKindOfClass:[NSDictionary class]]) return;'
  mtf "pre-update candidate skips BSAction probe first" S '    return MSBDABSendEx(scene, channel, word, data, nil, nil, YES, probeWait, probeQueue,' '    return NO && MSBDABSend(scene, channel, word, data, nil, nil, probeQueue,'
fi
[ $rc = 0 ] && echo "test-appbridgeroute: all checks pass" || echo "test-appbridgeroute: FAILED"
exit $rc
