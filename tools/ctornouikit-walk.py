#!/usr/bin/env python3
# ctornouikit-walk.py <tree> [-v]: tools/test-ctornouikit.sh's static half (GitHub #16). Every constructor of ours that runs in SpringBoard -- each
# part loader/Loader.c loads there (kSpringBoard, kUIKit: SpringBoard is a bundled UIKit process), the loaders themselves and the guard's notice --
# is walked through the calls it makes at once: C functions and macros of its part (its files from the Makefiles, with their quoted includes),
# blocks too, except a block handed to something that runs it later (dispatch_async / _after, a notify or notification handler, a timer, a
# completion). A constructor runs inside dyld's loading of its part, dyld's loader lock held: UIKit's first screen set-up there waited on
# FrontBoard's listener thread, which waited on that lock, and SpringBoard hung at every start (+[UIScreen screens] from Finder's Trash). Nothing
# reached may ask UIScreen anything, ask DMDispScreens, make a window or ask UIWindow for its windows.
# What the walk knows of the start: gDMInCtor is YES (StatusBar.x and Dock.x set it first thing in their %ctor): "if (gDMInCtor) ... return"
# ends a function there, "!gDMInCtor && f(" never calls f. And the guards of START below: each is a line that must still be in its function
# (else the walk fails: look again), with what keeps the code after it from running at the start.
# Prints each constructor with the number of functions it reaches and every hit with its call path; exits with the number of problems.
import os, re, sys, bisect

ROOT = os.path.abspath(sys.argv[1]); VERBOSE = '-v' in sys.argv

