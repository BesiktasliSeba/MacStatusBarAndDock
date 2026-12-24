// MSBDDebugBridgeImpl.h -- Included at EOF of StatusBar.x ONLY under #if DEBUG (0 bytes in FINALPACKAGE=1).
#if DEBUG
MSBD_INTERNAL UIPanGestureRecognizer * MSBD_DBG_DMA5AerialDrag(UIView *stage) { return DMA5AerialDrag(stage); }
MSBD_INTERNAL void MSBD_DBG_DMA5CornersInfo(void) { DMA5CornersInfo(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMA5DragAllowedAt(UIView *stage, CGPoint p) { return DMA5DragAllowedAt(stage, p); }
MSBD_INTERNAL void MSBD_DBG_DMA5PictureLeakTest(UIView *stage) { DMA5PictureLeakTest(stage); }
MSBD_INTERNAL NSString * MSBD_DBG_DMA5Types(const char *enc) { return DMA5Types(enc); }
MSBD_INTERNAL void MSBD_DBG_DMALGalleryDump(void) { DMALGalleryDump(); }
MSBD_INTERNAL void MSBD_DBG_DMAMAsk(NSString *bundle, BOOL force) { DMAMAsk(bundle, force); }
MSBD_INTERNAL void MSBD_DBG_DMAMDebugTrigger(NSString *cmd) { DMAMDebugTrigger(cmd); }
MSBD_INTERNAL NSArray * MSBD_DBG_DMAMRows(NSString *bundle, NSString *menu) { return DMAMRows(bundle, menu); }
MSBD_INTERNAL void MSBD_DBG_DMAPFakeBarItem(NSString *args) { DMAPFakeBarItem(args); }
MSBD_INTERNAL BOOL MSBD_DBG_DMAPTrigger(NSString *cmd) { return DMAPTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMAXRunning(void) { return DMAXRunning(); }
MSBD_INTERNAL void MSBD_DBG_DMActMonProbe(void) { DMActMonProbe(); }
MSBD_INTERNAL SBApplication * MSBD_DBG_DMActiveApp(void) { return DMActiveApp(); }
MSBD_INTERNAL DMEngine MSBD_DBG_DMActiveEngine(void) { return DMActiveEngine(); }
MSBD_INTERNAL void MSBD_DBG_DMActivityMonitorOpen(void) { DMActivityMonitorOpen(); }
MSBD_INTERNAL void MSBD_DBG_DMAerial5GiveBackPrefs(NSString *why) { DMAerial5GiveBackPrefs(why); }
MSBD_INTERNAL void MSBD_DBG_DMAerial5SwallowPrefs(NSString *why) { DMAerial5SwallowPrefs(why); }
MSBD_INTERNAL void MSBD_DBG_DMAerialClose(NSString *bundleID) { DMAerialClose(bundleID); }
MSBD_INTERNAL NSString * MSBD_DBG_DMAerialImageUUID(void) { return DMAerialImageUUID(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMAerialKeyboardHostIn(UIWindow *w) { return DMAerialKeyboardHostIn(w); }
MSBD_INTERNAL void MSBD_DBG_DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStage(stage, target, done); }
MSBD_INTERNAL BOOL MSBD_DBG_DMAerialResolveObfuscated(NSMutableArray<NSString *> *missing) { return DMAerialResolveObfuscated(missing); }
MSBD_INTERNAL SEL MSBD_DBG_DMAerialSel(NSString *name) { return DMAerialSel(name); }
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMAerialStages(void) { return DMAerialStages(); }
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMAerialStagesAll(void) { return DMAerialStagesAll(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMAerialToggleOn(void) { return DMAerialToggleOn(); }
MSBD_INTERNAL void MSBD_DBG_DMAerialTrigger(NSString *bundleID, CGRect frame) { DMAerialTrigger(bundleID, frame); }
MSBD_INTERNAL UIWindow * MSBD_DBG_DMAerialWindow(void) { return DMAerialWindow(); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMAllWindows(void) { return DMAllWindows(); }
MSBD_INTERNAL UIViewController * MSBD_DBG_DMAnyContextMenuVC(UIWindow **inWindow) { return DMAnyContextMenuVC(inWindow); }
MSBD_INTERNAL SBApplication * MSBD_DBG_DMAppForBundle(NSString *bundleID) { return DMAppForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBD_DBG_DMAppNeedsFullScreen(NSString *bundleID) { return DMAppNeedsFullScreen(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMAppSizeDebugTrigger(NSString *cmd) { DMAppSizeDebugTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMAppStoreUpdates(void) { DMAppStoreUpdates(); }
MSBD_INTERNAL void MSBD_DBG_DMApplyHalfQuarterSwap(UIView *half, NSString *halfSlot, UIView *quarter, NSString *quarterSlot) { DMApplyHalfQuarterSwap(half, halfSlot, quarter, quarterSlot); }
MSBD_INTERNAL void MSBD_DBG_DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged) { DMAudioSingleSourceUpdate(playing, mixingJustChanged); }
MSBD_INTERNAL float MSBD_DBG_DMAudioVolumeForBundle(NSString *bid) { return DMAudioVolumeForBundle(bid); }
MSBD_INTERNAL int MSBD_DBG_DMAudioVolumeToken(NSString *bid) { return DMAudioVolumeToken(bid); }
MSBD_INTERNAL void MSBD_DBG_DMAutoHideDebugInfo(void) { DMAutoHideDebugInfo(); }
MSBD_INTERNAL void MSBD_DBG_DMAutoHideRefreshTimerIfStarted(void) { DMAutoHideRefreshTimerIfStarted(); }
MSBD_INTERNAL void MSBD_DBG_DMBannerDebug(NSString *what) { DMBannerDebug(what); }
MSBD_INTERNAL void MSBD_DBG_DMBannerStyleLook(NSString *why) { DMBannerStyleLook(why); }
MSBD_INTERNAL BOOL MSBD_DBG_DMBannerStyleSwitchDue(void) { return DMBannerStyleSwitchDue(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMBannersOn(void) { return DMBannersOn(); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMBarCopyHeight(UIView *fg) { return DMBarCopyHeight(fg); }
MSBD_INTERNAL id MSBD_DBG_DMBarFrontInUseIdentity(void) { return DMBarFrontInUseIdentity(); }
MSBD_INTERNAL int MSBD_DBG_DMBarFrontOn(UIScreen *tv, SBApplication **app, NSString **key, BOOL *noLights, BOOL *native) { return DMBarFrontOn(tv, app, key, noLights, native); }
MSBD_INTERNAL BOOL MSBD_DBG_DMBarLockedNow(void) { return DMBarLockedNow(); }
MSBD_INTERNAL double MSBD_DBG_DMBarSizeBatteryScale(id battery) { return DMBarSizeBatteryScale(battery); }
MSBD_INTERNAL id MSBD_DBG_DMBarSizeObjectOf(id o, const char *name) { return DMBarSizeObjectOf(o, name); }
MSBD_INTERNAL CGRect MSBD_DBG_DMBarUntransformed(UIView *v) { return DMBarUntransformed(v); }
MSBD_INTERNAL BOOL MSBD_DBG_DMBattTrigger(NSString *cmd) { return DMBattTrigger(cmd); }
MSBD_INTERNAL NSString * MSBD_DBG_DMBoolStr(id obj, NSString *name) { return DMBoolStr(obj, name); }
MSBD_INTERNAL void MSBD_DBG_DMCC18DebugTrigger(NSString *cmd) { DMCC18DebugTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddDecide(NSString *when) { DMCCAutoAddDecide(when); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddInit(void) { DMCCAutoAddInit(); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddMark(NSString *key, NSString *value) { DMCCAutoAddMark(key, value); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddMeasureNow(NSString *when) { DMCCAutoAddMeasureNow(when); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddRects(void) { DMCCAutoAddRects(); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddReport(void) { DMCCAutoAddReport(); }
MSBD_INTERNAL void MSBD_DBG_DMCCAutoAddTestList(NSString *mid, BOOL add) { DMCCAutoAddTestList(mid, add); }
MSBD_INTERNAL void MSBD_DBG_DMCCPDebugTrigger(NSString *cmd) { DMCCPDebugTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMCCProbeIvarPath(NSString *spec) { DMCCProbeIvarPath(spec); }
MSBD_INTERNAL void MSBD_DBG_DMCCProbeOpen(BOOL show) { DMCCProbeOpen(show); }
MSBD_INTERNAL void MSBD_DBG_DMCCProbeProtocol(NSString *name) { DMCCProbeProtocol(name); }
MSBD_INTERNAL void MSBD_DBG_DMCCProbeSettings(void) { DMCCProbeSettings(); }
MSBD_INTERNAL void MSBD_DBG_DMCCProbeSizes(void) { DMCCProbeSizes(); }
MSBD_INTERNAL id MSBD_DBG_DMCCSettingsProvider(void) { return DMCCSettingsProvider(); }
MSBD_INTERNAL void MSBD_DBG_DMCCStyleLook(NSString *why) { DMCCStyleLook(why); }
MSBD_INTERNAL BOOL MSBD_DBG_DMCCStyleSwitchDue(void) { return DMCCStyleSwitchDue(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMCCTDebugTrigger(NSString *cmd) { return DMCCTDebugTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMCPUSample(double seconds) { DMCPUSample(seconds); }
MSBD_INTERNAL id MSBD_DBG_DMCall(id obj, NSString *name) { return DMCall(obj, name); }
MSBD_INTERNAL void MSBD_DBG_DMCloseMenuIfOrientationStale(void) { DMCloseMenuIfOrientationStale(); }
MSBD_INTERNAL void MSBD_DBG_DMCloseOverlay(void) { DMCloseOverlay(); }
MSBD_INTERNAL id MSBD_DBG_DMCmdTabSelectedItem(id vc) { return DMCmdTabSelectedItem(vc); }
MSBD_INTERNAL void MSBD_DBG_DMCollectClassNames(UIView *v, int depth, NSMutableArray *out) { DMCollectClassNames(v, depth, out); }
MSBD_INTERNAL id MSBD_DBG_DMControlCenterController(void) { return DMControlCenterController(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMCoverSheetShown(void) { return DMCoverSheetShown(); }
MSBD_INTERNAL void MSBD_DBG_DMCustomShortcutsDebug(NSString *cmd) { DMCustomShortcutsDebug(cmd); }
MSBD_INTERNAL UIView * MSBD_DBG_DMDateStringView(UIView *container) { return DMDateStringView(container); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMDesiredWindowLevel(void) { return DMDesiredWindowLevel(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMDesktopFindPageOne(void) { return DMDesktopFindPageOne(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMDispKeyOfScreen(UIScreen *s) { return DMDispKeyOfScreen(s); }
MSBD_INTERNAL BOOL MSBD_DBG_DMDispSettingsTrigger(NSString *cmd) { return DMDispSettingsTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMTVTurnTrigger(NSString *cmd) { return DMTVTurnTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMDispSpikeTrigger(NSString *cmd) { return DMDispSpikeTrigger(cmd); }
MSBD_INTERNAL int MSBD_DBG_DMDockSideNow(CGSize screen) { return DMDockSideNow(screen); }
MSBD_INTERNAL double MSBD_DBG_DMDockSideStripNow(CGSize screen, int side) { return DMDockSideStripNow(screen, side); }
MSBD_INTERNAL void MSBD_DBG_DMDockTrashTest(NSString *spec) { DMDockTrashTest(spec); }
MSBD_INTERNAL void MSBD_DBG_DMDumpViewTree(UIView *v, int depth) { DMDumpViewTree(v, depth); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMEffectiveAlpha(UIView *v) { return DMEffectiveAlpha(v); }
MSBD_INTERNAL UIView * MSBD_DBG_DMEnclosingTile(UIView *v, BOOL stockToo) { return DMEnclosingTile(v, stockToo); }
MSBD_INTERNAL NSString * MSBD_DBG_DMEngineWarningText(NSString *lib, NSString *version, BOOL *needed) { return DMEngineWarningText(lib, version, needed); }
MSBD_INTERNAL UIScreen * MSBD_DBG_DMExternalScreenOf(UIView *v) { return DMExternalScreenOf(v); }
MSBD_INTERNAL UIView * MSBD_DBG_DMFDDownloadsIconAt(CGPoint sp) { return DMFDDownloadsIconAt(sp); }
MSBD_INTERNAL NSString * MSBD_DBG_DMFDIconFolder(UIView *icon) { return DMFDIconFolder(icon); }
MSBD_INTERNAL BOOL MSBD_DBG_DMFFTrigger(NSString *cmd) { return DMFFTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMFakeResize(CGFloat dx, CGFloat dy) { DMFakeResize(dx, dy); }
MSBD_INTERNAL void MSBD_DBG_DMFindByClass(UIView *v, NSString *keyword, int depth, UIWindow *w) { DMFindByClass(v, keyword, depth, w); }
MSBD_INTERNAL UIView * MSBD_DBG_DMFindForegroundView(UIView *v) { return DMFindForegroundView(v); }
MSBD_INTERNAL UIView * MSBD_DBG_DMFindIconView(UIView *v, NSString *bundleID) { return DMFindIconView(v, bundleID); }
MSBD_INTERNAL UIView * MSBD_DBG_DMFindMilkyWayWindow(NSString *bundleID) { return DMFindMilkyWayWindow(bundleID); }
MSBD_INTERNAL DMFinderWindow * MSBD_DBG_DMFinderFront(void) { return DMFinderFront(); }
MSBD_INTERNAL void MSBD_DBG_DMFinderICleanRespring(NSString *line) { DMFinderICleanRespring(line); }
MSBD_INTERNAL void MSBD_DBG_DMFinderOpen(NSString *path, BOOL newWindow) { DMFinderOpen(path, newWindow); }
MSBD_INTERNAL void MSBD_DBG_DMFinderTestDragTo(NSString *spec) { DMFinderTestDragTo(spec); }
MSBD_INTERNAL UIView * MSBD_DBG_DMFirstStringView(UIView *container) { return DMFirstStringView(container); }
MSBD_INTERNAL BOOL MSBD_DBG_DMFitEnabled(void) { return DMFitEnabled(); }
MSBD_INTERNAL void MSBD_DBG_DMFitGroupForget(NSString *bundleID) { DMFitGroupForget(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMFitWindowContent(UIView *window, BOOL swapForLandscape) { DMFitWindowContent(window, swapForLandscape); }
MSBD_INTERNAL id MSBD_DBG_DMFloatingDockController(void) { return DMFloatingDockController(); }
MSBD_INTERNAL uint64_t MSBD_DBG_DMFootprintBytes(int pid) { return DMFootprintBytes(pid); }
MSBD_INTERNAL void MSBD_DBG_DMForceQuit(SBApplication *app) { DMForceQuit(app); }
MSBD_INTERNAL void MSBD_DBG_DMForceQuitAll(void) { DMForceQuitAll(); }
MSBD_INTERNAL void MSBD_DBG_DMForceQuitBundle(NSString *bundleID) { DMForceQuitBundle(bundleID); }
MSBD_INTERNAL SBApplication * MSBD_DBG_DMFrontApp(void) { return DMFrontApp(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMHalfQuarterPlan(UIView **halfStage, NSString **halfSlot, NSArray<UIView *> **quarterStages, NSArray<NSString *> **quarterSlots) { return DMHalfQuarterPlan(halfStage, halfSlot, quarterStages, quarterSlots); }
MSBD_INTERNAL BOOL MSBD_DBG_DMHardwareKeyboardAttached(void) { return DMHardwareKeyboardAttached(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMHostFor(UIView *fg) { return DMHostFor(fg); }
MSBD_INTERNAL NSString * MSBD_DBG_DMIconViewApp(id iconView) { return DMIconViewApp(iconView); }
MSBD_INTERNAL void MSBD_DBG_DMInitTodayOffsetProbe(void) { DMInitTodayOffsetProbe(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMIsSceneOfBundle(id s, NSString *bundle) { return DMIsSceneOfBundle(s, bundle); }
MSBD_INTERNAL BOOL MSBD_DBG_DMIsZetsuWindow(id v) { return DMIsZetsuWindow(v); }
MSBD_INTERNAL NSString * MSBD_DBG_DMJailbreakAfterRestart(void) { return DMJailbreakAfterRestart(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMJailbreakTitle(void) { return DMJailbreakTitle(); }
MSBD_INTERNAL void MSBD_DBG_DMKBGateList(NSSet<NSString *> * __strong *behind, NSString * __strong *active) { DMKBGateList(behind, active); }
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyLogHides(UIPress *p) { return DMKeyLogHides(p); }
MSBD_INTERNAL id MSBD_DBG_DMKeyboardFocusController(void) { return DMKeyboardFocusController(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyboardHostIsContainer(UIView *v) { return DMKeyboardHostIsContainer(v); }
MSBD_INTERNAL BOOL MSBD_DBG_DMKeyboardHostIsWholeScreen(UIView *v) { return DMKeyboardHostIsWholeScreen(v); }
MSBD_INTERNAL id MSBD_DBG_DMKeyboardHostOwningScene(UIView *host) { return DMKeyboardHostOwningScene(host); }
MSBD_INTERNAL UIView * MSBD_DBG_DMKeyboardPresentingHost(void) { return DMKeyboardPresentingHost(); }
MSBD_INTERNAL uint64_t MSBD_DBG_DMKeyboardSenderID(void) { return DMKeyboardSenderID(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMKeyboardWindowHit(UIWindow *w, CGPoint wp) { return DMKeyboardWindowHit(w, wp); }
MSBD_INTERNAL BOOL MSBD_DBG_DMLATrigger(NSString *cmd) { return DMLATrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMLaunchAsWindow(NSString *bundleID) { DMLaunchAsWindow(bundleID); }
MSBD_INTERNAL CGRect MSBD_DBG_DMLayoutFrame(NSString *name) { return DMLayoutFrame(name); }
MSBD_INTERNAL CGRect MSBD_DBG_DMLayoutFrameWindow(NSString *name) { return DMLayoutFrameWindow(name); }
MSBD_INTERNAL UIView * MSBD_DBG_DMLeadingContainer(UIView *fg) { return DMLeadingContainer(fg); }
MSBD_INTERNAL NSString * MSBD_DBG_DMLibraryShowCall(BOOL up) { return DMLibraryShowCall(up); }
MSBD_INTERNAL BOOL MSBD_DBG_DMLibraryVisible(void) { return DMLibraryVisible(); }
MSBD_INTERNAL void MSBD_DBG_DMLightAction(NSInteger which) { DMLightAction(which); }
MSBD_INTERNAL NSSet<NSString *> * MSBD_DBG_DMLiveRunningBundleIDs(void) { return DMLiveRunningBundleIDs(); }
MSBD_INTERNAL void MSBD_DBG_DMLoadPrefs(void) { DMLoadPrefs(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMLockFirstPageTrigger(NSString *cmd) { return DMLockFirstPageTrigger(cmd); }
MSBD_INTERNAL NSString * MSBD_DBG_DMLockRead(void) { return DMLockRead(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMLockUp(id mgr) { return DMLockUp(mgr); }
MSBD_INTERNAL UIView * MSBD_DBG_DMMSWFullScreenView(NSString *bundle, BOOL logAll) { return DMMSWFullScreenView(bundle, logAll); }
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWHasMethod(Class c, NSString *sel, NSString *types) { return DMMSWHasMethod(c, sel, types); }
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWSMTrigger(NSString *cmd) { return DMMSWSMTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMMSWTrigger(NSString *cmd) { return DMMSWTrigger(cmd); }
MSBD_INTERNAL UIView * MSBD_DBG_DMMenuHost(void) { return DMMenuHost(); }
MSBD_INTERNAL UIWindow * MSBD_DBG_DMMilkyWayLayer(void) { return DMMilkyWayLayer(); }
MSBD_INTERNAL NSUInteger MSBD_DBG_DMMilkyWayWindowCount(void) { return DMMilkyWayWindowCount(); }
MSBD_INTERNAL void MSBD_DBG_DMMinimize(void) { DMMinimize(); }
MSBD_INTERNAL void MSBD_DBG_DMMinimizeActiveApp(void) { DMMinimizeActiveApp(); }
MSBD_INTERNAL NSUInteger MSBD_DBG_DMMinimizeAllWindowsOn(UIScreen *screen) { return DMMinimizeAllWindowsOn(screen); }
MSBD_INTERNAL DMNativeWindow * MSBD_DBG_DMNativeActiveApp(void) { return DMNativeActiveApp(); }
MSBD_INTERNAL CGRect MSBD_DBG_DMNewWindowFrame(void) { return DMNewWindowFrame(); }
MSBD_INTERNAL void MSBD_DBG_DMOfferRAMCPU(void) { DMOfferRAMCPU(); }
MSBD_INTERNAL void MSBD_DBG_DMOpenAirPodsMenu(UIButton *btn) { DMOpenAirPodsMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenApp(NSString *bundleID) { DMOpenApp(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMOpenAppFullScreen(NSString *bundleID) { DMOpenAppFullScreen(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMOpenAppMenu(UIButton *btn) { DMOpenAppMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenAppOwnMenu(UIButton *btn) { DMOpenAppOwnMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenAudioMenu(UIButton *btn) { DMOpenAudioMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenBatteryMenu(UIButton *btn) { DMOpenBatteryMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenEditMenu(UIButton *btn) { DMOpenEditMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenFullScreen(NSString *bundleID) { DMOpenFullScreen(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMOpenGoMenu(UIButton *btn) { DMOpenGoMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenJailbreakFolder(void) { DMOpenJailbreakFolder(); }
MSBD_INTERNAL void MSBD_DBG_DMOpenMenu(UIButton *btn) { DMOpenMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenMenuForButton(UIButton *b) { DMOpenMenuForButton(b); }
MSBD_INTERNAL void MSBD_DBG_DMOpenSSHMenu(UIButton *btn) { DMOpenSSHMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenStatusBarSettings(uint32_t target) { DMOpenStatusBarSettings(target); }
MSBD_INTERNAL BOOL MSBD_DBG_DMOpenTodayPanel(UIButton *clockBtn) { return DMOpenTodayPanel(clockBtn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenURL(NSString *urlString, NSString *tag) { DMOpenURL(urlString, tag); }
MSBD_INTERNAL void MSBD_DBG_DMOpenVPNMenu(UIButton *btn) { DMOpenVPNMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenWiFiMenu(UIButton *btn) { DMOpenWiFiMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOpenWindowMenu(UIButton *btn) { DMOpenWindowMenu(btn); }
MSBD_INTERNAL void MSBD_DBG_DMOrientationFeedWant(BOOL want) { DMOrientationFeedWant(want); }
MSBD_INTERNAL void MSBD_DBG_DMPointHunt(UIView *v, UIWindow *w, CGPoint pt, NSString *chain) { DMPointHunt(v, w, pt, chain); }
MSBD_INTERNAL BOOL MSBD_DBG_DMPointOnOwnKeyboard(CGPoint p) { return DMPointOnOwnKeyboard(p); }
MSBD_INTERNAL void MSBD_DBG_DMPostAppBridgeAction(NSString *bundleID, NSString *action) { DMPostAppBridgeAction(bundleID, action); }
MSBD_INTERNAL void MSBD_DBG_DMPrewarmQuitClear(NSString *bundleID) { DMPrewarmQuitClear(bundleID); }
MSBD_INTERNAL double MSBD_DBG_DMProcessAge(void) { return DMProcessAge(); }
MSBD_INTERNAL void MSBD_DBG_DMPtrInfo(void) { DMPtrInfo(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMPtrShakeTrigger(NSString *cmd) { return DMPtrShakeTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMQuickLookProbe(void) { DMQuickLookProbe(); }
MSBD_INTERNAL NSArray * MSBD_DBG_DMRAMCPUInPlaceList(id provider) { return DMRAMCPUInPlaceList(provider); }
MSBD_INTERNAL BOOL MSBD_DBG_DMRAMCPUOfferDeclined(void) { return DMRAMCPUOfferDeclined(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMRStripTrigger(NSString *cmd) { return DMRStripTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMRZInfo(void) { DMRZInfo(); }
MSBD_INTERNAL void MSBD_DBG_DMRaiseStageForBundle(NSString *bundle) { DMRaiseStageForBundle(bundle); }
MSBD_INTERNAL void MSBD_DBG_DMReadRingerState(void) { DMReadRingerState(); }
MSBD_INTERNAL long MSBD_DBG_DMRealInterfaceOrientation(void) { return DMRealInterfaceOrientation(); }
MSBD_INTERNAL void MSBD_DBG_DMRecordDockRecents(double seconds) { DMRecordDockRecents(seconds); }
MSBD_INTERNAL void MSBD_DBG_DMRecordStages(double seconds) { DMRecordStages(seconds); }
MSBD_INTERNAL void MSBD_DBG_DMRefreshVPNState(void) { DMRefreshVPNState(); }
MSBD_INTERNAL void MSBD_DBG_DMRememberStageFrame(UIView *stage) { DMRememberStageFrame(stage); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMRemoteKeyboardHeight(void) { return DMRemoteKeyboardHeight(); }
MSBD_INTERNAL void MSBD_DBG_DMRemoveOverlayNow(void) { DMRemoveOverlayNow(); }
MSBD_INTERNAL void MSBD_DBG_DMRespringChecked(void) { DMRespringChecked(); }
MSBD_INTERNAL Class MSBD_DBG_DMSBClass(const char *uikitName) { return DMSBClass(uikitName); }
MSBD_INTERNAL void MSBD_DBG_DMSBDiagFlush(void) { DMSBDiagFlush(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSBIsBarWindowName(NSString *name) { return DMSBIsBarWindowName(name); }
MSBD_INTERNAL id MSBD_DBG_DMSBManager(const char *cls) { return DMSBManager(cls); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSBUseSTUI(void) { return DMSBUseSTUI(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMApplyLayouts(NSDictionary<NSString *, NSString *> *keyToLayout) { return DMSMApplyLayouts(keyToLayout); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrAttributedSize(id attrs, DMSMAttributedSize *out) { return DMSMAttrAttributedSize(attrs, out); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrCenter(id attrs, CGPoint *out) { return DMSMAttrCenter(attrs, out); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrSystemManaged(id attrs, BOOL *out) { return DMSMAttrSystemManaged(attrs, out); }
MSBD_INTERNAL long long MSBD_DBG_DMSMAttrTimeOr(id attrs, long long dflt) { return DMSMAttrTimeOr(attrs, dflt); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMAttrsFullScreen(id attrs) { return DMSMAttrsFullScreen(attrs); }
MSBD_INTERNAL void MSBD_DBG_DMSMBringToFront(NSString *key) { DMSMBringToFront(key); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMCardBundle(UIView *card) { return DMSMCardBundle(card); }
MSBD_INTERNAL UIView * MSBD_DBG_DMSMCardFor(NSString *key) { return DMSMCardFor(key); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCardIsFullSize(UIView *card) { return DMSMCardIsFullSize(card); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMCardKey(UIView *card) { return DMSMCardKey(card); }
MSBD_INTERNAL UIView * MSBD_DBG_DMSMCardOfView(UIView *v) { return DMSMCardOfView(v); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCardsTrigger(NSString *cmd) { return DMSMCardsTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMCfgBounds(id cfg, CGRect *out) { return DMSMCfgBounds(cfg, out); }
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMCheckAPIFull(NSString *simulate, NSUInteger *checked, NSArray<NSString *> **optional, NSArray<NSString *> **featuresOff, BOOL *rowPassed, NSDictionary<NSString *, NSString *> **variants, double *sizedThreshold) { return DMSMCheckAPIFull(simulate, checked, optional, featuresOff, rowPassed, variants, sizedThreshold); }
MSBD_INTERNAL void MSBD_DBG_DMSMChrome(UIView *card) { DMSMChrome(card); }
MSBD_INTERNAL id MSBD_DBG_DMSMCoordinator(void) { return DMSMCoordinator(); }
MSBD_INTERNAL void MSBD_DBG_DMSMDebugBars(void) { DMSMDebugBars(); }
MSBD_INTERNAL void MSBD_DBG_DMSMDebugPtrState(void) { DMSMDebugPtrState(); }
MSBD_INTERNAL void MSBD_DBG_DMSMDeskDebugFloor(void) { DMSMDeskDebugFloor(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMEngine(void) { return DMSMEngine(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMEntityUid(id e) { return DMSMEntityUid(e); }
MSBD_INTERNAL void MSBD_DBG_DMSMFitDebugState(void) { DMSMFitDebugState(); }
MSBD_INTERNAL CGSize MSBD_DBG_DMSMFitSizeInPoints(CGSize normalized, CGRect reference, long long type, CGSize screen) { return DMSMFitSizeInPoints(normalized, reference, type, screen); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMFullScreenKey(void) { return DMSMFullScreenKey(); }
MSBD_INTERNAL void MSBD_DBG_DMSMGoHomeForReal(NSString *why) { DMSMGoHomeForReal(why); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMHalfQuarterPlan(NSString **halfB, NSString **halfSlot, NSArray<NSString *> **quarterBs, NSArray<NSString *> **quarterSlots) { return DMSMHalfQuarterPlan(halfB, halfSlot, quarterBs, quarterSlots); }
MSBD_INTERNAL void MSBD_DBG_DMSMHomeDebug(void) { DMSMHomeDebug(); }
MSBD_INTERNAL NSArray<NSValue *> * MSBD_DBG_DMSMHookedIMPs(void) { return DMSMHookedIMPs(); }
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMHooksNotInstalled(NSArray<NSValue *> *before, BOOL simulate) { return DMSMHooksNotInstalled(before, simulate); }
MSBD_INTERNAL id MSBD_DBG_DMSMIdentityOfScreen(UIScreen *sc) { return DMSMIdentityOfScreen(sc); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMInFullScreenCard(UIView *v) { return DMSMInFullScreenCard(v); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMIsMainIdentity(id identity) { return DMSMIsMainIdentity(identity); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMIsMinimized(NSString *key) { return DMSMIsMinimized(key); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMItemBundle(id item) { return DMSMItemBundle(item); }
MSBD_INTERNAL id MSBD_DBG_DMSMItemFor(id stage, NSString *key, id *attrsOut) { return DMSMItemFor(stage, key, attrsOut); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMItemKey(id item) { return DMSMItemKey(item); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMItemPosition(id item, CGPoint *out) { return DMSMItemPosition(item, out); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMItemSize(id item, CGSize *out) { return DMSMItemSize(item, out); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMKeyBundle(NSString *key) { return DMSMKeyBundle(key); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMKeyText(NSString *key) { return DMSMKeyText(key); }
MSBD_INTERNAL int MSBD_DBG_DMSMLayoutGen(void) { return DMSMLayoutGen(); }
MSBD_INTERNAL int MSBD_DBG_DMSMLayoutGenFor(NSString *simulate) { return DMSMLayoutGenFor(simulate); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMLayoutName(int gen) { return DMSMLayoutName(gen); }
MSBD_INTERNAL void MSBD_DBG_DMSMLimitDebug(void) { DMSMLimitDebug(); }
MSBD_INTERNAL void MSBD_DBG_DMSMLogCorners(void) { DMSMLogCorners(); }
MSBD_INTERNAL NSMutableSet<NSString *> * MSBD_DBG_DMSMMinimizedSet(void) { return DMSMMinimizedSet(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMNormEncoding(const char *e) { return DMSMNormEncoding(e); }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> * MSBD_DBG_DMSMOpenWindowFrames(void) { return DMSMOpenWindowFrames(); }
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMOtherWays(NSDictionary<NSString *, NSString *> *variants) { return DMSMOtherWays(variants); }
MSBD_INTERNAL SBAppSwitcherPageView * MSBD_DBG_DMSMPageViewOf(UIView *card) { return DMSMPageViewOf(card); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMPerWindow(void) { return DMSMPerWindow(); }
MSBD_INTERNAL long MSBD_DBG_DMSMPolicyOf(id attrs) { return DMSMPolicyOf(attrs); }
MSBD_INTERNAL long long MSBD_DBG_DMSMPolicyOr(id attrs, long long dflt) { return DMSMPolicyOr(attrs, dflt); }
MSBD_INTERNAL NSArray * MSBD_DBG_DMSMRecentStages(void) { return DMSMRecentStages(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRedLight(NSString *key) { return DMSMRedLight(key); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRequestDisplayHome(id identity, NSString *why, BOOL emptyEntity) { return DMSMRequestDisplayHome(identity, why, emptyEntity); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMRequestWindow(NSString *key, id attrs, long policy) { return DMSMRequestWindow(key, attrs, policy); }
MSBD_INTERNAL long long MSBD_DBG_DMSMRoleOr(id stage, id item, long long dflt) { return DMSMRoleOr(stage, item, dflt); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSetFullScreenInStage(NSString *key, BOOL front) { return DMSMSetFullScreenInStage(key, front); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size) { return DMSMSetWindowGeometry(key, center, size); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSigOK(id obj, SEL sel, NSString *want, const char *what) { return DMSMSigOK(obj, sel, want, what); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMSigOfMethod(Method m) { return DMSMSigOfMethod(m); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMSigVoidObj(void) { return DMSMSigVoidObj(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMSnapMoveTarget(NSString *key, UIView *card, CGPoint t, CGPoint *at) { return DMSMSnapMoveTarget(key, card, t, at); }
MSBD_INTERNAL NSArray * MSBD_DBG_DMSMSpaceItems(id space) { return DMSMSpaceItems(space); }
MSBD_INTERNAL id MSBD_DBG_DMSMStageDisplayIdentity(id stage) { return DMSMStageDisplayIdentity(stage); }
MSBD_INTERNAL NSDictionary * MSBD_DBG_DMSMStageItemsMap(id stage) { return DMSMStageItemsMap(stage); }
MSBD_INTERNAL id MSBD_DBG_DMSMStageOf(NSString *key) { return DMSMStageOf(key); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMStripIsMenuBar(UIView *strip) { return DMSMStripIsMenuBar(strip); }
MSBD_INTERNAL NSString * MSBD_DBG_DMSMStripStateText(void) { return DMSMStripStateText(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMToggleZoom(NSString *key) { return DMSMToggleZoom(key); }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * MSBD_DBG_DMSMTurnLayouts(void) { return DMSMTurnLayouts(); }
MSBD_INTERNAL CGRect MSBD_DBG_DMSMUsableAreaForIdentity(id identity, CGSize *screenOut) { return DMSMUsableAreaForIdentity(identity, screenOut); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSMWindowAction(NSString *key, NSString *name) { return DMSMWindowAction(key, name); }
MSBD_INTERNAL NSArray<NSString *> * MSBD_DBG_DMSMWindowKeys(void) { return DMSMWindowKeys(); }
MSBD_INTERNAL void MSBD_DBG_DMSMWindowsForward(BOOL forward) { DMSMWindowsForward(forward); }
MSBD_INTERNAL void MSBD_DBG_DMSaveWindowState(void) { DMSaveWindowState(); }
MSBD_INTERNAL void MSBD_DBG_DMScaleControlCenterPanel(UIView *content) { DMScaleControlCenterPanel(content); }
MSBD_INTERNAL id MSBD_DBG_DMSceneForBundle(NSString *bundleID) { return DMSceneForBundle(bundleID); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSceneHasWindowFrame(id scene, CGRect has, CGRect f, long o) { return DMSceneHasWindowFrame(scene, has, f, o); }
MSBD_INTERNAL unsigned long MSBD_DBG_DMSceneSupportedOrientations(id scene) { return DMSceneSupportedOrientations(scene); }
MSBD_INTERNAL BOOL MSBD_DBG_DMScreenOnAndUnlocked(void) { return DMScreenOnAndUnlocked(); }
MSBD_INTERNAL long MSBD_DBG_DMScrollTurnOverridden(id self, SEL _cmd) { return DMScrollTurnOverridden(self, _cmd); }
MSBD_INTERNAL void MSBD_DBG_DMSendShortcut(uint32_t usage, BOOL shift) { DMSendShortcut(usage, shift); }
MSBD_INTERNAL void MSBD_DBG_DMSetAudioVolumeAndNotify(NSString *bid, float value, BOOL commit) { DMSetAudioVolumeAndNotify(bid, value, commit); }
MSBD_INTERNAL void MSBD_DBG_DMSetFitEnabled(BOOL on) { DMSetFitEnabled(on); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSetSceneFrame(id scene, CGRect frame) { return DMSetSceneFrame(scene, frame); }
MSBD_INTERNAL void MSBD_DBG_DMSetStageIntent(UIView *stage, CGRect frame) { DMSetStageIntent(stage, frame); }
MSBD_INTERNAL void MSBD_DBG_DMSetWindowedLaunch(BOOL on) { DMSetWindowedLaunch(on); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSettingsForeground(id settings) { return DMSettingsForeground(settings); }
MSBD_INTERNAL id MSBD_DBG_DMShared(const char *className, SEL sharedSelector) { return DMShared(className, sharedSelector); }
MSBD_INTERNAL NSString * MSBD_DBG_DMShortSceneID(id scene) { return DMShortSceneID(scene); }
MSBD_INTERNAL void MSBD_DBG_DMShowAbout(UIView *host) { DMShowAbout(host); }
MSBD_INTERNAL void MSBD_DBG_DMShowResizeHandlesInfo(void) { DMShowResizeHandlesInfo(); }
MSBD_INTERNAL void MSBD_DBG_DMSleep(void) { DMSleep(); }
MSBD_INTERNAL CGRect MSBD_DBG_DMSlotFrame(NSString *bundleID) { return DMSlotFrame(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMSnapInvalidate(void) { DMSnapInvalidate(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSnapOff(void) { return DMSnapOff(); }
MSBD_INTERNAL CGRect MSBD_DBG_DMSnapWindowOf(UIView *st) { return DMSnapWindowOf(st); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSpotlightShown(void) { return DMSpotlightShown(); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMSpringBoardDockHeight(void) { return DMSpringBoardDockHeight(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMStageBundle(UIView *stage) { return DMStageBundle(stage); }
MSBD_INTERNAL UIView * MSBD_DBG_DMStageForBundle(NSString *bundleID) { return DMStageForBundle(bundleID); }
MSBD_INTERNAL UIView * MSBD_DBG_DMStageInnerView(UIView *stage) { return DMStageInnerView(stage); }
MSBD_INTERNAL void MSBD_DBG_DMStageLightAction(UIView *stage, NSInteger which) { DMStageLightAction(stage, which); }
MSBD_INTERNAL BOOL MSBD_DBG_DMStageMinimized(UIView *stage) { return DMStageMinimized(stage); }
MSBD_INTERNAL id MSBD_DBG_DMStageScene(UIView *stage, NSString *bundle) { return DMStageScene(stage, bundle); }
MSBD_INTERNAL BOOL MSBD_DBG_DMStageStillZooming(UIView *stage) { return DMStageStillZooming(stage); }
MSBD_INTERNAL id MSBD_DBG_DMStageValue(UIView *stage, NSArray<NSString *> *keys) { return DMStageValue(stage, keys); }
MSBD_INTERNAL UIWindow * MSBD_DBG_DMStatusBarWindow(void) { return DMStatusBarWindow(); }
MSBD_INTERNAL NSString * MSBD_DBG_DMStickyAXDumpValue(UIView *v) { return DMStickyAXDumpValue(v); }
MSBD_INTERNAL BOOL MSBD_DBG_DMSurfaceWindowForApp(NSString *bundleID) { return DMSurfaceWindowForApp(bundleID); }
MSBD_INTERNAL void MSBD_DBG_DMSwapHalfWithQuarter(void) { DMSwapHalfWithQuarter(); }
MSBD_INTERNAL void MSBD_DBG_DMSwapWindows(BOOL horizontal) { DMSwapWindows(horizontal); }
MSBD_INTERNAL NSSet<NSString *> * MSBD_DBG_DMSwitcherBundleIDs(id sw) { return DMSwitcherBundleIDs(sw); }
MSBD_INTERNAL id MSBD_DBG_DMSwitcherController(void) { return DMSwitcherController(); }
MSBD_INTERNAL id MSBD_DBG_DMSwitcherDefaults(void) { return DMSwitcherDefaults(); }
MSBD_INTERNAL void MSBD_DBG_DMSymbolize(unsigned long long a) { DMSymbolize(a); }
MSBD_INTERNAL void MSBD_DBG_DMSysTouch(CGPoint screenPoint, DMTouchPhase phase) { DMSysTouch(screenPoint, phase); }
MSBD_INTERNAL void MSBD_DBG_DMSysTouchN(const CGPoint *points, int count, DMTouchPhase phase) { DMSysTouchN(points, count, phase); }
MSBD_INTERNAL void MSBD_DBG_DMSysTouchSecondUp(CGPoint p) { DMSysTouchSecondUp(p); }
MSBD_INTERNAL BOOL MSBD_DBG_DMTNIsTest(id r) { return DMTNIsTest(r); }
MSBD_INTERNAL NSArray * MSBD_DBG_DMTNRequests(void) { return DMTNRequests(); }
MSBD_INTERNAL CGFloat MSBD_DBG_DMTNReveal(DMTNRow *row) { return DMTNReveal(row); }
MSBD_INTERNAL void MSBD_DBG_DMTNRowSettle(DMTNRow *row, CGFloat to) { DMTNRowSettle(row, to); }
MSBD_INTERNAL void MSBD_DBG_DMTNSwipeAway(DMTNRow *row, CGFloat dir, CGFloat velocity, NSString *why) { DMTNSwipeAway(row, dir, velocity, why); }
MSBD_INTERNAL void MSBD_DBG_DMTNTestInfo(void) { DMTNTestInfo(); }
MSBD_INTERNAL void MSBD_DBG_DMTNTestPost(int n, unsigned long long dest, long long persistence) { DMTNTestPost(n, dest, persistence); }
MSBD_INTERNAL void MSBD_DBG_DMTNTestProbe(void) { DMTNTestProbe(); }
MSBD_INTERNAL void MSBD_DBG_DMTNTestSource(void) { DMTNTestSource(); }
MSBD_INTERNAL void MSBD_DBG_DMTNTestWithdraw(void) { DMTNTestWithdraw(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMTextWindowOpen(NSString *path, dispatch_block_t otherwise) { return DMTextWindowOpen(path, otherwise); }
MSBD_INTERNAL CGRect MSBD_DBG_DMTitleRectOnScreen(UIView *view, CGRect rect) { return DMTitleRectOnScreen(view, rect); }
MSBD_INTERNAL void MSBD_DBG_DMToggleTodayViewFrom(UIButton *clockBtn) { DMToggleTodayViewFrom(clockBtn); }
MSBD_INTERNAL void MSBD_DBG_DMToggleWindowsForward(void) { DMToggleWindowsForward(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMTopStage(void) { return DMTopStage(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMTopWindow(void) { return DMTopWindow(); }
MSBD_INTERNAL UIView * MSBD_DBG_DMTrailingContainer(UIView *fg) { return DMTrailingContainer(fg); }
MSBD_INTERNAL BOOL MSBD_DBG_DMTryUnlock(id mgr, int mode, int n) { return DMTryUnlock(mgr, mode, n); }
MSBD_INTERNAL CGRect MSBD_DBG_DMUsableArea(void) { return DMUsableArea(); }
MSBD_INTERNAL NSArray<UIView *> * MSBD_DBG_DMVisibleCopies(void) { return DMVisibleCopies(); }
MSBD_INTERNAL void MSBD_DBG_DMWakeAllStages(NSString *why) { DMWakeAllStages(why); }
MSBD_INTERNAL void MSBD_DBG_DMWatchBrightness(double seconds) { DMWatchBrightness(seconds); }
MSBD_INTERNAL void MSBD_DBG_DMWatchFrameGaps(double seconds) { DMWatchFrameGaps(seconds); }
MSBD_INTERNAL void MSBD_DBG_DMWatchWhite(double seconds) { DMWatchWhite(seconds); }
MSBD_INTERNAL void MSBD_DBG_DMWhiteHuntAll(NSString *tag) { DMWhiteHuntAll(tag); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWiFiTrigger(NSString *cmd) { return DMWiFiTrigger(cmd); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWinCardTrigger(NSString *cmd) { return DMWinCardTrigger(cmd); }
MSBD_INTERNAL void MSBD_DBG_DMWindowAPITestCall(NSString *what) { DMWindowAPITestCall(what); }
MSBD_INTERNAL CGRect MSBD_DBG_DMWindowFrameForApp(CGRect f, long o) { return DMWindowFrameForApp(f, o); }
MSBD_INTERNAL CGRect MSBD_DBG_DMWindowFrameOnScreen(CGRect f, long o) { return DMWindowFrameOnScreen(f, o); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowFrameTurns(id scene, CGRect f, long o) { return DMWindowFrameTurns(scene, f, o); }
MSBD_INTERNAL void MSBD_DBG_DMWindowKeysDebug(NSString *cmd) { DMWindowKeysDebug(cmd); }
MSBD_INTERNAL UIWindow * MSBD_DBG_DMWindowLayer(void) { return DMWindowLayer(); }
MSBD_INTERNAL void MSBD_DBG_DMWindowLayout(NSString *name) { DMWindowLayout(name); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowMinimized(UIView *window) { return DMWindowMinimized(window); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowedLaunch(NSString *bundleID) { return DMWindowedLaunch(bundleID); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowedLaunchOn(void) { return DMWindowedLaunchOn(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowsInFront(void) { return DMWindowsInFront(); }
MSBD_INTERNAL BOOL MSBD_DBG_DMWindowsOwnStatusBar(void) { return DMWindowsOwnStatusBar(); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMZetsuAllWindows(void) { return DMZetsuAllWindows(); }
MSBD_INTERNAL void MSBD_DBG_DMZetsuClose(UIWindow *w) { DMZetsuClose(w); }
MSBD_INTERNAL id MSBD_DBG_DMZetsuController(UIWindow *w) { return DMZetsuController(w); }
MSBD_INTERNAL NSString * MSBD_DBG_DMZetsuDescribe(UIWindow *w) { return DMZetsuDescribe(w); }
MSBD_INTERNAL BOOL MSBD_DBG_DMZetsuInstalled(void) { return DMZetsuInstalled(); }
MSBD_INTERNAL void MSBD_DBG_DMZetsuKeyboardOut(NSString *why) { DMZetsuKeyboardOut(why); }
MSBD_INTERNAL void MSBD_DBG_DMZetsuLaunch(NSString *bundleID) { DMZetsuLaunch(bundleID); }
MSBD_INTERNAL NSString * MSBD_DBG_DMZetsuWindowBundle(UIWindow *w) { return DMZetsuWindowBundle(w); }
MSBD_INTERNAL UIWindow * MSBD_DBG_DMZetsuWindowFor(NSString *bundleID) { return DMZetsuWindowFor(bundleID); }
MSBD_INTERNAL NSArray<UIWindow *> * MSBD_DBG_DMZetsuWindows(void) { return DMZetsuWindows(); }
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gA5FrameLink(void) { return &gA5FrameLink; }
MSBD_INTERNAL int *MSBD_DBGV_gA5PrefsState(void) { return &gA5PrefsState; }
MSBD_INTERNAL NSHashTable<UIView *> * __strong *MSBD_DBGV_gA5StageCache(void) { return &gA5StageCache; }
MSBD_INTERNAL char *MSBD_DBGV_gAMButtonKeys(void) { return gAMButtonKeys; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary *> * __strong *MSBD_DBGV_gAMSnap(void) { return &gAMSnap; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gAerialMinimizeTakesTransform(void) { return &gAerialMinimizeTakesTransform; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gAerialSelMap(void) { return &gAerialSelMap; }
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gAllBarCopies(void) { return &gAllBarCopies; }
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gBalanceLink(void) { return &gBalanceLink; }
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gBarOverHidingApp(void) { return &gBarOverHidingApp; }
MSBD_INTERNAL int *MSBD_DBGV_gCCAutoAddUntold(void) { return &gCCAutoAddUntold; }
MSBD_INTERNAL DMCCRecorder * __strong *MSBD_DBGV_gCCRecorder(void) { return &gCCRecorder; }
MSBD_INTERNAL CGFloat *MSBD_DBGV_gCCScale(void) { return &gCCScale; }
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gCopies(void) { return &gCopies; }
MSBD_INTERNAL NSMutableDictionary<NSString *, dispatch_block_t> * __strong *MSBD_DBGV_gCtxWaiting(void) { return &gCtxWaiting; }
MSBD_INTERNAL int *MSBD_DBGV_gDMBannerChosen(void) { return &gDMBannerChosen; }
MSBD_INTERNAL uint64_t *MSBD_DBGV_gDMBannerPublished(void) { return &gDMBannerPublished; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMBarForceLockedOnce(void) { return &gDMBarForceLockedOnce; }
MSBD_INTERNAL int *MSBD_DBGV_gDMCCStyleChosen(void) { return &gDMCCStyleChosen; }
MSBD_INTERNAL uint64_t *MSBD_DBGV_gDMCCStylePublished(void) { return &gDMCCStylePublished; }
MSBD_INTERNAL NSHashTable<NSTimer *> * __strong *MSBD_DBGV_gDMGatedTimers(void) { return &gDMGatedTimers; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMIdleWindowFront(void) { return &gDMIdleWindowFront; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMIdleWindowHooked(void) { return &gDMIdleWindowHooked; }
MSBD_INTERNAL MSBDInUseState *MSBD_DBGV_gDMInUse(void) { return &gDMInUse; }
MSBD_INTERNAL _Atomic int *MSBD_DBGV_gDMMenuScrollTurn(void) { return &gDMMenuScrollTurn; }
MSBD_INTERNAL _Atomic int *MSBD_DBGV_gDMNativeScrollTurn(void) { return &gDMNativeScrollTurn; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMRefitTopAgain(void) { return &gDMRefitTopAgain; }
MSBD_INTERNAL long long *MSBD_DBGV_gDMSMDisplayHomeMode(void) { return &gDMSMDisplayHomeMode; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMScreenOff(void) { return &gDMScreenOff; }
MSBD_INTERNAL IMP *MSBD_DBGV_gDMScrollTurnOwnOverridden(void) { return &gDMScrollTurnOwnOverridden; }
MSBD_INTERNAL IMP *MSBD_DBGV_gDMScrollTurnOwnWindowOrient(void) { return &gDMScrollTurnOwnWindowOrient; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMScrollTurnTestOff(void) { return &gDMScrollTurnTestOff; }
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapHits(void) { return &gDMSnapHits; }
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapMisses(void) { return &gDMSnapMisses; }
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapWinHits(void) { return &gDMSnapWinHits; }
MSBD_INTERNAL int *MSBD_DBGV_gDMSnapWinMisses(void) { return &gDMSnapWinMisses; }
MSBD_INTERNAL uint32_t *MSBD_DBGV_gDMSysTouchExtraMask(void) { return &gDMSysTouchExtraMask; }
MSBD_INTERNAL uint32_t *MSBD_DBGV_gDMSysTouchIdentity(void) { return &gDMSysTouchIdentity; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gDMSysTouchNativeZero(void) { return &gDMSysTouchNativeZero; }
MSBD_INTERNAL int *MSBD_DBGV_gDMTouchWatchArm(void) { return &gDMTouchWatchArm; }
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gDMTouchWatchWhy(void) { return &gDMTouchWatchWhy; }
MSBD_INTERNAL int *MSBD_DBGV_gDebugStyle(void) { return &gDebugStyle; }
MSBD_INTERNAL NSHashTable<UIView *> * __strong *MSBD_DBGV_gDotsViews(void) { return &gDotsViews; }
MSBD_INTERNAL NSMutableSet<DMDrawnWatch *> * __strong *MSBD_DBGV_gDrawnWatches(void) { return &gDrawnWatches; }
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gEngineWarningWindow(void) { return &gEngineWarningWindow; }
MSBD_INTERNAL NSMutableArray<UIWindow *> * __strong *MSBD_DBGV_gExtMenuWindows(void) { return &gExtMenuWindows; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gExtNoticeForce(void) { return &gExtNoticeForce; }
MSBD_INTERNAL NSMutableArray<NSString *> * __strong *MSBD_DBGV_gFitGroup(void) { return &gFitGroup; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gFitSlots(void) { return &gFitSlots; }
MSBD_INTERNAL id MSBD_DBGV_gKBArbiter_get(void) { return gKBArbiter; }
MSBD_INTERNAL NSMutableDictionary<NSString *, id> * __strong *MSBD_DBGV_gKBBehind(void) { return &gKBBehind; }
MSBD_INTERNAL os_unfair_lock *MSBD_DBGV_gKBGateLock(void) { return &gKBGateLock; }
MSBD_INTERNAL NSMutableSet<NSString *> * __strong *MSBD_DBGV_gKBHeldBack(void) { return &gKBHeldBack; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gKbLogAgain(void) { return &gKbLogAgain; }
MSBD_INTERNAL NSHashTable<DMLightGroup *> * __strong *MSBD_DBGV_gLightGroups(void) { return &gLightGroups; }
MSBD_INTERNAL CFTimeInterval *MSBD_DBGV_gLockingUntil(void) { return &gLockingUntil; }
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gMSBDZetsuHosts(void) { return &gMSBDZetsuHosts; }
MSBD_INTERNAL int *MSBD_DBGV_gMenuCheckFail(void) { return &gMenuCheckFail; }
MSBD_INTERNAL int *MSBD_DBGV_gMenuCheckPass(void) { return &gMenuCheckPass; }
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gMenuKeysApp(void) { return &gMenuKeysApp; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gMenuKeysInApp(void) { return &gMenuKeysInApp; }
MSBD_INTERNAL NSTimer * __strong *MSBD_DBGV_gMenuKeysRenew(void) { return &gMenuKeysRenew; }
MSBD_INTERNAL long *MSBD_DBGV_gMenuRotatorBuiltForOrientation(void) { return &gMenuRotatorBuiltForOrientation; }
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gMenuWindow(void) { return &gMenuWindow; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gNativeAway(void) { return &gNativeAway; }
MSBD_INTERNAL id __strong *MSBD_DBGV_gNativeFocusLock(void) { return &gNativeFocusLock; }
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gNativeLayer(void) { return &gNativeLayer; }
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> * __strong *MSBD_DBGV_gNativeWindows(void) { return &gNativeWindows; }
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gOverlay(void) { return &gOverlay; }
MSBD_INTERNAL CGRect *MSBD_DBGV_gOwnKeyboardFrame(void) { return &gOwnKeyboardFrame; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gPretendNoHardwareKeyboard(void) { return &gPretendNoHardwareKeyboard; }
MSBD_INTERNAL id __strong *MSBD_DBGV_gRingerControl(void) { return &gRingerControl; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gRingerMuted(void) { return &gRingerMuted; }
MSBD_INTERNAL CGPoint *MSBD_DBGV_gSBFakePointer(void) { return &gSBFakePointer; }
MSBD_INTERNAL NSMutableArray<NSArray *> * __strong *MSBD_DBGV_gSMAfterGesture(void) { return &gSMAfterGesture; }
MSBD_INTERNAL UIWindow * __strong *MSBD_DBGV_gSMConsentWindow(void) { return &gSMConsentWindow; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gSMEngineNoticeForce(void) { return &gSMEngineNoticeForce; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gSMGestureHooked(void) { return &gSMGestureHooked; }
MSBD_INTERNAL NSHashTable * __strong *MSBD_DBGV_gSMGestureTxs(void) { return &gSMGestureTxs; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSDictionary<NSString *, NSValue *> *> * __strong *MSBD_DBGV_gSMTurnFrames(void) { return &gSMTurnFrames; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSString *> * __strong *MSBD_DBGV_gSMTurnLayout(void) { return &gSMTurnLayout; }
MSBD_INTERNAL NSMutableDictionary<NSString *, DMWeakScene *> * __strong *MSBD_DBGV_gSceneByID(void) { return &gSceneByID; }
MSBD_INTERNAL int *MSBD_DBGV_gSceneCreateLogs(void) { return &gSceneCreateLogs; }
MSBD_INTERNAL int *MSBD_DBGV_gSceneStackLogs(void) { return &gSceneStackLogs; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gShowMuteIcon(void) { return &gShowMuteIcon; }
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gStageCover(void) { return &gStageCover; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gStageFrameBypass(void) { return &gStageFrameBypass; }
MSBD_INTERNAL CADisplayLink * __strong *MSBD_DBGV_gStartupLink(void) { return &gStartupLink; }
MSBD_INTERNAL int *MSBD_DBGV_gSwitcherStackLogs(void) { return &gSwitcherStackLogs; }
MSBD_INTERNAL uint64_t *MSBD_DBGV_gSysTouchSenderOverride(void) { return &gSysTouchSenderOverride; }
MSBD_INTERNAL UIView * __strong *MSBD_DBGV_gTNBox(void) { return &gTNBox; }
MSBD_INTERNAL UIView * MSBD_DBGV_gTNPanel_get(void) { return gTNPanel; }
MSBD_INTERNAL NSMutableDictionary<NSString *, DMTNRow *> * __strong *MSBD_DBGV_gTNRows(void) { return &gTNRows; }
MSBD_INTERNAL UIStackView * MSBD_DBGV_gTNStack_get(void) { return gTNStack; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gTNTestLong(void) { return &gTNTestLong; }
MSBD_INTERNAL UIScrollView * MSBD_DBGV_gTodayList_get(void) { return gTodayList; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gTodayNotifications(void) { return &gTodayNotifications; }
MSBD_INTERNAL UIView * MSBD_DBGV_gTodayPanel_get(void) { return gTodayPanel; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gTodayProbeOn(void) { return &gTodayProbeOn; }
MSBD_INTERNAL UIViewController * __strong *MSBD_DBGV_gTodayVC(void) { return &gTodayVC; }
MSBD_INTERNAL NSString * __strong *MSBD_DBGV_gVPNFakeProvider(void) { return &gVPNFakeProvider; }
MSBD_INTERNAL BOOL *MSBD_DBGV_gWindowsPinnedForward(void) { return &gWindowsPinnedForward; }
MSBD_INTERNAL NSMutableDictionary<NSString *, DMZetsuClosedWindow *> * __strong *MSBD_DBGV_gZetsuClosed(void) { return &gZetsuClosed; }
MSBD_INTERNAL NSMutableDictionary<NSString *, NSValue *> * __strong *MSBD_DBGV_gZetsuFlexFrames(void) { return &gZetsuFlexFrames; }
MSBD_INTERNAL NSMutableArray<NSString *> * __strong *MSBD_DBGV_gZetsuOrder(void) { return &gZetsuOrder; }
MSBD_INTERNAL const void * *MSBD_DBGV_kA5ChromeKey(void) { return &kA5ChromeKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kA5GripBLKey(void) { return &kA5GripBLKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kA5GripBRKey(void) { return &kA5GripBRKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kAMShownKey(void) { return &kAMShownKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kAirPodsButtonKey(void) { return &kAirPodsButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kAppButtonKey(void) { return &kAppButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kAppLabelKey(void) { return &kAppLabelKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kAudioButtonKey(void) { return &kAudioButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kBarLaidOutLockedKey(void) { return &kBarLaidOutLockedKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kBattButtonKey(void) { return &kBattButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kButtonKey(void) { return &kButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kCCButtonKey(void) { return &kCCButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kClockButtonKey(void) { return &kClockButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kClockSuppressedKey(void) { return &kClockSuppressedKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kDateProxyKey(void) { return &kDateProxyKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kDispButtonKey(void) { return &kDispButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kEditButtonKey(void) { return &kEditButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kFileButtonKey(void) { return &kFileButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kFitSizeKey(void) { return &kFitSizeKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kGoButtonKey(void) { return &kGoButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kHoldGaveUpKey(void) { return &kHoldGaveUpKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kHoldKey(void) { return &kHoldKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kLightsKey(void) { return &kLightsKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kLogoKey(void) { return &kLogoKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kMSWAwayKey(void) { return &kMSWAwayKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kMuteIconKey(void) { return &kMuteIconKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kNoClockLayoutKey(void) { return &kNoClockLayoutKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kSMBarKey(void) { return &kSMBarKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kSSHButtonKey(void) { return &kSSHButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kSpotButtonKey(void) { return &kSpotButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageByOrientKey(void) { return &kStageByOrientKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageClosingKey(void) { return &kStageClosingKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageGripBLKey(void) { return &kStageGripBLKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageGripBRKey(void) { return &kStageGripBRKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageLayoutNameKey(void) { return &kStageLayoutNameKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageLightsKey(void) { return &kStageLightsKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kStageSceneKey(void) { return &kStageSceneKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kTrailShiftKey(void) { return &kTrailShiftKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kVPNButtonKey(void) { return &kVPNButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kViewButtonKey(void) { return &kViewButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kWiFiButtonKey(void) { return &kWiFiButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kWinButtonKey(void) { return &kWinButtonKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuGripLKey(void) { return &kZetsuGripLKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuGripRKey(void) { return &kZetsuGripRKey; }
MSBD_INTERNAL const void * *MSBD_DBGV_kZetsuLightsKey(void) { return &kZetsuLightsKey; }
MSBD_INTERNAL void *MSBD_DBGV_o_DMScrollDeltaToFixed(void) { return (void *)o_DMScrollDeltaToFixed; }
MSBD_INTERNAL void *MSBD_DBGV_o_ZGAddBlock(void) { return (void *)o_ZGAddBlock; }
#endif // DEBUG
