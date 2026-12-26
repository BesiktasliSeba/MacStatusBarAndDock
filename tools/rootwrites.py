#!/usr/bin/env python3
"""rootwrites.py -- where the programs of the package that run as root write by name (1.9.5.1).

The rule (Hardening 3d-2, macsettings/sshtoggled/main.m): a file in a folder of the user's is written AS the user (AsMobile), or through an opened
folder; everything else a root program writes lies in a folder of root's. This scan reads the root programs' sources, the shared headers they take in
(only the functions they reach) and the package scripts, looks at every call that writes, makes, moves, owns or sets the mode of something BY NAME,
and follows the name back to where it begins: defines, variables of the function, the arguments every caller gives.

  root      the name begins in a folder of root's (ROOT below, never one with a ".." in it): fine
  user-ok   in a folder of the user's, inside AsMobile or after the program has become the user: fine
  USER      in a folder of the user's, as root: FAILS
  UNKNOWN   it can't be told: FAILS, unless tools/rootwrites-known.txt names the call, its function and why it is right
That list also says where a name begins that comes out of checked data ("begins", for one function). One line excuses one call; a line that fits
nothing any more fails too. A chown, a chmod, a rename or a write by name in a folder of the user's, as root, can't be excused by the list, an open
only when it follows no link and empties nothing.

What it does not look at: removing by name (unlink, rm), writes a framework or another program makes that is only handed a name, a name put together
in pieces by hand (memcpy), a call through a pointer or under another name of its own. Those stay a reader's work.

Every program the package puts into /usr/libexec must be in PROGRAMS below, or be named in NOT_ROOT with the reason.

usage: rootwrites.py [--root TREE] [--known FILE] [--only PROGRAM|scripts] [--all]        exit 0 clean, 1 findings, 2 it could not look
"""
import os
import re
import sys

PROGRAMS = {   # each root program: its folder, the files it starts from (the Makefile's own list must be the same)
    'sshtoggled': ('macsettings/sshtoggled', ('main.m',)),
    'msbdwebapp': ('webapps/helper', ('main.m',)),
    'msbdcharge': ('chargehelper', ('main.m',)),
    'msbdeject': ('ejecthelper', ('main.m',)),
    'msbdtvpointer': ('tvpointerhelper', ('main.c',)),
}
NOT_ROOT = {   # name -> why it never writes as root
    'msbdarchive': 'started by the root helper, it gives root up for good before it opens, reads or writes anything (archivehelper/main.m Run; '
                   'tools/test-archivehelper.sh checks that order and that nothing in main or before that step writes)',
}
SCRIPTS = ('layout/DEBIAN/preinst', 'layout/DEBIAN/postinst', 'layout/DEBIAN/prerm', 'layout/DEBIAN/postrm')
USER = re.compile(r'^(/private)?(/var/jb)?/var/mobile(/|$)|^~|^/var/jb/var/mobile')
ROOT = re.compile(r'^(/private)?(/var/jb)?/(usr|bin|sbin|etc|Library|Applications|System|basebin|var/(lib|log|run|root|db|cache))(/|$)|^/dev/null$')
DOTS = re.compile(r'(^|/)\.\.(/|$)')
# C calls: name -> which arguments are the names written to (0-based)
CALLS = {
    'chown': (0,), 'lchown': (0,), 'chmod': (0,), 'lchmod': (0,), 'fopen': (0,), 'freopen': (0,), 'creat': (0,), 'truncate': (0,), 'mkdir': (0,),
    'rename': (0, 1), 'renamex_np': (0, 1), 'symlink': (1,), 'link': (1,), 'copyfile': (1,), 'mkstemp': (0,), 'mkdtemp': (0,), 'open': (0,),
    'open_dprotected_np': (0,), 'utimes': (0,), 'setxattr': (0,), 'mknod': (0,), 'mkfifo': (0,),
    'mkstemps': (0,), 'mkostemp': (0,), 'mkostemps': (0,), 'mkdtempat_np': (1,), 'mkstemp_dprotected_np': (0,), 'mkpath_np': (0,), 'openx_np': (0,),
    'open64': (0,), 'clonefile': (1,), 'fclonefileat': (2,), 'lutimes': (0,), 'chflags': (0,), 'lchflags': (0,), 'setattrlist': (0,),
    'exchangedata': (0, 1), 'chmodx_np': (0,), 'removexattr': (0,), 'acl_set_file': (0,), 'acl_set_link_np': (0,), 'mkfifox_np': (0,),
    'CGImageDestinationCreateWithURL': (0,), 'CFWriteStreamCreateWithFile': (1,), 'CFURLWriteDataAndPropertiesToResource': (0,),
}
# calls in an opened folder: name -> (its folder, the name) pairs, and where the flags stand (None: it has none)
AT = {'openat': (((0, 1),), 2), 'openat_dprotected_np': (((0, 1),), 2), 'mkdirat': (((0, 1),), None), 'renameat': (((0, 1), (2, 3)), None),
      'renameatx_np': (((0, 1), (2, 3)), None), 'fchownat': (((0, 1),), 4), 'fchmodat': (((0, 1),), 3), 'symlinkat': (((1, 2),), None),
      'linkat': (((2, 3),), None), 'clonefileat': (((2, 3),), None), 'utimensat': (((0, 1),), 3), 'mkfifoat': (((0, 1),), None),
      'mknodat': (((0, 1),), None), 'setattrlistat': (((0, 1),), 5)}
