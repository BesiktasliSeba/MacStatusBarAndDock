#!/bin/bash
# FEATURE: desktop-notes
# test-desktopvolumes.sh -- Headless Mac logic, ASan/UBSan, and made-to-fail mutation tests for DesktopVolumes & DriveEjectPolicy (1.8.9.2).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-desktopvolumes.XXXXXX")
trap 'rm -rf "$W"' EXIT
R_VOL=../common/DesktopVolumes.h
R_POL=../common/DriveEjectPolicy.h
rc=0

build_and_run() {
    local rv=$1 rp=$2 d=$3 flags=$4 q=$5
    mkdir -p "$d/common" "$d/tools"
    cp "$rv" "$d/common/DesktopVolumes.h" || return 99
    cp "$rp" "$d/common/DriveEjectPolicy.h" || return 99
    cp test-desktopvolumes.c "$d/tools/test-desktopvolumes.c" || return 99
    cc -std=c11 -Wall -Wextra -Werror $flags -o "$d/t" "$d/tools/test-desktopvolumes.c" 2>"$d/cc.txt" || { [ -n "$q" ] || cat "$d/cc.txt"; return 99; }
    local out
    out=$("$d/t")
    local st=$?
    [ -n "$q" ] || echo "$out"
    return "$st"
}

echo "-- 1. Full suite (-O2)"
build_and_run "$R_VOL" "$R_POL" "$W/o2" "-O2" "" || rc=1

echo "-- 2. Full suite (ASan + UBSan)"
ASAN_OPTIONS=detect_leaks=0 build_and_run "$R_VOL" "$R_POL" "$W/san" "-O1 -g -fsanitize=address,undefined" "" || rc=1

echo "-- 3. Made-to-fail mutation copies (each must fail)"
mtf_vol() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R_VOL" > "$d/DesktopVolumes.h"
    if cmp -s "$d/DesktopVolumes.h" "$R_VOL"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$d/DesktopVolumes.h" "$R_POL" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
mtf_pol() {
    local d="$W/m$((++k))"
    mkdir -p "$d"
    perl -0777 -pe "$2" "$R_POL" > "$d/DriveEjectPolicy.h"
    if cmp -s "$d/DriveEjectPolicy.h" "$R_POL"; then
        echo "FAIL  mutation unchanged: $1"; rc=1; return
    fi
    build_and_run "$R_VOL" "$d/DriveEjectPolicy.h" "$d/w" "-O2" "q"
    local st=$?
    if [ "$st" -gt 0 ] && [ "$st" -lt 99 ]; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($st): $1"; rc=1; fi
}
k=0
mtf_vol "omitting leading slash on /ipad key (filename collision hazard)" 's/#define MSBD_VOL_KEY_IPAD "\/ipad"/#define MSBD_VOL_KEY_IPAD "iPad"/'
mtf_vol "allowing empty-desktop drop of volume to copy files into Desktop" 's/return MSBD_DROP_MOVE_ICON_ONLY;/return MSBD_DROP_COPY_OR_MOVE_FILES;/'
mtf_pol "accepting SK 0/0/0 without positive DiskArbitration external evidence" 's/if \(skExternalOK \|\| daExternalOK\)/if (1 || skExternalOK || daExternalOK)/'
mtf_pol "omitting disk0/disk1 boot-container wall" 's/if \(MSBDEjectIsBootDiskNumber\(in->bsdName\)\) \{/if (0) {/'

echo "-- 4. Production wiring checks"
wcheck() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
wcheck "ejecthelper uses MSBDEjectEvaluatePolicy + MSBDDAQueryInfo" \
  "grep -q 'MSBDEjectEvaluatePolicy(&pol)' ../ejecthelper/main.m && grep -q 'MSBDDAQueryInfo' ../ejecthelper/DAEject.h"
wcheck "Desktop.plist defines desktopShowIPadDrive and desktopShowExternalDrives default ON" \
  "python3 -c \"import plistlib,sys; it=plistlib.load(open('../statusbar/macstatusbarprefs/Resources/Desktop.plist','rb'))['items']; m={x.get('key'):x.get('default') for x in it if 'key' in x}; sys.exit(0 if m.get('desktopShowIPadDrive') is True and m.get('desktopShowExternalDrives') is True else 1)\""
wcheck "Finder.h notifies DMDeskVolDrivesChanged on first scan too and routes volume Get Info" \
  "grep -q 'DMDeskVolDrivesChanged(drives, first);' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'if (DMDeskVolShowGetInfo(it, self)) return;' ../statusbar/MSBDNativeWindowFinder.m"
wcheck "Desktop.h guards empty-desktop drops via MSBDVolEmptyDesktopDropAction and binds Cmd-E" \
  "grep -q 'MSBDVolEmptyDesktopDropAction' ../statusbar/MSBDDesktopNotes.m && grep -q 'case UIKeyboardHIDUsageKeyboardE:' ../statusbar/MSBDDesktopNotes.m"
wcheck "crashmap-rules.txt defines desktopIPadDrive and desktopExternalDrives" \
  "grep -q '^target desktopIPadDrive pref ' crashmap-rules.txt && grep -q '^target desktopExternalDrives pref ' crashmap-rules.txt"
