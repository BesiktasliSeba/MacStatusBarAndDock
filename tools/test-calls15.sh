#!/bin/bash
# FEATURE: finder-native
# test-calls15.sh: the system calls iPadOS 15 refuses SpringBoard ("Sandbox: SpringBoard deny(1) syscall-unix N", seen on 15.6.1: poll 230, readlinkat 473, symlinkat
# 474) stay out of the code that runs in it. 1.9.5.3 was written with them, and on 15 no archive opened and no alias was made. Text only, nothing is built.
# Where they may stand: common/LinkAt.h (tries, and has a second way), common/CallsTry.h (the debug trigger), MSBDRunHelperTimed (the root helper's alone), and
# the programs of their own (archivehelper/, macsettings/sshtoggled/, ejecthelper/, webapps/helper/).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; fails=0
cat > "$W/scan.py" <<'EOP'
import os,re,sys
root=sys.argv[1]; own=('archivehelper','ejecthelper','macsettings/sshtoggled','webapps/helper'); skip=('tools','third_party','.git','packages','.theos')
no=re.compile(r'(?<![\w.>"\[])(readlinkat|symlinkat|poll|ppoll)\s*\((?!\s*\))'); bad=0; seen=0
for d,ds,fs in os.walk(root):
    r=os.path.relpath(d,root)
    if r=='.': ds[:]=[x for x in ds if x not in skip]
    if r in own: ds[:]=[]; continue
    for f in sorted(fs):
        if not f.endswith(('.m','.x','.h','.c','.mm','.xm')): continue
        p=os.path.normpath(os.path.join(r,f)); seen+=1
        if p in ('common/LinkAt.h','common/CallsTry.h'): continue
        t=open(os.path.join(d,f),encoding='utf-8',errors='replace').read()
        t=re.sub(r'/\*.*?\*/',lambda m:'\n'*m[0].count('\n'),t,flags=re.S); t=re.sub(r'(?<!:)//[^\n]*','',t)
        if p=='common/DriveEject.h':
            i=t.find('MSBDRunHelperTimed('); j=t.find('\n}\n',i); t=t[:i]+t[j:] if 0<=i<j else t
        elif 'MSBDRunHelperTimed(' in t: print('FAIL  %s calls MSBDRunHelperTimed, which waits with poll'%p); bad=1
        for m in no.finditer(t):
            line=t.count('\n',0,m.start())+1
            if re.search(r'\b(static|void|int|uint64_t|BOOL)\s+$',t[max(0,m.start()-12):m.start()]): continue
            print('FAIL  %s:%d: %s is refused to SpringBoard on iPadOS 15'%(p,line,m[1])); bad=1
print('%s  %d files read'%('FAIL' if bad or seen<300 else 'PASS',seen)); sys.exit(1 if bad or seen<300 else 0)
EOP
R=$(cd .. && pwd)
python3 -I "$W/scan.py" "$R" || fails=1
broken() {   # NAME FILE FROM TO
  local d="$W/$1"; mkdir "$d"; (cd "$R" && find . -maxdepth 1 -mindepth 1 -type d ! -name tools ! -name third_party ! -name .theos ! -name packages ! -name '.git*' -exec cp -R {} "$d/" \;)
  FROM="$3" TO="$4" perl -0777 -pi -e 'BEGIN { $f = $ENV{FROM}; $t = $ENV{TO} } s/\Q$f\E/$t/' "$d/$2"
  cmp -s "$R/$2" "$d/$2" && { echo "FAIL  altered copy $1: nothing changed"; fails=1; return; }
  python3 -I "$W/scan.py" "$d" > "$d.out" 2>&1; if grep -q "^FAIL  $2" "$d.out"; then echo "PASS  altered copy $1: caught"; else echo "FAIL  altered copy $1: not caught"; fails=1; fi; rm -rf "${d:?}"
}
broken wait statusbar/ArchiveChannel.h 'usleep(20000); continue; }' 'struct pollfd p = { l, POLLIN, 0 }; poll(&p, 1, 250); continue; }'
broken alias statusbar/FinderEdit.h 'return DMFinderMakeLink(target.fileSystemRepresentation, d) == 0;' 'return symlinkat(target.fileSystemRepresentation, d->up, DMFinderLeaf(d)) == 0;'
broken copied statusbar/MSBDNativeWindowFinder.m 'MSBDLinkRead(s->up' 'readlinkat(s->up'
broken helper statusbar/FinderEdit.h '// An alias, made as every change' 'static int DMX(void) { return MSBDRunHelperTimed(0, 0, 0, 0, 0, 0); }
// An alias, made as every change'
[ $fails = 0 ] && echo "test-calls15: all pass" || { echo "test-calls15: FAILED"; exit 1; }