OPENS = {'open': 1, 'open64': 1, 'open_dprotected_np': 1, 'openat': 2, 'openat_dprotected_np': 2}
ONLY_READS = {'O_RDONLY', 'O_CLOEXEC', 'O_NOFOLLOW', 'O_NOFOLLOW_ANY', 'O_NONBLOCK', 'O_NDELAY', 'O_DIRECTORY', 'O_EVTONLY', 'O_SEARCH', 'O_NOCTTY', 'O_SYMLINK', '0'}

# Objective-C: the message part in front of the name written to
SENDS = ('writeToFile:', 'toPath:', 'createDirectoryAtPath:', 'createFileAtPath:', 'ofItemAtPath:', 'fileHandleForWritingAtPath:',
         'outputStreamToFileAtPath:', 'createSymbolicLinkAtPath:', 'fileHandleForUpdatingAtPath:', 'initToFileAtPath:', 'initForWritingAtPath:',
         'replaceItemAtPath:')
URLS = ('writeToURL:', 'toURL:', 'createDirectoryAtURL:', 'createSymbolicLinkAtURL:', 'fileHandleForWritingToURL:', 'fileHandleForUpdatingURL:',
        'outputStreamWithURL:', 'initWithURL: append:', 'replaceItemAtURL:', 'linkItemAtURL:')
READS = re.compile(r'"(r|rb)"')
WORDS = re.compile(r'[A-Za-z_]\w*')
KEYWORDS = {'if', 'for', 'while', 'switch', 'return', 'sizeof', 'do', 'else', 'case', 'defined', '__typeof__', 'typeof', '__attribute__'}


def blank_comments(s):
    """Comments made blanks (the lines stay the same); strings stay."""
    out, i, n = [], 0, len(s)
    while i < n:
        c = s[i]
        if c == '/' and i + 1 < n and s[i + 1] == '/':
            while i < n and s[i] != '\n':
                out.append(' '); i += 1
        elif c == '/' and i + 1 < n and s[i + 1] == '*':
            while i < n and not (s[i] == '*' and i + 1 < n and s[i + 1] == '/'):
                out.append('\n' if s[i] == '\n' else ' '); i += 1
            out.append('  '); i += 2
        elif c in '"\'':
            j = i + 1
            while j < n and s[j] != c and s[j] != '\n':
                j += 2 if s[j] == '\\' else 1
            out.append(s[i:j + 1]); i = j + 1
        else:
            out.append(c); i += 1
    return ''.join(out)


def blank_strings(s):
    """The same text with the inside of every string made x: for counting brackets and commas."""
    return re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', lambda m: m.group(0)[0] + 'x' * (len(m.group(0)) - 2) + m.group(0)[-1], s)


def closing(s, at):
    """Where the bracket opened at `at` closes (s: strings blanked)."""
    depth = 0
    for i in range(at, len(s)):
        if s[i] in '([{':
            depth += 1
        elif s[i] in ')]}':
            depth -= 1
            if depth == 0:
                return i
    return len(s) - 1


def split_args(text):
    """The arguments of a call, at its own commas."""
    flat, out, depth, last = blank_strings(text), [], 0, 0
    for i, c in enumerate(flat):
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
        elif c == ',' and depth == 0:
            out.append(text[last:i]); last = i + 1
    out.append(text[last:])
    return [a.strip() for a in out]


def written(call, args):
    """Whether this open is for writing: every one whose flags are not plainly those of reading (a variable counts as writing)."""
    at = OPENS[call]
    return at >= len(args) or any(w not in ONLY_READS for w in re.split(r'[|\s()]+', args[at]) if w)


class Function:
    def __init__(self, name, params, path, line, body, start):
        self.name, self.params, self.path, self.line, self.body, self.start = name, params, path, line, body, start
        self.flat, self.at = blank_strings(body), None


