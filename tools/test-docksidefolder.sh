#!/bin/bash
# FEATURE: dock
# test-docksidefolder.sh -- a folder in a side Dock opens out of its icon and closes back into it (GitHub #32, found by HYWmdev). See test-docksidefolder.m. The Dock
# part's own code run, then broken copies that must fail. DS_TREE: another tree (1.9.5.3.2's must fail).
cd "$(dirname "$0")" || exit 1
. ./dockside-stage.sh
docks_cut() { local D=$1/dock/Dock.x; docks_common "$D"; {
    if grep -q '^static UIView \*DMDockSideZoomUpright(' "$D"; then echo '#define DS_HAS_FOLDER 1'; fn "$D" 'static BOOL DMDockAsks('; one "$D" 'static id DMDockAsksFor('
        one "$D" 'static id (*o_DMFolderZoomIn)'; one "$D" 'static BOOL (*o_DMFolderZoomHangs)'; fn "$D" 'static UIView *DMDockSideZoomUpright('
        one "$D" 'static id DMFolderZoomIn('; one "$D" 'static id DMFolderZoomFrom('; one "$D" 'static BOOL DMFolderZoomHangs('; fn "$D" 'static void DMDockSideHookFolderZoom(void) {'; fi; } > "$W/folder-real.inc"; }
docks_main test-docksidefolder
if [ -z "${DS_TREE:-}" ]; then
    broken "the hold switch at 0 is 1.9.5.3.2" common/DockSide.h 's/#define MSBD_DOCK_SIDE_FOLDER_ZOOM_SHIPPED 1/#define MSBD_DOCK_SIDE_FOLDER_ZOOM_SHIPPED 0/' "closed: the folder lies"
    broken "the turned view asked for the folder's middle" dock/Dock.x 's/    MSHookMessageEx\(c, from, [^\n]*\n//' "open: it fills"
    broken "the zoom's view in the turned Dock" dock/Dock.x 's/    MSHookMessageEx\(c, in, [^\n]*\n//' "closed: the folder lies"
    broken "hung on the icon all the same" dock/Dock.x 's/    MSHookMessageEx\(c, hangs, [^\n]*\n//' "never hung"
    broken "the bottom too" common/DockSide.h 's/MSBD_DOCK_SIDE_FOLDER_ZOOM_SHIPPED && \(side == MSBDDockLeft \|\| side == MSBDDockRight\)/MSBD_DOCK_SIDE_FOLDER_ZOOM_SHIPPED/' "the bottom: iPadOS"
    broken "any Dock's folder" dock/Dock.x 's/ && dock\.isViewLoaded && dock\.view == host \? host\.superview : nil;/ ? host.superview : nil;/' "a TV"
    wired 'DMLog[(]@"[[]dockside[]] a folder.s zoom is not as read here' '|| strcmp(method_getTypeEncoding(h) ?: "", "B16@0:8")) {' "hooked in the shapes read only, all three or none"
    chosen 'DMDockSideHookFolderZoom();'
fi
docks_end test-docksidefolder
