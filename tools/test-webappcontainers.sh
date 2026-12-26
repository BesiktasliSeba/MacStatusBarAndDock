#!/bin/bash
# FEATURE: webapps
# test-webappcontainers.sh -- iPad Storage's look for the web apps' containers never follows a link, waits on a FIFO or takes a huge file (656).
# common/WebAppSizes.h itself, as the root tool runs it. WAS_H=<file>: another copy (e.g. the code before the fix: it must fail).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
build() { clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -iquote ../common -DWAS_H="\"$1\"" -o "$2" test-webappcontainers.m; }
H=${WAS_H:-../common/WebAppSizes.h}
build "$H" "$W/t" || exit 1
"$W/t" "$W/run" || rc=1
# (680) the helper's own way there: a link in place of a folder further up. The real lines of Sizes and RealDirBeneath (webapps/helper/main.m)
M=${WAH_M:-../webapps/helper/main.m}
cat > "$W/way.m" <<'EOM'
#import <Foundation/Foundation.h>
#import "WebAppSizes.h"
#include <sys/syslimits.h>
static NSString *gRoot; static NSString *R(NSString *p) { return [gRoot stringByAppendingString:p]; }
#define kWAMobile @"/var/mobile"
#include "way.inc"
int main(int argc, const char **argv) { @autoreleasepool {
    int bad = 0; gRoot = [@(argv[1]) stringByResolvingSymlinksInPath]; NSFileManager *fm = [NSFileManager defaultManager];
    NSString *own = R(@"/var/mobile/Containers"), *far = [gRoot stringByAppendingString:@"/far"], *box = @"/Data/Application/00000000-0000-0000-0000-000000000001";
    for (NSString *t in @[own, far]) { [fm createDirectoryAtPath:[t stringByAppendingString:box] withIntermediateDirectories:YES attributes:nil error:nil];
        [@{ @"MCMMetadataIdentifier": @"local.webapp.0123456789abcdef" } writeToFile:[t stringByAppendingFormat:@"%@/.com.apple.mobile_container_manager.metadata.plist", box] atomically:NO]; }
    NSUInteger n = found(@"local.webapp.0123456789abcdef"); if (n != 1) bad = 1; printf("%s  the helper finds the web app's container\n", n == 1 ? "PASS" : "FAIL");
    [fm moveItemAtPath:own toPath:[own stringByAppendingString:@"-was"] error:nil]; [fm createSymbolicLinkAtPath:own withDestinationPath:far error:nil];
    n = found(@"local.webapp.0123456789abcdef"); if (n) bad = 1; printf("%s  a link in place of a folder on the way there: not followed\n", n ? "FAIL" : "PASS");
    return bad; } }
EOM
way() {   # $1 the helper's source, $2 dir
  mkdir -p "$2"; { for f in 'static int OpenDirBeneath(' 'static NSString *RealDirBeneath('; do awk -v s="$f" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; done
    echo 'static NSUInteger found(NSString *ident) { NSMutableSet<NSString *> *idents = [NSMutableSet setWithObject:ident];'
    awk '/^static int Sizes\(int lk\) \{/ {f=1} f && /NSString \*base = / {p=1} p {print} p && /NSDictionary \*dataC = / {exit}' "$1"; echo '(void)pluginC; return [dataC[ident] count]; }'; } > "$2/way.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$2" -iquote ../common -o "$2/way" "$W/way.m" && "$2/way" "$2/root"; }
if [ -z "${WAS_H:-}" ]; then
  way "$M" "$W/w0" || rc=1
  for f in ../webapps/helper/main.m; do sed 's/NSString \*base = RealDirBeneath(R(kWAMobile), @"Containers\/Data");/NSString *base = R(@"\/var\/mobile\/Containers\/Data");/' "$f" > "$W/wm.m"; cmp -s "$f" "$W/wm.m" && { echo "FAIL  mtf the way there: the copy did not change"; rc=1; }; done
  way "$W/wm.m" "$W/w1" > "$W/w.txt" 2>&1; grep -q '^FAIL  a link in place of a folder' "$W/w.txt" && echo "PASS  mtf the way there is followed: caught" || { echo "FAIL  mtf the way there is followed: not caught"; rc=1; }
  if awk '/^static double AutoLockStored\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' ../macsettings/sshtoggled/main.m | grep -q 'NSDictionary \*d = MobilePlist(p);'; then echo "PASS  the stored Auto-Lock is read as the user"; else echo "FAIL  the stored Auto-Lock is read as root"; rc=1; fi
fi
if [ -z "${WAS_H:-}" ]; then
  mtf() {   # $1 name, $2 the row that must fail, $3 sed
    mkdir -p "$W/mtf"; sed -E "$3" "$H" > "$W/mtf/WebAppSizes.h"
    cmp -s "$W/mtf/WebAppSizes.h" "$H" && { echo "FAIL  mtf $1: the copy did not change"; rc=1; return; }
    build "$W/mtf/WebAppSizes.h" "$W/tm" || { echo "FAIL  mtf $1: did not build"; rc=1; return; }
    rm -rf "$W/mrun"; "$W/tm" "$W/mrun" > "$W/m.txt" 2>&1
    if grep '^FAIL' "$W/m.txt" | grep -qF "$2"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: not caught"; rc=1; fi
  }
  mtf "a link is followed" "a link in place of the file" 's/O_RDONLY \| O_NOFOLLOW \| O_NONBLOCK \| O_CLOEXEC\);/O_RDONLY | O_NONBLOCK | O_CLOEXEC);/'
  mtf "a container that is a link is followed" "a link in place of the container" 's/O_RDONLY \| O_DIRECTORY \| O_NOFOLLOW \| O_CLOEXEC\);/O_RDONLY | O_DIRECTORY | O_CLOEXEC);/'
  mtf "a FIFO is waited for" "a FIFO in place" 's/O_RDONLY \| O_NOFOLLOW \| O_NONBLOCK \| O_CLOEXEC\);/O_RDONLY | O_NOFOLLOW | O_CLOEXEC);/'
  mtf "any size" "a file of over 1 MB" 's/ \&\& st\.st_size <= 1 << 20//'
  mtf "any name" "no container by its name" 's/^    if \(name\.length != 36 .*$//'
fi
[ $rc = 0 ] && echo "test-webappcontainers: all pass" || echo "test-webappcontainers: FAILED"
exit $rc