class Source:
    """One file: its defines, its functions, what it includes."""
    def __init__(self, root, path):
        self.path = path
        with open(os.path.join(root, path), encoding='utf-8') as f:
            raw = f.read()
        lines, skip = raw.split('\n'), False
        for i, l in enumerate(lines):   # (what only the Mac test has is not in the package: "#if MSBDWA_MACTEST" up to its #else or #endif)
            if skip and re.match(r'\s*#\s*(if|el|endif)', l):
                skip = False
            if skip:
                lines[i] = ''
            skip = skip or bool(re.match(r'\s*#\s*if\s+MSBDWA_MACTEST\s*$', l))
        self.text = blank_comments('\n'.join(lines))
        self.includes = [os.path.normpath(os.path.join(os.path.dirname(path), i)) for i in re.findall(r'^\s*#\s*(?:include|import)\s+"([^"]+)"', self.text, re.M)]
        joined = self.text.replace('\\\n', '  ')
        self.defines = {}
        self.macros = {}   # (a define with arguments: its body counts where it is used)
        for m in re.finditer(r'^\s*#\s*define\s+(\w+)(\(([^)]*)\))?[ \t]*(.*)$', joined, re.M):
            if m.group(2):
                self.macros[m.group(1)] = ([p.strip() for p in m.group(3).split(',')], m.group(4).strip())
            else:
                self.defines.setdefault(m.group(1), []).append(m.group(4).strip())
        self.functions, self.globals = [], []
        for m in re.finditer(r'^\s*#\s*define\s+(\w+)(?:\(([^)]*)\))?[ \t]*(.*)$', self.text.replace('\\\n', '\x01 '), re.M):   # (a define that writes counts as a function)
            if re.search(r'(?<![\w.>])(%s)\s*\(|\b(%s)' % ('|'.join(list(CALLS) + list(AT)), '|'.join(SENDS + URLS)), blank_strings(m.group(3))):
                g = Function(m.group(1), [p.strip() for p in (m.group(2) or '').split(',')], path, 0, '{' + m.group(3).replace('\x01', ' ') + '}', 0)
                before = self.text.replace('\\\n', '\x01 ')[:m.start(1)]
                g.at = before.count('\n') + before.count('\x01') + 1
                self.functions.append(g)
        self.debug, stack = set(), []   # (the lines that only a debug build has)
        for no, l in enumerate(self.text.split('\n'), 1):
            d = re.match(r'\s*#\s*(if|ifdef|ifndef|elif|else|endif)\b\s*(.*)', l)
            if d and d.group(1).startswith('if'):
                stack.append(bool(re.match(r'(DEBUG|defined\(DEBUG\))\s*$', d.group(2))) and d.group(1) != 'ifndef')
            elif d and d.group(1) == 'endif' and stack:
                stack.pop()
            elif d and stack:
                stack[-1] = False
            if any(stack):
                self.debug.add(no)
        nohash = re.sub(r'^[ \t]*#(?:[^\n]*\\\n)*[^\n]*$', lambda m: re.sub(r'[^\n]', ' ', m.group(0)), self.text, flags=re.M)
        flat, i, last = blank_strings(nohash), 0, 0
        while i < len(flat):
            c = flat[i]
            if c in '([':
                i = closing(flat, i) + 1
            elif c == '{':
                end = closing(flat, i)
                head = nohash[last:i]
                m, bh = None, blank_strings(head)
                way = re.search(r'(?m)^\s*[-+]\s*\([^\n]*(?:\n[^\n;]*)*$', bh)   # (a method: known by its own words, asked by nobody we can see)
                if way:
                    says = head[way.start():]
                    parts = re.findall(r'(\w+)\s*:\s*\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)\s*(\w+)', says)
                    name = ''.join(p[0] + ':' for p in parts) or re.sub(r'^\s*[-+]\s*\((?:[^()]|\([^()]*\))*\)\s*', '', says).strip()
                    self.functions.append(Function('-' + name, [p[1] for p in parts], path, nohash.count('\n', 0, i) + 1, nohash[i:end + 1], i))
                    last = i = end + 1
                    continue
                for m2 in re.finditer(r'(\w+)\s*\(', blank_strings(head)):
                    if m2.group(1) not in KEYWORDS:
                        m = m2
                        break
                if m and '=' not in blank_strings(head)[:m.start()]:
                    p = head[m.end():closing(blank_strings(head), m.end() - 1)]
                    names = []
                    for a in split_args(p):
                        block = re.match(r'.*\(\^\s*(\w+)\)', a)
                        w = WORDS.findall(re.sub(r'\[[^\]]*\]', '', a))
                        names.append(block.group(1) if block else (w[-1] if w else ''))
                    self.functions.append(Function(m.group(1), names, path, nohash.count('\n', 0, i) + 1, nohash[i:end + 1], i))
                else:
                    self.globals.append(nohash[last:end + 1])
                last = i = end + 1
            elif c == ';':
                self.globals.append(nohash[last:i + 1]); last = i = i + 1
            else:
                i += 1
        self.lines = nohash


