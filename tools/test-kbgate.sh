#!/bin/bash
# Source check of the keyboard gate's threads (1.7.1 item 9): SpringBoard's keyboard arbiter works on its own serial queue
# (com.apple.UIKit.keyboard-arbiter), not the main thread, so its hooks (StatusBar.x DMKBArbiterRequest / DMKBArbiterStatus) and the main thread's
# policy (DMKeyboardFocusBehindWindows) share their state only under gKBGateLock, the arbiter's clients are read on its queue only, and the
# originals are set before the hooks go in; on iPadOS 15-18 (1.7.4 item 2), with the 16-18 focus request. Run from anywhere; reads ../statusbar/StatusBar.x.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT   # (Wave 2 M07: a work folder for the concatenation)
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
python3 -I - "$W/m07/StatusBar.x" <<'PY'
import re, sys
lines = open(sys.argv[1], encoding='utf-8').read().split('\n')
src = '\n'.join(lines)
fails = 0
def check(ok, what):
    global fails
    print(("PASS  " if ok else "FAIL  ") + what)
    if not ok: fails += 1
def body(start):   # the text of the function whose definition starts with `start`, up to its closing brace at column 0
    i = src.find(start); j = src.find('\n}\n', i)
    return src[i:j] if i >= 0 and j > i else ''
# 1. the shared state: touched only between the lock and its unlock (its declarations aside)
shared = re.compile(r'\b(gKBHeldBack|gKBBehindBundles|gKBActiveBundle)\b')
locked, bad, uses = False, [], 0
for n, l in enumerate(lines, 1):
    if 'os_unfair_lock_lock(&gKBGateLock)' in l: locked = True
    if shared.search(l) and not re.match(r'static (NSSet|NSString|NSMutableSet)\b', l):
        uses += 1
        if not locked: bad.append(n)
    if 'os_unfair_lock_unlock(&gKBGateLock)' in l: locked = False
check(uses >= 6, f'the gate\'s shared state is used ({uses} places)')
check(not bad, 'the gate\'s shared state is touched only under gKBGateLock ' + (f'(not at lines {bad})' if bad else ''))
for hook in ['static void DMKBArbiterRequest(id self, SEL _cmd, id handler, BOOL steal) {', 'static void DMKBArbiterStatus(id self, SEL _cmd, id status, id handler) {']:
    b = body(hook)
    check(bool(b) and 'DMKBGateList(&behind, &active);' in b, f'{hook.split("(")[0][12:]} reads the list under the lock (DMKBGateList)')
    check(bool(b) and 'DMKBHoldBack(b);' in b, f'{hook.split("(")[0][12:]} notes a held-back app under the lock (DMKBHoldBack)')
# 2. the arbiter's clients: read on its queue only
# (counted as a selector made for a call, @"handlerForBundleID:"; the debug kbapi trigger only reads its type encoding, from a C string)
check(src.count('@"handlerForBundleID:"') == 1 and '@"handlerForBundleID:"' in body('static BOOL DMKBClientWantsKeys(id arb, NSString *bundle) {'),
      'the arbiter\'s clients are looked up in one place (DMKBClientWantsKeys)')
calls = [n for n, l in enumerate(lines, 1) if 'DMKBClientWantsKeys(' in l and not l.startswith('static BOOL DMKBClientWantsKeys')]
check(len(calls) >= 1 and all(any('dispatch_async(q, ^{' in lines[k - 1] for k in range(max(1, c - 2), c)) for c in calls),
      'DMKBClientWantsKeys runs only in a block on the arbiter\'s queue')
check('dispatch_queue_t q = DMKBArbiterQueue(arb);' in src and '"_queue"' in body('static dispatch_queue_t DMKBArbiterQueue(id arb) {'), 'that queue is the arbiter\'s own (its _queue)')
policy = body('static void DMKeyboardFocusBehindWindows(void) {')
check(bool(policy) and 'wantedState' not in policy and 'handlerFor' not in policy, 'the main thread\'s policy does not read the arbiter\'s clients itself')
# 3. the originals before the hooks
init = body('static void DMKBArbiterGateInit(void) {')
for o, h in [('o_KBArbiterRequest', 'DMKBArbiterRequest'), ('o_KBArbiterStatus', 'DMKBArbiterStatus')]:
    i, j = init.find(f'{o} = '), init.find(f'(IMP){h}, (IMP *)&{o}')
    check(0 <= i < j, f'{o} is set before {h} is hooked (the arbiter\'s queue may call it meanwhile)')
# 4. the gate off (the engine changed, Stage Manager, the debug switch): the pass stops early only when nothing of it is left -- no assertion, no
#    list, no app held back (code review, 30 Oct: a list set with no assertion taken stayed, and the arbiter dropped those apps' requests until a
#    respring); otherwise it runs through, which empties the list and the held-back set (with no hardware keyboard too: 1.8.7.4, audit L52;
#    the no-keyboard early return itself: test-kbnokeyboard.sh)
early = [l.strip() for l in policy.split('\n') if l.strip().startswith('if (!can') and l.strip().endswith('return;')]
check(len(early) == 1 and all(x in early[0] for x in ('!gKBBehind.count', '!DMKBGateHolds()')),
      'with the gate off the pass stops early only when no assertion, list or held-back app is left ' + (f'({early})' if len(early) != 1 else ''))
holds = body('static BOOL DMKBGateHolds(void) {')
check(bool(holds) and 'gKBBehindBundles.count' in holds and 'gKBHeldBack.count' in holds, 'DMKBGateHolds asks for both the list and the held-back set')
check('if (can) for (NSString *b in behind) if (scenesOf[b].count) [gate addObject:b];' in policy and 'DMKBSetGateList(gate.count ? [gate copy] : nil, [active copy]);' in policy
      and 'if (!can || !keyboard) DMKBClearHeldBack();' in policy, 'a pass with the gate off, or with no hardware keyboard, sets an empty list and empties the held-back set')
# 5. 1.7.4 item 2: the policy runs on iPadOS 15-18 (every call it makes is there with the same types on 16.7.7, 17.5.1 and 18.5), never with the
#    Stage Manager engine; the app at the front gets its keys back with SpringBoard's own focus request as 15 has it or as 16-18 have it (the
#    2-argument call is gone there: before 1.7.4 the give-back did nothing on 16)
can = [l.strip() for l in policy.split('\n') if l.strip().startswith('BOOL can = ')]
check(len(can) == 1 and 'osMajor >= 15 && osMajor <= 18' in can[0] and '!DMSMEngine()' in can[0] and "MSBDFocusHas(kfc, prevent, @\"@@:@@\")" in can[0],
      'the policy runs on iPadOS 15-18, type-checked, not with the Stage Manager engine ' + (f'({can})' if len(can) != 1 else ''))
req = body('static BOOL DMKBUserFocusRequest(id kfc, id scene, NSString *why) {')
check(bool(req) and '"v@:@@")' in req and '"v@:@@@?")' in req and 'userFocusRequestForScene:reason:completion:' in req,
      'the focus request is made as 15 has it (2 arguments) or as 16-18 have it (with a completion), each type-checked')
give = body('static void DMKBGiveBack(NSString *app) {')
check(bool(give) and 'DMKBUserFocusRequest(' in give and 'userFocusRequestForScene' not in give, 'the give-back goes through that request (no 15-only call of its own)')
print(f'{fails} failed'); sys.exit(1 if fails else 0)
PY
