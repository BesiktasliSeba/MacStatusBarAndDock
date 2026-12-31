#!/bin/bash
# FEATURE: dock
# test-docksidepicture.sh -- an icon held in a side Dock is held up as it is drawn, upright, and its picture goes back under the menu that closes (GitHub #32, found by
# HYWmdev). See test-docksidepicture.m. The Dock part's own code run, then broken copies that must fail. DS_TREE: another tree (1.9.5.3.2's must fail).
cd "$(dirname "$0")" || exit 1
. ./dockside-stage.sh
docks_cut() { local D=$1/dock/Dock.x; docks_common "$D"
    if grep -q '^static UITargetedPreview \*DMDockSideUprightPreview(' "$D"; then echo '#define DS_HAS_PICTURE 1'; fn "$D" 'static BOOL DMDockAsks('; one "$D" 'static __weak UIView *gDockSideShelf'
        fn "$D" 'static UIView *DMDockSideShelf(void) {'; one "$D" 'static void DMDockSideShelfAway(void) {'; fn "$D" 'static UITargetedPreview *DMDockSideUprightPreview('; fi; }
docks_main test-docksidepicture
if [ -z "${DS_TREE:-}" ]; then
    broken "the hold switch at 0 is 1.9.5.3.2" common/DockSide.h 's/#define MSBD_DOCK_SIDE_PICTURE_SHIPPED 1/#define MSBD_DOCK_SIDE_PICTURE_SHIPPED 0/' "corner on corner"
    broken "hung in the Dock's turned view" dock/Dock.x 's/initWithContainer:shelf center:o/initWithContainer:gDockSideHost center:[shelf convertPoint:o toView:gDockSideHost]/' "corner on corner"
    broken "hung in the Dock's root: the order of the fork's first repair" dock/Dock.x 's/initWithContainer:shelf center:o/initWithContainer:shelf.superview center:o/' "the menu closes"
    broken "the view laid at the end of the window" dock/Dock.x 's/\[over insertSubview:shelf aboveSubview:host\]/[over addSubview:shelf]/' "when something moved it"
    broken "its place never looked at again" dock/Dock.x 's/if \(h \+ 1 >= row\.count \|\| row\[h \+ 1\] != shelf\)/if (!shelf.superview)/' "when something moved it"
    broken "the view takes the touches" dock/Dock.x 's/shelf\.userInteractionEnabled = NO;/shelf.userInteractionEnabled = YES;/' "every touch"
    broken "the magnification forgotten" dock/Dock.x 's/CGAffineTransformMakeScale\(k, k\)\]/own.target.transform]/' "corner on corner"
    broken "a mirrored picture hung all the same" common/DockSide.h 's/ \|\| !\(ax > 0\.05\)//; s/fabs\(ax - by\) > 0\.005/fabs(fabs(ax) - by) > 0.005/' "a picture drawn crooked"
    broken "a crooked one too" common/DockSide.h 's/ \|\| fabs\(ay\) > 0\.005 \|\| fabs\(bx\) > 0\.005//; s/ \|\| fabs\(ax - by\) > 0\.005//' "a picture drawn crooked"
    broken "every icon in the Dock's window" dock/Dock.x 's/ \|\| !DMIsDockIcon\(icon\) \|\| !\[pic isDescendantOfView:icon\]\) return own;/ || ![pic isDescendantOfView:icon]) return own;/' "in an open folder"
    broken "the bottom too" common/DockSide.h 's/MSBD_DOCK_SIDE_PICTURE_SHIPPED && \(side == MSBDDockLeft \|\| side == MSBDDockRight\)/MSBD_DOCK_SIDE_PICTURE_SHIPPED/' "the Dock at the bottom"
    wired 'MSHookMessageEx[(]c, s, [(]IMP[)]DMIconPreview' '!strcmp(method_getTypeEncoding(m) ?: "", "@36@0:8@16Q24B32")' "hooked in the one shape read"
    chosen 'DMDockSideHookPreview();'
fi
docks_end test-docksidepicture
