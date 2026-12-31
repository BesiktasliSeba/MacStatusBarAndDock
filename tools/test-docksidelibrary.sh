#!/bin/bash
# FEATURE: dock
# test-docksidelibrary.sh -- the App Library flies into its icon in a side Dock, the small tiles onto the small tiles (GitHub #32, found by HYWmdev). See
# test-docksidelibrary.m. The Dock part's own code run, then broken copies that must fail. DS_TREE: another tree (1.9.5.3.2's must fail).
cd "$(dirname "$0")" || exit 1
. ./dockside-stage.sh
docks_cut() { local D=$1/dock/Dock.x; docks_common "$D"; {
    if grep -q '^static CGRect DMLibraryTileFrom(' "$D"; then echo '#define DS_HAS_LIBRARY 1'; fn "$D" 'static BOOL DMDockAsks('; one "$D" 'static id DMDockAsksFor('; fn "$D" 'static UIView *DMDockSideLibraryIcon('
        one "$D" 'static CGRect (*o_DMLibraryTileFrom)'; one "$D" 'static void (*o_DMLibraryTileHangs)'; fn "$D" 'static CGRect DMLibraryTileFrom('; fn "$D" 'static void DMLibraryTileHangs('; fn "$D" 'static void DMDockSideHookLibrary(void) {'; fi; } > "$W/library-real.inc"; }
docks_main test-docksidelibrary
if [ -z "${DS_TREE:-}" ]; then
    broken "the hold switch at 0 is 1.9.5.3.2" common/DockSide.h 's/#define MSBD_DOCK_SIDE_LIBRARY_SHIPPED 1/#define MSBD_DOCK_SIDE_LIBRARY_SHIPPED 0/' "first tile lands"
    broken "each tile still hung on the icon" dock/Dock.x 's/    MSHookMessageEx\(c, hangs, \(IMP\)DMLibraryTileHangs[^\n]*\n//' "no tile hangs"
    broken "the place while the Dock is away" common/DockSide.h 's/mx \+ rest\.x - now\.x \+/mx +/' "first tile lands"
    broken "the small tiles turned with the Dock" common/DockSide.h 's/CGRectGetMidY\(tile\) - my\), MSBDDockSideIconTransform\(side\)\)/CGRectGetMidY(tile) - my), CGAffineTransformIdentity)/' "small tiles"
    broken "turned the other way" common/DockSide.h 's/CGRectGetMidY\(tile\) - my\), MSBDDockSideIconTransform\(side\)\)/CGRectGetMidY(tile) - my), MSBDDockSideHostTransform(side))/' "left, next to Finder: the small tiles"
    broken "the views' place taken for the glass's" dock/Dock.x 's/icon\.layer\.presentationLayer \?: icon\.layer/icon.layer/' "first tile lands"
    broken "the bottom too" common/DockSide.h 's/MSBD_DOCK_SIDE_LIBRARY_SHIPPED && \(side == MSBDDockLeft \|\| side == MSBDDockRight\)/MSBD_DOCK_SIDE_LIBRARY_SHIPPED/' "the bottom"
    broken "any space" dock/Dock.x 's/    if \(fabs\(x\.x - o\.x - 100\.0\) > 0\.1[^\n]*\n//' "not upright"
    broken "a library's icon anywhere" dock/Dock.x 's/ && DMDockSideInHost\(icon\) && DMIsDockIcon\(icon\) \? icon : nil;/ ? icon : nil;/; s/DMDockSideInHost\(source\) && DMIsDockIcon\(source\)/YES/' "not in the Dock"
    wired 'DMLog[(]@"[[]dockside[]] the App Library.s flight is not as read here' '"v96@0:8@16@24{CGRect={CGPoint=dd}{CGSize=dd}}32{CGRect={CGPoint=dd}{CGSize=dd}}64")) {' "hooked in the shapes read only, both or none"
    chosen 'DMDockSideHookLibrary();'
fi
docks_end test-docksidelibrary