# ---- the guards that stop a function at the start (kind, function, the guard's text, the callee kept out, what at the start makes it so) ----
# kind "ret": the function returns at this line at the start -- nothing after it is walked; kind "cut": the callee named is not called at the
# start through this line (the rest of the function is walked).
START = [
    ('ret', 'DMLAApplyPrefs', 'if (age < 8.0) {', None,
     'Live Activities apply 8 s after SpringBoard\'s exec at the earliest (DMProcessAge): the constructor runs well before (and a very late one '
     'finds no bar copy or card to draw, where the screen is asked)'),
    ('ret', 'DMControlCenterActive', 'if (!gCCWindowSeen) return NO;', None,
     'gCCWindowSeen is set only by our hooks once SpringBoard has made Control Center\'s window'),
    ('ret', 'DMSysTouchN', 'if (phase == DMTouchWarm) { DMTouchscreenSenderID(sysClient); return; }', None,
     'the constructor\'s only call (DMTouchFixInit) is the warm-up: DMSysTouch(CGPointZero, DMTouchWarm)'),
    ('cut', 'DMCCPApplyStyle', 'UIViewController *ov = gCCPInConstructor ? nil : DMCCPFindOverlay();', 'DMCCPFindOverlay',
     'DMCCPanelInit sets gCCPInConstructor around its apply: no overlay looked for'),
    ('cut', 'DMCCPApplyStyle', 'if (ov.isViewLoaded) DMCCPBuildLive(ov);', 'DMCCPBuildLive', 'ov is nil there (above)'),
    ('cut', 'DMCCPApplyStyle', 'if (want == gCCPOn) { gCCPPending = NO; return; }', 'DMCCPGiveBack',
     'the give-back runs only when ours was on (gCCPOn), never at the start'),
    ('cut', 'DMCC18ApplyStyle', 'UIViewController *m = gCC18InConstructor ? nil : DMCC18FindMain();', 'DMCC18FindMain',
     'DMCC18Init sets gCC18InConstructor around its apply'),
    ('cut', 'DMCC18ApplyStyle', 'if (m.isViewLoaded) DMCC18Relayout(', 'DMCC18Relayout', 'm is nil there (above)'),
    ('cut', 'DMCC18ApplyStyle', 'if (m.isViewLoaded) DMCC18LayoutFollowsStyle(m);', 'DMCC18LayoutFollowsStyle', 'm is nil there (above)'),
    ('cut', 'DMBarSizeInstall', 'if (late && DMTVBarDisplayKey()) gDMTVBarSize = MSBDMenuBarSmall;', 'DMTVBarDisplayKey',
     'the constructor installs with late NO (DMBarSizeInit: DMBarSizeInstall(want, NO)); late YES only from a notify handler'),
    ('cut', 'DMFinderApplyPref', '    if (on) return;', 'DMNativeSetActive',
     'Finder switched off: at the start gFinderOn is NO, so the first apply returns at "on == gFinderOn" or at "if (on) return;"'),
    ('cut', 'DMFinderApplyPref', '    if (on) return;', 'DMNativeApplyLevel', 'the same'),
    ('cut', 'DMAMApply', 'else if (gDMAMStarted) {', 'DMAMRunningSync',
     'at the start DMALApplyPref calls it only to switch on (on != gDMALOn, which starts NO), and gDMAMStarted is set 3 s later (DMAMStartLook)'),
    ('cut', 'DMAMApply', 'else if (gDMAMStarted) {', 'DMAMDockCheck', 'the same'),
    ('cut', 'DMDockAutoHideSetOn', 'if ([UIApplication sharedApplication]) DMAutoHideApplyNow(', 'DMAutoHideApplyNow',
     'UIApplication\'s shared instance is nil until SpringBoard\'s main: the Dock\'s hooks answer its first layout (review 1.8.4 Pass 4 H1)'),
    ('cut', 'DMStartRunningIndicatorPoll', 'if (passNow && !blank) RIResyncDock();', 'RIResyncDock',
     'the constructor\'s pass is apply(NO): no resync then; the timer and the notify handlers resync later'),
    ('ret', 'MLWallpaperController', 'if (![UIApplication sharedApplication]) return nil;', None,
     'SBWallpaperController +sharedInstance calls +[UIScreen mainScreen] and aborts SpringBoard on 17/18 before UIApplication exists'),
    ('ret', 'MLProbePosterCap17IfNeeded', 'if (![UIApplication sharedApplication]) {', None,
     'poster capability probe defers until UIApplicationDidFinishLaunchingNotification when UIApplication is nil'),
]
# the start-time facts the guards above rest on, each a line that must be in that function
FACTS = [
    ('DMBarSizeInit', 'DMBarSizeInstall(want, NO);'),
    ('DMTouchFixInit', 'DMSysTouch(CGPointZero, DMTouchWarm);'),
    ('DMCCPanelInit', 'gCCPInConstructor = YES;'),
    ('DMCC18Init', 'gCC18InConstructor = YES;'),
    ('DMFinderApplyPref', 'if (on == gFinderOn) return;'),
    ('DMALApplyPref', 'if (on == gDMALOn) return;'),
    ('DMStartRunningIndicatorPoll', '    apply(NO);'),
    ('MLWallpaperController', 'if (![UIApplication sharedApplication]) return nil;'),
]

# ---- what may not be reached ----
BAD = re.compile(r'\[\s*UIScreen\s+\w+|\bUIScreen\s*\.\s*\w+|\bDMDispScreens\s*\(|\[\s*\[?\s*UIWindow\s+\w+|initWithWindowScene\s*:|\bMSBDMakeAlertWindow\s*\(|\[\s*SBWallpaper(?:Controller|PreviewSnapshotCache)\s+\w+')
BAD_STR = re.compile(r'(NSSelectorFromString\s*\(\s*|sel_registerName\s*\(\s*|DMCall\s*\([^,;]*,\s*)@?"(mainScreen|screens|initWithRole:debugName:|allWindowsIncludingInternalWindows:onlyVisibleWindows:)"|objc_getClass\s*\(\s*"SBWallpaper(?:Controller|PreviewSnapshotCache)"\s*\)')
# a block handed to one of these runs later, not in the constructor (a run loop observer's handler: at the run loop's activities, never inside
# dyld's loading -- the Desktop Picture's start-up look is added at load, 1.8.9.8)
ASYNC = re.compile(r'(dispatch_async|dispatch_after|dispatch_barrier_async|dispatch_group_notify|notify_register_dispatch|addObserverForName:[^;]*usingBlock:|'
                   r'Timer\w*:[^;]*block:|dispatch_source_set_\w+_handler|completion(Handler)?:|CompletionHandler:|DMMSWAsync\w*|DMMSWAfter|'
                   r'CFRunLoopPerformBlock|performBlock:|CFRunLoopObserverCreateWithHandler)\s*\(?[^;]*$')