class Scan:
    def __init__(self, root, told=None):
        self.root, self.sources, self.hits, self.problems = root, {}, [], []
        self.told = told or {}   # ((file, function, expression) -> [line of the list, where it begins, times used])

    def load(self, path):
        if path in self.sources:
            return self.sources[path]
        if not os.path.isfile(os.path.join(self.root, path)):
            return None
        s = self.sources[path] = Source(self.root, path)
        for i in s.includes:
            self.load(i)
        return s

    def program(self, name, folder, starts):
        self.sources = {}
        for f in starts:
            if not self.load(os.path.join(folder, f)):
                self.problems.append('%s: %s is not there' % (name, os.path.join(folder, f)))
                return
        self.defines, self.macros, self.byname, self.globals = {}, {}, {}, {}
        for s in self.sources.values():
            for k, v in s.defines.items():
                self.defines.setdefault(k, []).extend(v)
            self.macros.update(s.macros)
            for f in s.functions:
                self.byname.setdefault(f.name, []).append(f)
            for g in s.globals:
                m = re.match(r'(?s)^[^=(]*?\b(\w+)\s*(?:\[[^\]]*\]\s*)*=(.*?);?\s*$', g)
                if m:
                    self.globals.setdefault(m.group(1), []).append(m.group(2))
        # what runs here: every function of the program's own files, and of the shared headers what those reach
        reached = [f for s in self.sources.values() if s.path.startswith(folder + '/') for f in s.functions]
        seen = {id(f) for f in reached}
        todo = list(reached)
        for s in self.sources.values():   # (tables of functions in the program's own files)
            if s.path.startswith(folder + '/'):
                for g in s.globals:
                    todo += [f for w in WORDS.findall(blank_strings(g)) for f in self.byname.get(w, [])]
        while todo:
            f = todo.pop()
            if id(f) not in seen:
                seen.add(id(f)); reached.append(f)
            words = set(WORDS.findall(f.flat))
            more = set(words)
            for w in words:   # (a define used here names functions too)
                for v in self.defines.get(w, []) + ([self.macros[w][1]] if w in self.macros else []):
                    more |= set(WORDS.findall(blank_strings(v)))
            for w in more:
                for g in self.byname.get(w, []):
                    if id(g) not in seen:
                        seen.add(id(g)); reached.append(g); todo.append(g)
        self.reached, self.known_args, self.callers, self.cut, self.asuser = reached, {}, {}, 0, {}
        for f in reached:
            for w in set(re.findall(r'(?<![\w.>])(\w+)\s*\(', f.flat)):
                if w in self.byname:
                    self.callers.setdefault(w, []).append(f)
        for f in reached:
            self.look(name, f)

    # ---- where a name begins ----
    def begins(self, expr, f, seen, env=None):
        """The set of beginnings of a path expression: strings that start with / (or ~), or '?' where it can't be told."""
        expr = expr.strip()
        flat = blank_strings(expr)
        if not expr:
            return {'?'}
        if expr in ('nil', 'NULL', 'Nil'):
            return set()   # (no name at all)
        told = self.told.get((f.path if f else '', f.name if f else '', re.sub(r'\s+', '', expr)))
        if told:
            told[2] += 1
            return {told[1]}
        if flat[0] == '(' and closing(flat, 0) == len(flat) - 1:
            return self.begins(expr[1:-1], f, seen, env)
        cast = re.match(r'^\((?:const\s+)?[\w\s]+\*?\s*\)\s*(?=[\w("@\[&*])', flat)
        if cast and not re.match(r'^\(\s*\w+\s*\)\s*$', flat):
            return self.begins(expr[cast.end():], f, seen, env)
        # a ? b : c -- both ways
        depth, q = 0, -1
        for i, c in enumerate(flat):
            if c in '([{':
                depth += 1
            elif c in ')]}':
                depth -= 1
            elif c == '?' and depth == 0 and q < 0:
                q = i
            elif c == ':' and depth == 0 and q >= 0:
                first = expr[q + 1:i].strip() or expr[:q]
                return self.begins(first, f, seen, env) | self.begins(expr[i + 1:], f, seen, env)
        if expr.startswith('@(') and closing(flat, 1) == len(flat) - 1:
            return self.begins(expr[2:-1], f, seen, env)
        m = re.match(r'^@?"((?:\\.|[^"\\])*)"', expr)
        if m:
            s = m.group(1)
            if s == '':
                return self.begins(expr[m.end():], f, seen, env) if expr[m.end():].strip() else {''}   # (nothing: what is added to it counts)
            return {s} if s[0] in '/~' else {'?'}
        if expr.startswith('@') and len(expr) > 1 and (expr[1].isalpha() or expr[1] == '_'):   # (@DEFINE "…")
            return self.begins(expr[1:], f, seen, env)
        if flat[0] == '[':   # a message: format strings, a path with a part added, the file system's spelling
            inner = expr[1:closing(flat, 0)]
            iflat = blank_strings(inner)
            m = re.match(r'^\s*(?:NSString|NSURL)\s+(stringWithFormat|stringWithUTF8String|fileURLWithPath):\s*', iflat)
            if m:
                args = split_args(inner[m.end():])
                lit = re.match(r'^@?"((?:\\.|[^"\\])*)"', args[0])
                if m.group(1) == 'stringWithFormat' and lit and re.match(r'^%(@|s)', lit.group(1)) and len(args) > 1:
                    return self.begins(args[1], f, seen, env)
                return self.begins(args[0], f, seen, env)
            # the receiver, and what the string is asked for
            lead = len(iflat) - len(iflat.lstrip())
            stop = lead
            if iflat[lead:lead + 1] == '[' or iflat[lead:lead + 2] == '@(':
                stop = closing(iflat, lead if iflat[lead] == '[' else lead + 1) + 1
            else:
                w = re.match(r'@?"[^"]*"|@?\w+', iflat[lead:])
                stop = lead + (w.end() if w else 0)
                if iflat[stop:stop + 1] in ('(', '['):
                    stop = closing(iflat, stop) + 1
                while True:   # ("…" DEFINE "…")
                    w = re.match(r'\s*"[^"]*"|\s+(\w+)\b(?!:)', iflat[stop:])
                    if not w or (w.group(1) and w.group(1) not in self.defines):
                        break
                    stop += w.end()
            asked = re.match(r'\s*string(ByAppending(?:String|PathComponent|Format)|ByAppendingPathExtension|ByDeleting\w+|ByStandardizingPath|ByResolvingSymlinksInPath):?\s*', iflat[stop:])
            if not asked:
                return {'?'}
            got = self.begins(inner[lead:stop], f, seen, env)
            if '' in got and asked.group(1).startswith('ByAppending'):   # (a name that may be empty -- the Mac test's root folder --: what is added counts then)
                got = (got - {''}) | self.begins(inner[stop + asked.end():], f, seen, env)
            return got
        m = re.match(r'^[&*]?\s*([A-Za-z_]\w*)', expr)
        if not m:
            return {'?'}
        w, rest = m.group(1), expr[m.end():].lstrip()
        if (w, f.name if f else '', rest[:80]) in seen or len(seen) > 40:
            self.cut += 1
            return set()   # (round and round: what the other ways say)
        seen = seen | {(w, f.name if f else '', rest[:80])}
        if rest.startswith('('):   # a call: what the function gives back, or a define with arguments
            end = closing(blank_strings(rest), 0)
            args = split_args(rest[1:end])
            if w in self.macros:
                ps, body = self.macros[w]
                for p, a in zip(ps, args):
                    body = re.sub(r'\b%s\b' % re.escape(p), lambda _m, a=a: a, body)
                return self.begins(body, f, seen, env)
            out = set()
            for g in self.byname.get(w, []):   # (read with the arguments of this very call)
                rets = [r for r in re.findall(r'\breturn\b\s*([^;]*);', g.body) if r.strip() not in ('nil', 'NULL', '', '0')]
                given = {p: self.begins(a, f, seen, env) for p, a in zip(g.params, args) if p}
                for r in rets:
                    out |= self.begins(r, g, seen, given)
            if not out and f:   # (a block of this function's: what it gives back)
                m2 = re.search(r'\(\^\s*%s\s*\)\s*\([^;{]*?=\s*\^[^{]*\{' % re.escape(w), f.flat)
                if m2:
                    body = f.body[m2.end():closing(f.flat, m2.end() - 1)]
                    for r in re.findall(r'\breturn\b\s*([^;]*);', body):
                        out |= self.begins(r, f, seen, env)
            return out or {'?'}
        out = set()
        if f:   # a variable of the function: everything it is ever given
            for m2 in re.finditer(r'(?<![\w.>])%s\s*(?:\[[^\]=]*\]\s*)*=(?!=)' % re.escape(w), f.flat):
                stop = m2.end()
                depth = 0
                while stop < len(f.flat):
                    c = f.flat[stop]
                    if c in '([{':
                        depth += 1
                    elif c in ')]}':
                        if depth == 0:
                            break
                        depth -= 1
                    elif c in ',;' and depth == 0:
                        break
                    stop += 1
                val = f.body[m2.end():stop].strip()
                if val in ('nil', 'NULL', '{0}', '""', '{ 0 }'):
                    continue
                out |= self.begins(val, f, seen, env)
            for m2 in re.finditer(r'\bsn?printf\s*\(\s*%s\s*,' % re.escape(w), f.flat):   # (a buffer printed into)
                a = split_args(f.body[f.flat.index('(', m2.start()) + 1:closing(f.flat, f.flat.index('(', m2.start()))])
                k = 2 if f.flat[m2.start():m2.start() + 2] == 'sn' else 1
                if len(a) > k:
                    lit = re.match(r'^"((?:\\.|[^"\\])*)"$', a[k])
                    out |= self.begins(a[k + 1], f, seen, env) if lit and lit.group(1).startswith('%s') and len(a) > k + 1 else self.begins(a[k], f, seen, env)
            for m2 in re.finditer(r'\b(?:__builtin___)?(strl?cpy|strl?cat|stpl?cpy|strncpy|strncat|asprintf|memcpy|memmove|realpath)(?:_chk)?\s*\(', f.flat):   # (a buffer copied into)
                a = split_args(f.body[m2.end():closing(f.flat, m2.end() - 1)])
                k = 1 if m2.group(1) == 'realpath' else 0
                if len(a) > 1 and re.fullmatch(r'(?:\(void\s*\*+\)\s*)?&?\s*%s(\s*\+.*)?' % re.escape(w), a[k]):
                    if m2.group(1) in ('memcpy', 'memmove', 'realpath'):
                        out.add('?')
                    elif 'cat' in m2.group(1) or '+' in a[k]:
                        out |= {b for b in self.begins(a[1], f, seen, env) if DOTS.search(b)}
                    else:
                        lit = re.match(r'^"((?:\\.|[^"\\])*)"$', a[1])
                        out |= self.begins(a[2], f, seen, env) if m2.group(1) == 'asprintf' and lit and lit.group(1).startswith('%s') and len(a) > 2 else self.begins(a[1], f, seen, env)
            for m2 in re.finditer(r'\bfor\s*\(\s*(?:const\s+)?[\w<>\s*]+?\b%s\s+in\s+' % re.escape(w), f.flat):   # (each of a list)
                op = f.flat.index('(', m2.start())
                lst = f.body[m2.end():closing(f.flat, op)]
                if lst.lstrip().startswith('@['):
                    for a in split_args(lst.strip()[2:-1]):
                        out |= self.begins(a, f, seen, env)
                else:
                    out.add('?')
            if not out and w in f.params and env is not None:
                return env.get(w, {'?'})
            if not out and w in f.params:   # an argument: what every caller gives
                key = (id(f), w)
                if key in self.known_args:
                    return self.known_args[key]
                i, cut = f.params.index(w), self.cut
                calls = 0
                for g in self.callers.get(f.name, []):
                    for m2 in re.finditer(r'(?<![\w.>])%s\s*\(' % re.escape(f.name), g.flat):
                        args = split_args(g.body[m2.end():closing(g.flat, m2.end() - 1)])
                        if i < len(args):
                            calls += 1
                            out |= self.begins(args[i], g, seen, None)
                if not calls:
                    out.add('?')
                if self.cut == cut:   # (whole: no way was left out)
                    self.known_args[key] = out
            if out:
                return out
        for v in self.defines.get(w, []):
            out |= self.begins(v, None, seen, None)
        for v in self.globals.get(w, []) if not out else []:
            out |= self.begins(v, None, seen, None)
        return out or {'?'}

    # ---- the calls of one function ----
    def as_user(self, f, at):
        """Inside AsMobile( … ), or behind this function's own step to the user (setuid(501), which it leaves when that fails)."""
        for m in re.finditer(r'\bAsMobile\s*\(', f.flat):
            if m.start() < at <= closing(f.flat, m.end() - 1):
                return True
        for m in re.finditer(r'setuid\(501\)\s*!=\s*0\)[^;]*\breturn\b|setuid\(501\)\s*!=\s*0\)\s*_exit', f.flat):
            depth, i = 0, m.start()
            while i > 0 and depth <= 0:   # (the block it stands in: what follows that block is not the user's)
                i -= 1
                depth += (f.flat[i] == '{') - (f.flat[i] == '}')
            if m.end() < at <= closing(f.flat, i):
                return True
        if f.name not in self.asuser:
            self.asuser[f.name] = self.only_as_user(f, frozenset())
        return self.asuser[f.name]

    def only_as_user(self, f, seen):
        """A function that is only ever called as the user: each of its calls stands inside AsMobile, or in a function of which that is true.
        One that nobody calls by its name, or that is handed on by its name, is not."""
        if f.name in seen:
            return True   # (a call in a circle says nothing new)
        name, calls = re.escape(f.name), 0
        alone = re.compile(r'(?<![\w.>"])%s\b(?!\s*\()' % name)
        if any(alone.search(g.flat) for g in self.reached if f.name in g.flat) or any(alone.search(blank_strings(v)) for l in self.globals.values() for v in l if f.name in v):
            return False
        for g in self.callers.get(f.name, []):
            for m in re.finditer(r'(?<![\w.>])%s\s*\(' % name, g.flat):
                calls += 1
                if not any(n.start() < m.start() <= closing(g.flat, n.end() - 1) for n in re.finditer(r'\bAsMobile\s*\(', g.flat)) and not self.only_as_user(g, seen | {f.name}):
                    return False
        return calls > 0

    def add(self, program, f, at, call, arg, safe=True):
        got = self.begins(arg, f, frozenset(), None)
        plain = {b.split('%')[0] for b in got}
        user, unknown = any(USER.match(b) for b in got), not got or any(not ROOT.match(b) or DOTS.search(b) for b in plain)
        kind = ('user-ok' if self.as_user(f, at) else 'USER') if user else 'UNKNOWN' if unknown else 'root'
        if kind == 'UNKNOWN' and self.as_user(f, at):
            kind = 'user-ok'   # (as the user, whatever the place)
        line = f.at or self.sources[f.path].lines.count('\n', 0, f.start + at) + 1
        self.hits.append((kind, program, f.path, line, f.name, call, re.sub(r'\s+', ' ', arg)[:90], ' '.join(sorted(b[:70] for b in got)), safe, line in self.sources[f.path].debug, at))

    def look(self, program, f):
        for m in re.finditer(r'(?<![\w.>])(%s)\s*\(' % '|'.join(CALLS), f.flat):
            args = split_args(f.body[m.end():closing(f.flat, m.end() - 1)])
            call = m.group(1)
            if call in ('fopen', 'freopen') and len(args) > 1 and READS.fullmatch(args[1]):
                continue
            if call in OPENS and not written(call, args):
                continue
            for i in CALLS[call]:
                if i < len(args):
                    self.add(program, f, m.start(), call, args[i], call not in OPENS or 'O_NOFOLLOW' in args[1] and 'O_TRUNC' not in args[1])
        for m in re.finditer(r'(?<![\w.>])(%s)\s*\(' % '|'.join(AT), f.flat):   # (in an opened folder: a name of that folder's own, no link followed)
            args, call = split_args(f.body[m.end():closing(f.flat, m.end() - 1)]), m.group(1)
            if call in OPENS and not written(call, args):
                continue
            pairs, flags = AT[call]
            follows = flags is not None and (flags >= len(args) or not re.search(r'NOFOLLOW', args[flags]))
            for d, i in pairs:
                if i < len(args) and (follows or args[d] == 'AT_FDCWD' or any(b[:1] in '/~' or '/' in b for b in self.begins(args[i], f, frozenset(), None) if b not in ('?', ''))):
                    self.add(program, f, m.start(), call, args[i], False)
        for part in SENDS + URLS:
            for m in re.finditer(re.escape(part), f.flat):
                # (the name: up to the next part of the message or its end)
                stop, depth = m.end(), 0
                while stop < len(f.flat):
                    c = f.flat[stop]
                    if c in '([{':
                        depth += 1
                    elif c in ')]}':
                        if depth == 0:
                            break
                        depth -= 1
                    elif depth == 0 and re.match(r'\s\w+:(?!:)', f.flat[stop:stop + 60]):
                        break
                    stop += 1
                self.add(program, f, m.start(), part, f.body[m.end():stop].strip())

    # ---- the programs the package has ----
    def every_program(self):
        for d, dirs, files in os.walk(self.root):
            dirs[:] = [x for x in dirs if not x.startswith('.') and x not in ('tools', 'third_party', 'packages', 'obj')]
            if 'Makefile' in files:
                with open(os.path.join(d, 'Makefile'), encoding='utf-8') as fh:
                    text = re.sub(r'#.*', '', fh.read().replace('\\\n', ' '))
                for name, (folder, starts) in PROGRAMS.items():
                    if os.path.normpath(os.path.join(self.root, folder)) == os.path.normpath(d):
                        built = [x for l in re.findall(r'^\s*%s_(?:\w+_)?FILES\s*[:?+]?=\s*(.*)$' % name, text, re.M) for x in l.split()]
                        if sorted(built) != sorted(starts):
                            self.problems.append('%s is built from %s, this scan starts from %s: make PROGRAMS the same' % (name, ' '.join(built) or 'nothing', ' '.join(starts)))
                for name in re.findall(r'^\s*(\w+)_INSTALL_PATH\s*[:?+]?=\s*(?:/var/jb)?/(?:usr/)?(?:local/)?(?:libexec|s?bin)(?:/\S*)?\s*$', text, re.M):
                    if name not in PROGRAMS and name not in NOT_ROOT:
                        self.problems.append('%s (%s) is a program this scan does not know: add it to PROGRAMS, or to NOT_ROOT with the reason' % (name, os.path.relpath(d, self.root)))

    # ---- the package scripts ----
    def script(self, path):
        full = os.path.join(self.root, path)
        if not os.path.isfile(full):
            self.problems.append('%s is not there' % path)
            return
        with open(full, encoding='utf-8') as fh:
            lines = fh.read().split('\n')
        names = {}
        for no, line in enumerate(lines, 1):
            code = re.sub(r'(^|\s)#.*$', '', line)
            for m in re.finditer(r'(?:^|[;&|\s{(])([A-Za-z_]\w*)=("[^"]*"|\'[^\']*\'|[^\s;]*)', code):
                names.setdefault(m.group(1), set()).add(m.group(2).strip('"\''))
            for m in re.finditer(r'\bfor\s+(\w+)\s+in\s+([^;]*)', code):
                for w in re.findall(r'"[^"]*"|\'[^\']*\'|\S+', m.group(2)):
                    names.setdefault(m.group(1), set()).add(w.strip('"\''))
            for m in re.finditer(r'(?:^|[;&|{(]|\bthen|\bdo|\belse|\bif|\belif|\bwhile|\buntil|!|&&|\|\|)\s*(?:[A-Za-z_]\w*=(?:"[^"]*"|\S*)\s+)*(?:(?:exec|command|nice|sudo|env)\s+)*"?(?:[$/][\w./{}]*/)?(chown|chmod|cp|mv|mkdir|ln|touch|tee|install|ditto|sed|dd|plutil|tar|chflags|mkfifo|truncate)"?\s+([^;|&]*)', code):
                if m.group(1) == 'sed' and '-i' not in m.group(2):
                    continue
                self.script_hit(path, no, m.group(1), m.group(2), names)
            for m in re.finditer(r'(?<![0-9&>])[0-9]?>>?\s*("[^"]+"|[^\s;&|)]+)', code):
                self.script_hit(path, no, '>', m.group(1), names)

    def script_hit(self, path, no, call, text, names):
        words = [re.sub(r'^\w+=(?=[/~$"])', '', w).replace('"', '').replace("'", '') for w in re.findall(r'(?:"[^"]*"|\'[^\']*\'|[^\s"\'])+', text)]   # (of=…)
        got = set()
        for w in words:
            ways = {w}
            for _ in range(4):   # (each value a variable is ever given)
                ways = {w2[:m.start()] + v + w2[m.end():] for w2 in ways for m in [re.search(r'\$\{?(\w+)\}?', w2)] if m and m.group(1) in names for v in names[m.group(1)]} \
                    | {w2 for w2 in ways for m in [re.search(r'\$\{?(\w+)\}?', w2)] if not m or m.group(1) not in names}
            got |= {w2 for w2 in ways if w2.startswith(('/', '~', '$'))}
        got.discard('/dev/null')
        if not got:
            return
        kind = 'USER' if any(USER.match(g) for g in got) else 'UNKNOWN' if any(DOTS.search(g) or not ROOT.match(g.split('$')[0]) for g in got) else 'root'
        self.hits.append((kind, 'package script', path, no, '-', call, re.sub(r'\s+', ' ', text)[:90], ' '.join(sorted(got))[:140], False, False, 0))