wcheck "Desktop.h, Finder.h, DesktopVolumes.h, and ejecthelper guard volume drops/copies/shares, alpha > 0.5, iPadOS 15 DA policy, and coalesced unplug warning" \
  "grep -q 'v && v.alpha > 0.5 && \[v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD\]' ../statusbar/MSBDDesktopNotes.m && grep -q 'MSBDVolIsNonFileKey(it.name.UTF8String)' ../statusbar/MSBDNativeWindowFinder.m && grep -q 'improperNames' ../statusbar/MSBDDesktopNotes.m && [ \"\$(grep -c 'MSBDEjectEvaluatePolicy(&pol)' ../ejecthelper/main.m)\" -ge 2 ]"
wcheck "desktopShowIPadDrive & desktopIcons ship ON by default on fresh installs and upgrades (absent from OldDefaults)" \
  "grep -q 'static BOOL gDesktopShowIPadDrive = YES;' ../statusbar/MSBDDesktopNotes.m && ! awk '/OldDefaults\\(void\\)/,/\\};/' ../macsettings/sshtoggled/main.m | grep -qE 'desktopShowIPadDrive|desktopIcons'"
wcheck "Desktop.plist DESKTOP_GROUP footer documents dragging from Finder or the Downloads stack onto the desktop" \
  "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('../statusbar/macstatusbarprefs/Resources/Desktop.plist','rb'))['items']; g=[x for x in it if x.get('id')=='DESKTOP_GROUP']; want='Desktop icons show the files and folders in On My iPad > Desktop on the first page of the Home Screen. They are separate from your app icons, which stay as they are. Drag files and folders from Finder or the Downloads stack in the Dock straight onto the desktop to add them there. Hold the desktop and choose New Sticky Note to add a note.'; sys.exit(0 if len(g)==1 and g[0].get('footerText')==want else 1)\""

echo "-- 5. Vector DriveIconDraw.h rendering & U+F8FF glyph check (18/48/64/128 pt + ASan)"
cat > "$W/test_driveicon.m" <<'EOF'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import "../common/DriveIconDraw.h"

static int RenderAndCheck(CGFloat pt, int px, BOOL ext) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    unsigned char *buf = calloc((size_t)px * (size_t)px * 4, 1);
    CGContextRef c = CGBitmapContextCreate(buf, (size_t)px, (size_t)px, 8, (size_t)px * 4, cs,
                                           kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextTranslateCTM(c, 0, px);
    CGContextScaleCTM(c, (CGFloat)px / pt, -(CGFloat)px / pt);
    if (ext) MSBDDriveIconDrawExternal(c, pt);
    else MSBDDriveIconDrawInternal(c, pt);
    int opaquePx = 0, darkSeamPx = 0, amberPx = 0;
    for (int i = 0; i < px * px; i++) {
        unsigned char r = buf[i * 4], g = buf[i * 4 + 1], b = buf[i * 4 + 2], a = buf[i * 4 + 3];
        if (a > 200) {
            opaquePx++;
            if (r < 45 && g < 45 && b < 50) darkSeamPx++;
            if (r > 180 && g > 80 && b < 90) amberPx++;
        }
    }
    // Corner pixel (0,0) must stay transparent (fmt.opaque = NO rounded body)
    int cornerAlpha = buf[3];
    CGContextRelease(c);
    CGColorSpaceRelease(cs);
    free(buf);
    if (cornerAlpha != 0) return 1;
    if (opaquePx < (px * px) / 3) return 2;
    if (!ext && px >= 48 && darkSeamPx < 8) return 3;
    if (ext && amberPx < (px * px) / 5) return 4;
    return 0;
}

int main(void) {
    @autoreleasepool {
        CGPathRef apple = MSBDDriveAppleLogoUnitPath();
        if (!apple || CGPathIsEmpty(apple)) { fprintf(stderr, "FAIL: MSBDDriveAppleLogoUnitPath empty\n"); return 10; }
        CGRect bb = CGPathGetPathBoundingBox(apple);
        if (fabs(bb.size.height - 1.0) > 0.02 || fabs(CGRectGetMidX(bb)) > 0.02 || fabs(CGRectGetMidY(bb)) > 0.02) {
            fprintf(stderr, "FAIL: Apple glyph unit path bounds unexpected\n");
            return 11;
        }
        const int sizes[4][2] = { {18, 36}, {48, 48}, {64, 128}, {128, 256} };
        for (int i = 0; i < 4; i++) {
            int r1 = RenderAndCheck((CGFloat)sizes[i][0], sizes[i][1], NO);
            int r2 = RenderAndCheck((CGFloat)sizes[i][0], sizes[i][1], YES);
            if (r1 != 0 || r2 != 0) {
                fprintf(stderr, "FAIL: RenderAndCheck(%dpt/%dpx) -> int=%d ext=%d\n", sizes[i][0], sizes[i][1], r1, r2);
                return 12;
            }
        }
        printf("PASS  DriveIconDraw.h: U+F8FF glyph + internal/external vector icons verified at 18/48/64/128 pt\n");
    }
    return 0;
}
EOF
clang -fobjc-arc -Wall -Wextra -Werror -O1 -g -fsanitize=address,undefined -I"$PWD/../common" \
  -framework Foundation -framework CoreGraphics -framework CoreText \
  "$W/test_driveicon.m" -o "$W/test_driveicon" && ASAN_OPTIONS=detect_leaks=0 "$W/test_driveicon" || rc=1

[ "$rc" -eq 0 ] && echo "ALL PASS: test-desktopvolumes" || echo "FAILED: test-desktopvolumes"
exit "$rc"