KEYWORDS = {'if', 'for', 'while', 'switch', 'return', 'sizeof', 'do', 'else', 'catch', '__attribute__', 'defined', 'typeof', '__typeof__', 'case', 'alignof'}
problems = []

# ---- the structural rule (1.8.9.3; a Lock Screen constructor's SBWallpaperController +sharedInstance passed the names above: SpringBoard aborted
# on 17/18 at its start). Not a list of known bad names: nothing reached may MESSAGE a class of SpringBoard's side (SB, CS, PBUI, FB, CCUI, NC,
# BB: their +initialize and singletons set up screens and windows), however the class is named (written out, %c(), objc_getClass,
# objc_lookUpClass, NSClassFromString, or a variable set from one of them), nor hand such a class to a function that messages it (our DMCall,
# MLObjCall...); only the runtime's own look-ups (CLASS_SAFE: they never message the class) may have it. Nor may it make a UIKit view, window or
# controller, or ask a UIKit singleton (UIApplication's shared instance excepted: nil at the start, the guard used everywhere).
SBCLS = r'(?:SB|CS|PBUI|FB|CCUI|NC|BB)[A-Z]\w*'
LOOKUP = r'(?:(?:objc_getClass|objc_lookUpClass|NSClassFromString)\s*\(\s*@?"' + SBCLS + r'"\s*\)|%c\(\s*' + SBCLS + r'\s*\))'
SB_MSG = re.compile(r'\[\s*(?:' + LOOKUP + r'|' + SBCLS + r'\b)\s+[A-Za-z_]\w*')
SB_ARG = re.compile(r'\b([A-Za-z_]\w*)\s*\(\s*(?:\(\s*(?:id|Class)\s*\)\s*)?' + LOOKUP + r'\s*[,)]')
SB_VAR = re.compile(r'\b(?:Class|id)\s+(\w+)\s*=\s*(?:\(\s*(?:id|Class)\s*\)\s*)?' + LOOKUP)
UI_NEW = re.compile(r'\[\s*UI\w*(?:View|Window|Controller|Label|Button|Field|Bar|Control|Switch|Slider|Cell)\w*\s+(?:alloc|new|allocWithZone)\b')
UI_SHARED = re.compile(r'\[\s*UI\w+\s+shared(?!Application\b)\w*')
NO_APP = re.compile(r'(?:^|[;{}\n])\s*if\s*\(\s*(?:!\s*\[\s*UIApplication\s+sharedApplication\s*\]|!\s*UIApplication\s*\.\s*sharedApplication|'
                    r'\[\s*UIApplication\s+sharedApplication\s*\]\s*==\s*nil)\s*\)\s*(\{|return\b)')
CLASS_SAFE = {'class_getInstanceMethod', 'class_getClassMethod', 'class_getInstanceVariable', 'class_getClassVariable', 'class_getMethodImplementation',
              'class_respondsToSelector', 'class_getSuperclass', 'class_conformsToProtocol', 'class_getName', 'class_isMetaClass', 'class_copyMethodList',
              'class_copyIvarList', 'class_copyPropertyList', 'class_getProperty', 'class_addMethod', 'class_replaceMethod', 'class_addIvar',
              'class_addProtocol', 'class_addProperty', 'class_getVersion', 'class_getImageName', 'object_getClass', 'MSHookMessageEx',
              'method_getTypeEncoding', 'NSStringFromClass', 'objc_allocateClassPair', 'if', 'while', 'return', 'sizeof'}