def main(argv):
    root, known_file, show_all, only = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')), None, False, None
    i = 1
    while i < len(argv):
        if argv[i] == '--root' and i + 1 < len(argv):
            root = argv[i + 1]; i += 2
        elif argv[i] == '--known' and i + 1 < len(argv):
            known_file = argv[i + 1]; i += 2
        elif argv[i] == '--only' and i + 1 < len(argv) and (argv[i + 1] in PROGRAMS or argv[i + 1] == 'scripts'):
            only = argv[i + 1]; i += 2
        elif argv[i] == '--all':
            show_all = True; i += 1
        else:
            print(__doc__); return 2
    known_file = known_file or os.path.join(root, 'tools/rootwrites-known.txt')
    known, told = {}, {}
    if os.path.isfile(known_file):
        with open(known_file, encoding='utf-8') as f:
            for no, line in enumerate(f, 1):
                if line.strip() and not line.startswith('#'):
                    p = [x.strip() for x in line.split(' | ')]
                    if len(p) == 6 and p[0] == 'begins':
                        told[(p[1], p[2], re.sub(r'\s+', '', p[3]))] = [no, p[4], 0]
                        continue
                    if len(p) != 5 or not p[4]:
                        print('rootwrites: line %d of the list is not "file | function | call | name | why" or "begins | file | function | name | where | why"' % no); return 2
                    if tuple(p[:4]) in known:
                        known[tuple(p[:4])][2] += 1; continue
                    known[tuple(p[:4])] = [no, 0, 1, p[4].startswith('debug builds only')]
    scan = Scan(root, told)
    scan.every_program()
    for name, (folder, starts) in PROGRAMS.items():
        if only in (None, name):
            scan.program(name, folder, starts)
    for s in SCRIPTS if only in (None, 'scripts') else ():
        scan.script(s)
    counts, bad = {}, len(scan.problems)
    for p in scan.problems:
        print('PROBLEM  ' + p)
    for kind, program, path, line, fn, call, arg, got, safe, debug, _ in sorted(set(scan.hits), key=lambda h: (h[2], h[3], h[10])):
        k = (path, fn, call, arg)
        if k in known and known[k][1] < known[k][2] and (debug or not known[k][3]) and (kind == 'UNKNOWN' or (kind == 'USER' and call in ('open', 'mkdir') and safe)):   # (never a chown, chmod, rename or write by name there)
            known[k][1] += 1; kind = 'known'
        counts[kind] = counts.get(kind, 0) + 1
        fails = kind in ('USER', 'UNKNOWN')
        bad += fails
        if fails or show_all:
            print('%-8s %s:%d  %s  %s %s   <- %s  (%s)' % (kind, path, line, fn, call, arg, got, program))
    for k, (no, used, times, _) in known.items():
        if used < times and not only:
            print('STALE    line %d of the list fits nothing any more: %s' % (no, ' | '.join(k))); bad += 1
    for k, (no, where, used) in told.items():
        if not used and not only:
            print('STALE    line %d of the list fits nothing any more: %s' % (no, ' | '.join(k))); bad += 1
    if not scan.hits:
        print('PROBLEM  nothing found to look at'); return 2
    print('rootwrites: %d places looked at (%s), %d finding(s)' % (sum(counts.values()), ', '.join('%s %d' % c for c in sorted(counts.items())), bad))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
