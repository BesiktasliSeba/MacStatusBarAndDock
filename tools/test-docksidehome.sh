#!/bin/bash
# FEATURE: dock
# test-docksidehome.sh -- a full-screen app goes Home into its icon in a side Dock that is away, not off the screen (GitHub #32, found by HYWmdev). See
# test-docksidehome.m. The Dock part's own code run, hooked as on the iPad and asked as iPadOS's modifiers ask, then broken copies that must fail. DS_TREE:
# another tree (1.9.5.3.2's must fail, and 1.9.5.3.3's first build, commit 4c8b1452: hooked where the modifiers do not look again).
cd "$(dirname "$0")" || exit 1
. ./dockside-stage.sh
docks_cut() { local D=$1/dock/Dock.x; docks_common "$D"
    if grep -q '^static CGRect DMDockSideHomePlace(' "$D"; then echo '#define DS_HAS_HOME 1'; fn "$D" 'static BOOL DMDockAsks('; sed -n '/^#if defined(__x86_64__)$/,/^#endif$/p' "$D" | head -5
        if grep -q '^static void DMDiagDockWrite(' "$D"; then echo '#define DS_HAS_NOTE 1'; one "$D" 'static NSString *gDMDiagDock'; one "$D" 'static BOOL gDMSideHomeAsked'; echo 'static void MSBDDiagWrite(NSString *name, NSString *text);'
            fn "$D" 'static void DMDiagDockWrite('; fn "$D" 'static void DMDockSideHomeNote('; fi
        one "$D" '#define DMDockSideHomeStays('; fn "$D" 'static UIView *DMDockSideHomeIcon('; fn "$D" 'static CGRect DMDockSideHomePlace('
        { for i in o_DMIconPlace o_DMHomeIconFrame; do one "$D" "static CGRect (*$i)("; done   # (the hook: the new tree's, and the names it had in 1.9.5.3.3's first build)
          for i in DMIconPlace DMLayoutPlace DMHomeIconFrame; do fn "$D" "static CGRect $i("; done
          fn "$D" 'static BOOL DMDockSideHookPlace('; fn "$D" 'static void DMDockSideHookHomePlace('; } > "$W/home-real.inc"; fi; }
both() { "$1/t" 2>"${DS_ERR:-/dev/null}" || fails=1; "$1/t" start 2>"${DS_ERR:-/dev/null}" || fails=1; }   # (Left or Right chosen later; from SpringBoard's start)
TEST=test-docksidehome
docks_build "$T0" "$W/real" $TEST || { echo "FAIL  the real code does not build"; exit 1; }; both "$W/real"
echo "== an iPadOS without the inner method"; DS_FLAGS=-DDS_OLDER docks_build "$T0" "$W/older" $TEST || { echo "FAIL  the real code does not build"; exit 1; }; both "$W/older"
if [ -z "${DS_TREE:-}" ]; then
    broken "hooked where the modifiers do not look again: 1.9.5.3.3's first build" dock/Dock.x 's/    if \(DMDockSideHookPlace\(\@"_iconImageFrameForIconView:"[^\n]*\n    if \(DMDockSideHookPlace\(\@"iconImageFrameForAppLayout:"[^\n]*\n//' "left, the Dock away"
    broken "never asked: 1.9.5.3.2" dock/Dock.x 's/    if \(rests && !taken\) return/    return/' "the Dock away"
    broken "the way back sideways only" dock/Dock.x 's/    p\.y -= away;\n    p = \[view convertPoint:p fromView:host\];/    p.y -= away;\n    p = [view convertPoint:p fromView:host]; p.y = CGRectGetMidY(f);/' "the Dock away"
    broken "an answer on the screen left as it is: 1.9.5.3.3's first build" dock/Dock.x 's/    if \(!MSBDDockSideAnswerIs\(f\)\) return/    if (!MSBDDockSideAnswerIs(f) || (CGRectGetMinX(f) >= -0.5 \&\& CGRectGetMaxX(f) <= view.bounds.size.width + 0.5)) return/' "on its way"
    broken "no answer taken for one" common/DockSide.h 's/    return isfinite\(a\.origin\.x\)[^\n]*/    return true;/' "an empty answer"
    broken "an icon of the Home Screen too" dock/Dock.x 's/if \(!icon \|\| !DMIsDockIcon\(icon\) \|\| !DMDockSideInHost\(icon\)\) return DM/if (!icon) return DM/' "of the Home Screen beyond"
    broken "a TV's switcher too" dock/Dock.x 's/    if \(view\.window && view\.window\.screen != host\.window\.screen\) return [^\n]*\n//' "a TV"
    broken "the picture's middle taken for the view's corner" dock/Dock.x 's/CGPointMake\(CGRectGetMidX\(in\), CGRectGetMidY\(in\)\) toView:host/CGPointMake(in.origin.x, in.origin.y) toView:host/' "the Dock away"
    broken "a plain object taken for an icon's view" dock/Dock.x 's/    if \(icon && !\[icon isKindOfClass:\[UIView class\]\]\) return [^\n]*\n//' "a plain object"
    broken "the view and iPadOS's figure taken for one: the Dock at rest by its view alone" dock/Dock.x 's/    if \(rests && !taken\) return/    if (rests) return/' "the view at rest, the figure not 0 yet"
    broken "the way read off iPadOS's answer" dock/Dock.x 's/    p\.y -= away;/    { CGPoint q = [view convertPoint:p fromView:host]; p.y -= q.y - CGRectGetMidY(f); }/' "the view 3.5 pt behind"
    broken "at rest the reckoned place, not iPadOS's own" dock/Dock.x 's/    if \(rests && !taken\) return/    if (0) return/' "less than a point"
    broken "the whole view's size: 6 November's answer" dock/Dock.x 's/f\.size\.width, f\.size\.height\);\n    if \(!CGRectContainsPoint/icon.bounds.size.width, icon.bounds.size.height);\n    if (!CGRectContainsPoint/' "the Dock away"
    broken "an app in an open folder of the Dock too" dock/Dock.x 's/if \(!icon \|\| !DMIsDockIcon\(icon\) \|\| /if (!icon || /' "in an open folder"
    broken "the record does not say that it was asked" dock/Dock.x 's/    DMDockSideHomeNote\(NO\);\n//' "asked with a side Dock"
    DS_FLAGS=-DDS_OLDER
    broken "without the inner method: the view and iPadOS's figure taken for one" dock/Dock.x 's/CGFloat near = [^\n]*/CGFloat near = 1.5;/' "found by its place"
    broken "without the inner method: a neighbour taken for the icon at rest" dock/Dock.x 's/    if \(!\(away > 0\.5\)\) return nil;\n//' "nobody can be told"
    broken "without the inner method: another shape asked" dock/Dock.x 's/    if \(m && !strcmp\(method_getTypeEncoding\(m\) \?: "", "\@24\@0:8\@16"\)\) \{\n        id v/    if (m) {\n        id v/' ""
    broken "without the inner method: the neighbour's place" dock/Dock.x 's/fabs\(p\.y - away - seen\.y\) > near/fabs(p.y - away - seen.y) > 80.0/' "the Dock away"
    DS_FLAGS=
    wired 'MSHookMessageEx[(]c, NSSelectorFromString[(]name[)], with, was[)]' 'strcmp(method_getTypeEncoding(m) ?: "", "{CGRect={CGPoint=dd}{CGSize=dd}}24@0:8@16")) return NO;' "hooked in the one shape read"
    chosen 'DMDockSideHookHomePlace();'
fi
docks_end test-docksidehome