# a class asked only about itself (no instance, no singleton made): its +initialize runs, nothing else of it
INTROSPECT = {'class', 'superclass', 'instancesRespondToSelector', 'respondsToSelector', 'isSubclassOfClass', 'instanceMethodForSelector',
              'methodForSelector', 'conformsToProtocol', 'instanceMethodSignatureForSelector', 'isKindOfClass', 'isMemberOfClass'}
# what must run at the start and is safe there: (function, the line it is, why); each line must still be in its function (else: look again)
EARLY = [
    ('DMSMProbeSizedThreshold', 'id a = [[c alloc] init];',
     'a fresh SBDisplayItemLayoutAttributes is a plain value object (no screen, window or singleton): Stage Manager\'s read-only check asks Apple\'s '
     'own size arithmetic of one (window model "sized", iPadOS 16.0 / 16.1), from the constructor too when the stock status bar is on'),
]

def first_param(s, fa):
    # the name of a function's (or macro's) first parameter: the last word of its first one, in the head before its body at fa
    m = re.search(r'\(([^()]*(?:\([^()]*\)[^()]*)*)\)[^(){};]*$', s[max(0, fa - 600):fa])
    if not m or not m.group(1).strip() or m.group(1).strip() == 'void': return None
    w = re.findall(r'[A-Za-z_]\w*', m.group(1).split(',')[0])
    return w[-1] if w else None

def messages_param(callee, funcs, s, depth=0, seen=None):
    # does our function (or macro) callee message the class it is handed first (or hand it on to one that does)?
    if callee in CLASS_SAFE: return False
    if callee not in funcs or depth > 5: return True
    seen = seen or set()
    if callee in seen: return False
    seen.add(callee)
    for fa, fz in funcs[callee]:
        p = first_param(s, fa)
        if p is None: return True
        body = s[fa:fz]
        if re.search(r'\[\s*' + re.escape(p) + r'\s+[A-Za-z_]\w*', body): return True
        if re.search(r'objc_msgSend\w*\s*\)?\s*\(\s*(?:\(\s*\w+\s*\)\s*)?' + re.escape(p) + r'\b', body): return True
        for m in re.finditer(r'\b([A-Za-z_]\w*)\s*\(\s*(?:\(\s*(?:id|Class)\s*\)\s*)?' + re.escape(p) + r'\s*[,)]', body):
            if m.group(1) != callee and messages_param(m.group(1), funcs, s, depth + 1, seen): return True
    return False

def structural_hits(name, t, funcs, s):
    # [(offset in t, what)] of the structural rule in one function's start-time text t (comments out, strings kept)
    out = [(m.start(), m.group(0)) for m in SB_MSG.finditer(t) if m.group(0).split()[-1] not in INTROSPECT]
    out += [(m.start(), m.group(0)) for m in UI_NEW.finditer(t)]
    out += [(m.start(), m.group(0)) for m in UI_SHARED.finditer(t)]
    for m in SB_ARG.finditer(t):
        if messages_param(m.group(1), funcs, s): out.append((m.start(), m.group(0)))
    for v in set(m.group(1) for m in SB_VAR.finditer(t)):
        for m in re.finditer(r'\[\s*' + re.escape(v) + r'\s+([A-Za-z_]\w*)', t):
            if m.group(1) not in INTROSPECT: out.append((m.start(), m.group(0) + ' (' + v + ' is a SpringBoard class)'))
        for m in re.finditer(r'\b([A-Za-z_]\w*)\s*\(\s*(?:\(\s*(?:id|Class)\s*\)\s*)?' + re.escape(v) + r'\s*[,)]', t):
            if messages_param(m.group(1), funcs, s): out.append((m.start(), m.group(0) + ' (' + v + ' is a SpringBoard class)'))
    for fn, line, why in EARLY:
        k = t.find(line) if fn == name else -1
        if k >= 0: out = [(o, w) for o, w in out if not k <= o < k + len(line)]
    return out

def expand(path, seen, out):
    path = os.path.normpath(path)
    if path in seen or not os.path.exists(path): return
    seen.add(path)
    with open(path, errors='replace') as f:
        for i, line in enumerate(f, 1):
            m = re.match(r'\s*#\s*(?:include|import)\s+"([^"]+)"', line)
            if m and os.path.exists(os.path.join(os.path.dirname(path), m.group(1))):
                out.append((path, i, '\n')); expand(os.path.join(os.path.dirname(path), m.group(1)), seen, out); continue
            out.append((path, i, line))

STRIP_RE = re.compile(r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\[\s\S]|[^"\\\n])*["\n]?|\'(?:\\[\s\S]|[^\'\\\n])*[\'\n]?')
CHARS_TRANS = str.maketrans('{}()^;[]', '        ')
BRACE_RE = re.compile(r'[{}]')
TOP_RE = re.compile(r'[;{}\n]')
FN_HEAD_RE = re.compile(r'\b([A-Za-z_]\w*)\s*\(([^()]*(?:\([^()]*\)[^()]*)*)\)\s*(?:__attribute__\s*\(\([^)]*\)\)\s*)*$')
OBJC_HEAD_RE = re.compile(r'(^|\n)\s*[-+]\s*\(')

def strip(text, keep_strings):
    # comments out; string contents kept (keep_strings) or blanked; newlines kept, so offsets map to lines
    def repl(m):
        s = m.group(0)
        c0 = s[0]
        if c0 == '/':
            if s[1] == '/': return ' ' * len(s)
            return (' ' * len(s)) if '\n' not in s else ''.join('\n' if ch == '\n' else ' ' for ch in s)
        has_end = len(s) >= 2 and (s[-1] == '\n' or (s[-1] == c0 and (len(s[1:-1]) - len(s[1:-1].rstrip('\\'))) % 2 == 0))
        seg = s[1:-1] if has_end else s[1:]
        seg = seg.translate(CHARS_TRANS) if (keep_strings and c0 == '"') else (' ' * len(seg))
        return (c0 + seg + c0) if has_end else (c0 + seg)
    return STRIP_RE.sub(repl, text)

def match_brace(s, b):
    d = 0
    for m in BRACE_RE.finditer(s, b):
        d += 1 if m.group(0) == '{' else -1
        if d == 0: return m.start()
    return len(s) - 1

def find_functions(s, funcs):
    n = len(s); last = 0; pos = 0
    while pos < n:
        m_top = TOP_RE.search(s, pos)
        if not m_top: break
        i = m_top.start(); c = m_top.group(0)
        if c == '{':
            head = s[last:i].strip()
            j = match_brace(s, i)
            m = FN_HEAD_RE.search(head)
            lastline = head.split('\n')[-1].strip() if head else ''
            if m and m.group(1) not in KEYWORDS and not OBJC_HEAD_RE.search(head) and not lastline.startswith(('@', '%')) and not head.endswith('='):
                funcs.setdefault(m.group(1), []).append((i, j + 1))
            pos = j + 1; last = pos; continue
        if c in ';}': last = i + 1; pos = i + 1
        else:
            k = s.find('\n', i + 1); k = n if k < 0 else k
            if s[i + 1:k].lstrip().startswith(('#', '%', '@')): last = k
            pos = i + 1

def blocks(body):
    out = []
    for m in re.finditer(r'\^\s*(?:[A-Za-z_][\w\s\*]*)?\s*(\([^()]*\))?\s*\{', body):
        b = body.index('{', m.start()); e = match_brace(body, b)
        pre = body[max(0, m.start() - 600):m.start()]
        pre = pre[max(pre.rfind(';'), pre.rfind('{'), pre.rfind('}')) + 1:]
        out.append((m.start(), e + 1, pre))
    return out

FWD_BODY = re.compile(r'^\{ (return )?MSBD\w+\([^;{}]*\); \}$')

def sync_part(name, body, base, s):
    # the body as it runs at the start: async blocks blanked; "if (gDMInCtor) ... return" ends it; START's guards applied
    keep = list(body)
    for st, en, pre in blocks(body):
        if ASYNC.search(pre):
            for k in range(st, en):
                if keep[k] != '\n': keep[k] = ' '
    t = ''.join(keep)
    cut = set()
    m = re.search(r'\n\s*if\s*\(\s*(?:gDMInCtor|MSBDIsInCtor\s*\(\s*\))\s*\)\s*(\{|return\b)', t)
    if m:
        e = match_brace(t, t.index('{', m.start())) if m.group(1) == '{' else t.index(';', m.start())
        if re.search(r'\breturn\b', t[m.start():e + 1]): t = t[:e + 1]
    for g in re.finditer(r'!\s*(?:gDMInCtor|MSBDIsInCtor\s*\(\s*\))\s*&&\s*([A-Za-z_]\w*)\s*\(', t): cut.add(g.group(1))
    # UIApplication's shared instance is nil until SpringBoard's main: "if (![UIApplication sharedApplication]) ... return" ends the function there
    m = NO_APP.search(t)
    if m:
        e = match_brace(t, t.index('{', m.end() - 1)) if m.group(1) == '{' else t.find(';', m.start())
        if e >= 0 and re.search(r'\breturn\b', t[m.start():e + 1]): t = t[:e + 1]
    for kind, fn, guard, callee, why in START:
        if fn != name: continue
        raw = s[base:base + len(body)]
        k = raw.find(guard)
        if k < 0:
            # (Wave 1: StatusBar.x reaches a function moved into a module .m through a one-line forwarder, the header's
            #  static inline DMFoo(void) { MSBDFoo(); }: the walk goes on through it to the moved body, where the guard is checked)
            if FWD_BODY.match(' '.join(raw.split())): continue
            problems.append('the start guard of %s is gone (%r): %s -- look again' % (name, guard, why)); continue
        if kind == 'ret': t = t[:k + len(guard)]
        else: cut.add(callee)
    return t, cut

def parts():
    # SpringBoard's parts: Loader.c's tables (both lines), entries with kSpringBoard or kUIKit
    src = open(os.path.join(ROOT, 'loader/Loader.c')).read()
    names = set()
    for m in re.finditer(r'\{\s*"(\w+)",\s*([^}]*)\}', src):
        if re.search(r'\bk(SpringBoard|UIKit)\b', m.group(2)): names.add(m.group(1))
    files = {}
    for dp, dn, fn in os.walk(ROOT):
        if '/third_party' in dp or '/tools' in dp or '/.git' in dp: continue
        if 'Makefile' not in fn: continue
        mk = open(os.path.join(dp, 'Makefile')).read().replace('\\\n', ' ')
        for m in re.finditer(r'(?m)^(\w+)_FILES\s*\+?=\s*(.*)$', mk):
            if m.group(1) in names: files.setdefault(m.group(1), []).extend(os.path.join(dp, x) for x in m.group(2).split())
    missing = sorted(names - set(files))
    if missing: problems.append('no source files found for the SpringBoard part(s) %s' % ', '.join(missing))
    out = sorted(files.items())
    out.append(('MacStatusBar/MacDock (loader)', [os.path.join(ROOT, 'loader/Loader.c')]))
    out.append(('MacCrashNotice (the guard\'s notice)', [os.path.join(ROOT, 'loader/CrashNotice.m')]))
    out.append(('MacPerfProbe (debug builds)', [os.path.join(ROOT, 'loader/PerfProbe.m')]))
    return out

def walk_part(pname, files):
    lines = []; seen = set()
    for f in files: expand(f, seen, lines)
    text = ''.join(l for _, _, l in lines)
    s = strip(text, True)
    starts = []; pos = 0
    for _, _, l in lines: starts.append(pos); pos += len(l)
    def where(off):
        k = bisect.bisect_right(starts, off) - 1
        return '%s:%d' % (os.path.relpath(lines[k][0], ROOT), lines[k][1])
    funcs = {}; find_functions(s, funcs)
    for m in re.finditer(r'(?m)^[ \t]*#[ \t]*define[ \t]+([A-Za-z_]\w*)\(([^)]*)\)[ \t]*((?:.*\\\n)*.*)$', s):
        funcs.setdefault(m.group(1), []).append((m.start(3), m.end(3)))
    ctors = [m for m in re.finditer(r'(%ctor\s*\{|__attribute__\s*\(\(\s*constructor\s*\)\)[^{;]*\{)', s)]
    total = 0
    for cm in ctors:
        b = s.index('{', cm.start()); e = match_brace(s, b)
        label = '%s %s' % (pname, where(cm.start()))
        seen_fn = {}; todo = [('<ctor>', b, e + 1, [])]; hits = []
        while todo:
            name, a, z, path = todo.pop(0)
            key = (name, a)
            if key in seen_fn: continue
            seen_fn[key] = path
            body = s[a:z]
            t, cut = sync_part(name, body, a, s)
            tb = re.sub(r'(?<!@)"[^"\n]*"', lambda q: '"' + ' ' * (len(q.group(0)) - 2) + '"', t)
            for mm in BAD.finditer(tb): hits.append((name, where(a + mm.start()), mm.group(0), path))
            for mm in BAD_STR.finditer(t): hits.append((name, where(a + mm.start()), mm.group(0), path))
            for off, what in structural_hits(name, t, funcs, s): hits.append((name, where(a + off), what, path))
            for cmm in re.finditer(r'\b([A-Za-z_]\w*)\s*\(', tb):
                callee = cmm.group(1)
                if callee == name or callee in cut or callee not in funcs: continue
                for (fa, fz) in funcs[callee]:
                    if (callee, fa) not in seen_fn: todo.append((callee, fa, fz, path + [name]))
        print('%s: %d function(s) reached at once' % (label, len(seen_fn)))
        if VERBOSE:
            for (fn, _), p in sorted(seen_fn.items()): print('    reached %s <- %s' % (fn, ' > '.join(p[-3:]) or '-'))
        for name, loc, what, path in hits:
            print('FAIL  %s reaches %s at %s (%s)' % (label, what.strip(), loc, ' > '.join(path + [name])))
        total += len(hits)
    return total, len(ctors), funcs, s

n = 0; nctor = 0; allfuncs = {}
for pname, files in parts():
    h, c, funcs, s = walk_part(pname, files)
    n += h; nctor += c
    for name in funcs:
        allfuncs.setdefault(name, []).extend(s[a:z] for a, z in funcs[name])
for fn, line, why in EARLY:
    if not any(line in b for b in allfuncs.get(fn, [])): problems.append('the start allowlist\'s line "%s" is not in %s (%s) -- look again' % (line, fn, why))
for fn, fact in FACTS:
    if not any(fact in b for b in allfuncs.get(fn, [])): problems.append('the start fact "%s" is not in %s: a START guard rests on it -- look again' % (fact, fn))
# the flag itself: set first thing in the SpringBoard core's %ctor (MSBDCoreInit.x since Wave 2 M02, StatusBar.x before) and Dock.x's %ctor,
# cleared at every way out of them (cleanup), and shared without duplication when the core's %ctor and gDMInCtor sit in separate units.
sb_ctor = 'statusbar/MSBDCoreInit.x' if os.path.exists(os.path.join(ROOT, 'statusbar/MSBDCoreInit.x')) else 'statusbar/StatusBar.x'
for f in (sb_ctor, 'dock/Dock.x'):
    src = strip(open(os.path.join(ROOT, f)).read(), True)
    m = re.search(r'%ctor\s*\{\s*BOOL inCtor __attribute__\(\(cleanup\(DMCtorOver\), unused\)\) = gDMInCtor = YES;', src)
    if not m: problems.append('%s: its %%ctor does not set gDMInCtor first thing (BOOL inCtor __attribute__((cleanup(DMCtorOver), unused)) = gDMInCtor = YES;)' % f)
    if not re.search(r'static void DMCtorOver\(BOOL \*inCtor\) \{ gDMInCtor = NO; \}', src): problems.append('%s: no DMCtorOver clearing gDMInCtor' % f)
    if f == 'statusbar/MSBDCoreInit.x':
        sb_path = os.path.join(ROOT, 'statusbar/StatusBar.x')
        sb_src = strip(open(sb_path).read(), True) if os.path.exists(sb_path) else ''
        if re.search(r'%ctor\s*\{', sb_src):
            problems.append('statusbar/StatusBar.x: unexpected second %%ctor while statusbar/MSBDCoreInit.x hosts %%ctor')
        in_init = bool(re.search(r'static BOOL gDMInCtor = NO;', src))
        in_sb = bool(re.search(r'static BOOL gDMInCtor = NO;', sb_src))
        if in_init and in_sb:
            problems.append('statusbar/MSBDCoreInit.x: duplicate static BOOL gDMInCtor (also in statusbar/StatusBar.x)')
        elif in_sb:
            if not re.search(r'#\s*(?:import|include)\s+"MSBDCoreInitCore\.h"', src):
                problems.append('statusbar/MSBDCoreInit.x: missing #import "MSBDCoreInitCore.h" for gDMInCtor bridge')
            core_h_path = os.path.join(ROOT, 'statusbar/MSBDCoreInitCore.h')
            core_h = strip(open(core_h_path).read(), True) if os.path.exists(core_h_path) else ''
            if not re.search(r'#\s*define\s+gDMInCtor\s+\(\*MSBDInitCore_gDMInCtor_ref\(\)\)', core_h):
                problems.append('statusbar/MSBDCoreInitCore.h: missing #define gDMInCtor (*MSBDInitCore_gDMInCtor_ref())')
            if not re.search(r'MSBDInitCore_gDMInCtor_ref\(void\)\s*\{\s*return &gDMInCtor;\s*\}', sb_src):
                problems.append('statusbar/StatusBar.x: missing MSBDInitCore_gDMInCtor_ref() returning &gDMInCtor')
            if not re.search(r'\bBOOL MSBDIsInCtor\(void\)\s*\{\s*return gDMInCtor;\s*\}', sb_src):
                problems.append('statusbar/StatusBar.x: no MSBDIsInCtor() returning gDMInCtor')
        elif in_init:
            if not re.search(r'\bBOOL MSBDIsInCtor\(void\)\s*\{\s*return gDMInCtor;\s*\}', src):
                problems.append('%s: no MSBDIsInCtor() returning gDMInCtor' % f)
        else:
            problems.append('%s: no gDMInCtor' % f)
    else:
        if not re.search(r'static BOOL gDMInCtor = NO;', src): problems.append('%s: no gDMInCtor' % f)
        if f == 'statusbar/StatusBar.x' and not re.search(r'\bBOOL MSBDIsInCtor\(void\)\s*\{\s*return gDMInCtor;\s*\}', src):
            problems.append('%s: no MSBDIsInCtor() returning gDMInCtor' % f)
for p in problems: print('FAIL  ' + p)
print('ctornouikit-walk: %d constructor(s), %d hit(s), %d other problem(s)' % (nctor, n, len(problems)))
sys.exit(min(n + len(problems), 99))
