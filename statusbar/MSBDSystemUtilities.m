// FEATURE: system-utils
// MSBDSystemUtilities.m -- Activity Monitor, App Library & Dock Icon, Memory Monitor, and Spotlight Integration (Wave 1 Batch A, M14).
// Extracted from ProcList.h, ActMonColumns.h (moved to common/ActMonColumns.h), ActivityMonitor.h, MemoryMenu.h,
// AppLibraryApps.h, ActMonDock.h, ActMonProbe.h (#if DEBUG), SpotlightBridge.h, and SpotlightFiles.x.
// Linked into MacStatusBarCore.dylib via statusbar/Makefile; initialized from StatusBar.x's single central %ctor.

#import "MSBDSystemUtilities.h"
#import <CoreSpotlight/CoreSpotlight.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <dirent.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <mach/mach_time.h>
#include <notify.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <time.h>
#include <unistd.h>

#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif

extern int proc_pid_rusage(int pid, int flavor, rusage_info_t *buffer);

// DMLog / DMTestFlag: MSBDCoreInternal.h's, as StatusBar.x (debug: the debug log and the /tmp test flags; release: never evaluated / 0)

#include "../common/GuidedAccess.h"
#include "../common/PixelGrid.h"
#include "../common/Composing.h"   // (an input method's own keys)
#include "../common/CommandKey.h"   // (which key a Command letter means in the layout in use, 770)
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/SystemStats.h"
#include "../common/CCModuleList.h"
#include "../common/QuitPurge.h"
#include "../common/ProcSample.h"
#include "../common/HiddenApps.h"   // (D54: the hidden apps, one rule)
#include "../common/ActMonText.h"
#include "../common/ActMonColumns.h"
#include "../common/MemoryMonitorModel.h"
#include "../common/AlertQueue.h"
#include "../common/SettingsRoot.h"
#include "../common/ActMonDock.h"
#define MSBD_ICONTHEME_STATE_OWNER 1   // (87: this unit holds MacStatusBarCore's one copy of IconTheme.h's probe results)
#include "../common/IconTheme.h"
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
#include "../common/AdvDiag.h"          // (1.8.9.7 Advanced Diagnostics: the hold switch, the diag lease, the cache file)
#include "../common/SpotlightGuard.h"   // (1.9.5: which ends of the Spotlight app switch our additions there off, and the line in Settings)
#include "../common/TweakCostWalk.h"    // (1.8.9.7 Advanced Diagnostics: our images' memory in this process, TweakCostRule.h)

#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif

// ---- Thin local aliases to MSBDCoreInternal.h / MSBDSystemUtilities.h bridge functions ----
enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu };   // (DMEngine in the other modules)
#define DMCmdTabSelectedItem MSBDCoreCmdTabSelectedItem
#if DEBUG   // (as StatusBar.x: the /tmp/msb-ctorskip bisect switch exists in debug builds only) (87)
#define DMCtorSkip MSBDCtorSkip
#else
#define DMCtorSkip(step) 0
#endif
#define DMCall MSBDCall
#define DMSBManager MSBDSBManager
#define DMFrontApp MSBDFrontApp
#define DMStageForBundle MSBDStageForBundle
MSBD_INTERNAL int MSBDWindowAppPlacement(NSString *bundle);   // (MSBDWindowState.x: 2 = it has windows and none is on screen)
#define DMOpenApp MSBDOpenApp
#define DMOpenStatusBarSettings MSBDOpenStatusBarSettings
#define DMGateTimer MSBDCoreGateTimer
#define DMStockBarSwitch MSBDCoreStockBarSwitch
#define DMLockUp MSBDCoreLockUp
#define DMLock MSBDCoreLockScreen
#define DMBarCopyHeight MSBDCoreBarCopyHeight
#define DMBarRTL MSBDCoreBarRTL
#define DMBarRect MSBDCoreBarRect
#define DMButtonPointerEffects MSBDCoreButtonPointerEffects
#define DMMenuSize MSBDCoreMenuSize
#define DMMenuTextPt MSBDCoreMenuTextPt
#define DMRowsHostLocked MSBDCoreRowsHostLocked
#define DMTitleTapWithMenuOpen MSBDCoreTitleTapWithMenuOpen
#define DMCloseThen MSBDCoreCloseThen
#define DMCloseOverlay MSBDCoreCloseOverlay
#define DMPresentMenu MSBDCorePresentMenu
#define DMCreateMenuWindow MSBDCoreCreateMenuWindow
#define DMMenuHost MSBDCoreMenuHost
#define DMShowConfirm MSBDCoreShowConfirm
#define DMShowForceQuitList MSBDCoreShowForceQuitList
#define DMAllWindows MSBDCoreAllWindows
#define DMActiveApp MSBDCoreActiveApp
#define DMForceQuitTargetApp MSBDCoreForceQuitTargetApp
#define DMUserRunningApps MSBDCoreUserRunningApps
#define DMLiveRunningBundleIDs MSBDCoreLiveRunningBundleIDs
#define DMAppPid MSBDCoreAppPid
#define DMAppEndingPid MSBDWin_DMAppEndingPid
#define DMAppIsEnding MSBDWin_DMAppIsEnding
#define DMAppEndOver MSBDWin_DMAppEndOver
#define DMPrewarmQuitClear MSBDWin_DMPrewarmQuitClear
#define DMPidForApp MSBDCorePidForApp
#define DMForceQuitBundle MSBDCoreForceQuitBundle
#define DMForceQuit(app) MSBDCoreForceQuitBundle([(app) bundleIdentifier])
#define DMQuitPurgeFromCmdTab MSBDCoreQuitPurgeFromCmdTab
#define DMFullScreenAppInFront MSBDCoreFullScreenAppInFront
#define DMMinimize MSBDCoreMinimize
#define DMMinimizeAllWindowsOn MSBDCoreMinimizeAllWindowsOn
#define DMSurfaceWindowForApp MSBDCoreSurfaceWindowForApp
#define DMSpotlightShown MSBDCoreSpotlightShown
#define DMSwitcherVisible MSBDCoreSwitcherVisible
#define DMLibraryVisible MSBDCoreLibraryVisible
#define DMLibraryShowCall MSBDCoreLibraryShowCall
#define DMActiveEngine MSBDCoreActiveEngine
#define DMAerialStagesAll MSBDCoreAerialStagesAll
#define DMStageBundle MSBDCoreStageBundle
#define DMStageMinimized MSBDCoreStageMinimized
#define DMZetsuAllWindows MSBDCoreZetsuAllWindows
#define DMZetsuWindowBundle MSBDCoreZetsuWindowBundle
#define DMSMEngine MSBDCoreSMEngine
#define DMSMWorkspaceBusy MSBDCoreSMWorkspaceBusy
#define DMSMWindowKeys MSBDCoreSMWindowKeys
#define DMSMMinimizedSet MSBDCoreSMMinimizedSet
#define DMSMBringToFront MSBDCoreSMBringToFront
#define DMSMKeyBundle MSBDCoreSMKeyBundle
#define DMSMKeyIsApp MSBDCoreSMKeyIsApp
#define DMNativeActiveApp MSBDCoreNativeActiveApp
#define DMNativeStepBack MSBDCoreNativeStepBack
#define DMNativeWindowKeys MSBDCoreNativeWindowKeys
#define DMFinderHiddenApps MSBDCoreFinderHiddenApps
#define DMFinderOnMyIPad MSBDCoreFinderOnMyIPad
#define DMFinderOpen MSBDCoreFinderOpen
#define DMFinderNorm MSBDCoreFinderNorm
#define DMFinderAppFoldersScan MSBDCoreFinderAppFoldersScan
#define DMMSWBareTypes MSBDCoreMSWBareTypes
#define DMMSWHasMethod MSBDCoreMSWHasMethod
#define DMMSWAppName MSBDCoreMSWAppName
#define DMMSWForMain MSBDCoreMSWForMain
#define DMMSWMulti MSBDCoreMSWMulti
#define DMMSWCurId MSBDCoreMSWCurId
#define DMMSWDeskName MSBDCoreMSWDeskName
#define DMMSWSwitchTo MSBDCoreMSWSwitchTo
#define DMMSWElsewhereIndex MSBDCoreMSWElsewhereIndex
#define DMMSWSMDeskWindows MSBDCoreMSWSMDeskWindows
#define DMMSWSMRecordOf MSBDCoreMSWSMRecordOf

// ==== ProcList (merged from statusbar/ProcList.h) ====
// ProcList.h -- the process snapshot our Activity Monitor window (ActivityMonitor.h) shows, included into StatusBar.x before it. Plain reads, the
// same ones the RAM & CPU tile and the start-up CPU sampler already make (sysctl KERN_PROC_ALL, proc_pid_rusage, proc_pidinfo, proc_pidpath): one
// DMProcInfo per process with its pid, parent, user, name, and the figures when they can be read as the user SpringBoard runs as. %CPU is not stored
// here; the window keeps the previous snapshot and works it out with common/ProcSample.h, as macOS's Activity Monitor does between two refreshes.
// libproc pieces the iOS SDK leaves out (declared by hand, like proc_pid_rusage near the top of StatusBar.x; identical externs are harmless).
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);
extern int proc_pidinfo(int pid, int flavor, uint64_t arg, void *buffer, int buffersize);
#define MSBD_PROC_PIDTASKINFO 4
struct MSBDProcTaskInfo {
    uint64_t pti_virtual_size, pti_resident_size, pti_total_user, pti_total_system, pti_threads_user, pti_threads_system;
    int32_t pti_policy, pti_faults, pti_pageins, pti_cow_faults, pti_messages_sent, pti_messages_received,
            pti_syscalls_mach, pti_syscalls_unix, pti_csw, pti_threadnum, pti_numrunning, pti_priority;
};

#ifndef P_TRACED
#define P_TRACED 0x00000800
#endif

@interface DMProcInfo : NSObject
@property (nonatomic) int pid, ppid, uid;
@property (nonatomic, copy) NSString *name;          // the executable's last path component (or the short comm name); never nil: "(<pid>)" without one
@property (nonatomic) uint64_t cpuNs;                // cumulative CPU time (user + system), nanoseconds; 0 when not readable
@property (nonatomic) uint64_t footprint, resident, disk;   // bytes; 0 when not readable
@property (nonatomic) int threads;                   // -1 when not readable
@property (nonatomic) BOOL haveStats;                // the figures above were read (else the process shows by name only, "–")
@property (nonatomic) BOOL isTraced;                 // P_TRACED set in kp_proc.p_flag (debugger attached)
@property (nonatomic) BOOL ofHiddenApp;              // it runs from the bundle of an app hidden with Face ID: no list shows it (D54, common/HiddenApps.h)
@property (nonatomic) double cpuPercent;             // filled by the window from two snapshots; -1 until then
@end
@implementation DMProcInfo
- (NSString *)name { return _name.length ? _name : [NSString stringWithFormat:@"(%d)", _pid]; }   // (the window's rows, sort and search take it as is)
@end

// A name from the bytes the kernel gives (a path's last component, or p_comm), read as UTF-8 that is never refused (common/ProcSample.h
// MSBDProcNameUTF8: a character p_comm's 16-byte cut split is left out, any other stray byte is U+FFFD). nil only when nothing is left.
static NSString *DMProcNameFrom(const char *bytes, size_t len) {
    char buf[3 * 1024 + 1];   // (len <= 1024 here: every byte broken = 3 bytes each)
    if (MSBDProcNameUTF8(bytes, len < 1024 ? len : 1024, buf, sizeof buf) == 0) return nil;
    return [NSString stringWithUTF8String:buf];
}

// One snapshot of every process. Figures are filled where the user SpringBoard runs as may read them; where it may not, haveStats is NO and the
// process still appears by name. Any thread (the window reads it on a queue of its own: ActivityMonitor.h); a 1-5 s timer's worth while the window
// is visible.
static NSArray<DMProcInfo *> *DMProcListSnapshot(void) {
    static mach_timebase_info_data_t tb; static dispatch_once_t once; dispatch_once(&once, ^{ mach_timebase_info(&tb); });   // (any thread: read once, whole)
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
    if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) return @[];
    struct kinfo_proc *procs = malloc(len);
    if (!procs || sysctl(mib, 4, procs, &len, NULL, 0) != 0) { free(procs); return @[]; }
    size_t n = len / sizeof(struct kinfo_proc);
    NSMutableArray<DMProcInfo *> *out = [NSMutableArray arrayWithCapacity:n];
    NSArray<NSString *> *hidden = MSBDSystemHiddenAppFolders();   // (none on iPadOS 15 to 17)
    for (size_t i = 0; i < n; i++) {
        int pid = procs[i].kp_proc.p_pid; if (pid <= 0) continue;
        DMProcInfo *e = [DMProcInfo new];
        e.pid = pid; e.ppid = procs[i].kp_eproc.e_ppid; e.uid = procs[i].kp_eproc.e_ucred.cr_uid;
        e.isTraced = (procs[i].kp_proc.p_flag & P_TRACED) != 0;
        e.threads = -1; e.cpuPercent = -1.0;
        char path[1024]; path[0] = 0;
        NSString *name = nil;
        if (proc_pidpath(pid, path, sizeof path) > 0) { const char *base = strrchr(path, '/'); base = base ? base + 1 : path; name = DMProcNameFrom(base, strlen(base)); }
        if (!name.length) name = DMProcNameFrom(procs[i].kp_proc.p_comm, strnlen(procs[i].kp_proc.p_comm, sizeof procs[i].kp_proc.p_comm));
        e.name = name;   // (nil: nothing readable at all -- the getter's "(<pid>)")
        if (hidden.count && path[0]) e.ofHiddenApp = MSBDPathInFolders(@(path), hidden);
        struct rusage_info_v2 ri; memset(&ri, 0, sizeof ri);
        if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ri) == 0) {
            e.haveStats = YES;
            e.cpuNs = MSBDMachTicksToNs(ri.ri_user_time + ri.ri_system_time, tb.numer, tb.denom);
            e.footprint = ri.ri_phys_footprint; e.resident = ri.ri_resident_size;
            e.disk = ri.ri_diskio_bytesread + ri.ri_diskio_byteswritten;
            struct MSBDProcTaskInfo ti; memset(&ti, 0, sizeof ti);
            if (proc_pidinfo(pid, MSBD_PROC_PIDTASKINFO, 0, &ti, sizeof ti) == (int)sizeof ti) e.threads = ti.pti_threadnum;
        }
        [out addObject:e];
    }
    free(procs);
    return out;
}

// ==== ActivityMonitor (merged from statusbar/ActivityMonitor.h) ====
// ActivityMonitor.h -- our Activity Monitor window (1.7.0), a native window (NativeWindow.h) like Finder's and TextEdit's, included into StatusBar.x
// after TextWindow.h. A Mac-style window: a unified toolbar with the five tabs (CPU, Memory, Energy, Disk, Network), a Quit and an Inspect button, a
// view filter and a search field; a sortable table of processes; a bottom summary with the device totals. One window (opening it again brings it
// forward). The figures come from ProcList.h (the same process-stats reads as the RAM & CPU tile) and common/SystemStats.h (the device totals), and
// %CPU is worked out between two refreshes with common/ProcSample.h, as on a Mac.
//  - This build fills the CPU, Memory and Disk columns for every process the window may read as the user SpringBoard runs as. Processes it cannot
//    read show by name with "–" (the rest arrives with the reader planned in the build plan). Energy and Network list by name for now.
//  - It samples every 2 s and only while the window is really on screen, like the Mac's 1-5 s refresh and like the RAM & CPU module; the reading is
//    done on a queue of its own, one at a time, and the window takes it on the main thread (dm_sample).

static void DMAMWindowChanged(void);   // (ActMonDock.h: Activity Monitor's running entry in the Dock follows its window, 1.7.7)
static void DMAMCmdTabNoteActive(void);   // (ActMonDock.h: its place in iPadOS's Command-Tab counts from its last use, 1.7.8)

typedef NS_ENUM(NSInteger, DMAMTab) { DMAMTabCPU = 0, DMAMTabMemory, DMAMTabEnergy, DMAMTabDisk, DMAMTabNetwork };
typedef NS_ENUM(NSInteger, DMAMFilter) { DMAMFilterAll = 0, DMAMFilterMine, DMAMFilterSystem };


@implementation DMActivityMonitorWindow {
    UIView *_toolbarBack, *_toolbar, *_headerBar, *_summaryBar;
    UISegmentedControl *_tabs;
    UIButton *_quit, *_inspect, *_filterButton;
    UISearchBar *_search;
    UITableView *_list;
    UILabel *_cols[5]; NSInteger _colCount;
    UILabel *_sumLeft, *_sumRight, *_note; UIView *_memTrack, *_memFill;
    NSArray<DMProcInfo *> *_all, *_rows;
    NSMutableDictionary<NSNumber *, NSNumber *> *_prevCpu;
    NSTimer *_timer;
    DMAMTab _tab; DMAMFilter _filter; NSString *_query;
    NSInteger _sortCol; BOOL _sortDesc;
    MSBDCPUTicks _ticks; BOOL _haveTicks; double _cpuLoad, _cpuUser, _cpuSystem; unsigned _cores;
    MSBDMemory _mem; BOOL _haveMem;
    DMProcInfo *_selected;
    BOOL _sampling, _secondSoon; uint64_t _lastWall, _lastCont;   // (a snapshot being read on its queue; the quick second reading due; the last one's time,
                                                                  //  also on the clock that runs while the iPad sleeps)
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithTitle:@"Activity Monitor" frame:frame])) return nil;
    self.appName = @"Activity Monitor";
    self.onActiveChanged = ^(DMNativeWindow *w, BOOL active) { if (active) DMAMCmdTabNoteActive(); };   // (Command-Tab's order: its last use, ActMonDock.h)
    self.titleBarHeight = 52.0; self.fullSizeContent = YES; self.showsTitle = NO;
    self.minSize = CGSizeMake(520, 320);
    _prevCpu = [NSMutableDictionary dictionary];
    _tab = DMAMTabCPU; _filter = DMAMFilterAll; _query = @""; _sortCol = 1; _sortDesc = YES;   // (CPU tab: sort by %CPU, descending)
    UIView *c = self.contentView;

    _toolbarBack = [UIView new]; _toolbarBack.backgroundColor = [UIColor systemBackgroundColor]; [c addSubview:_toolbarBack];
    _toolbar = [UIView new]; [self.titleBar addSubview:_toolbar];
    _tabs = [[UISegmentedControl alloc] initWithItems:@[@"CPU", @"Memory", @"Energy", @"Disk", @"Network"]];
    _tabs.selectedSegmentIndex = 0;
    [_tabs addTarget:self action:@selector(dm_tabChanged) forControlEvents:UIControlEventValueChanged];
    [_toolbar addSubview:_tabs];
    _quit = [UIButton buttonWithType:UIButtonTypeSystem];
    [_quit setImage:[UIImage systemImageNamed:@"xmark.octagon"] forState:UIControlStateNormal];
    [_quit addTarget:self action:@selector(dm_quitTapped) forControlEvents:UIControlEventTouchUpInside];
    _quit.enabled = NO;   // (wired in the Quit/Inspect step of the build plan; apps only, through our existing Force Quit)
    [_toolbar addSubview:_quit];
    _inspect = [UIButton buttonWithType:UIButtonTypeSystem];
    [_inspect setImage:[UIImage systemImageNamed:@"info.circle"] forState:UIControlStateNormal];
    [_inspect addTarget:self action:@selector(dm_inspectTapped) forControlEvents:UIControlEventTouchUpInside];
    _inspect.enabled = NO;
    [_toolbar addSubview:_inspect];
    _filterButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _filterButton.titleLabel.font = [UIFont systemFontOfSize:13.0];
    [_filterButton addTarget:self action:@selector(dm_filterTapped) forControlEvents:UIControlEventTouchUpInside];
    [_toolbar addSubview:_filterButton];
    _search = [UISearchBar new]; _search.searchBarStyle = UISearchBarStyleMinimal; _search.placeholder = @"Search"; _search.delegate = self;
    [_toolbar addSubview:_search];

    _headerBar = [UIView new]; _headerBar.backgroundColor = [UIColor secondarySystemBackgroundColor]; [c addSubview:_headerBar];
    for (int i = 0; i < 5; i++) {
        UILabel *l = [UILabel new]; l.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold]; l.textColor = [UIColor secondaryLabelColor];
        l.userInteractionEnabled = YES; l.tag = 500 + i;
        [l addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_headerTapped:)]];
        [_headerBar addSubview:l]; _cols[i] = l;
    }
    _list = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _list.dataSource = self; _list.delegate = self; _list.rowHeight = 28.0;
    _list.separatorInset = UIEdgeInsetsZero;
    if (@available(iOS 15.0, *)) _list.sectionHeaderTopPadding = 0;
    [c addSubview:_list];

    _summaryBar = [UIView new]; _summaryBar.backgroundColor = [UIColor secondarySystemBackgroundColor]; [c addSubview:_summaryBar];
    _sumLeft = [UILabel new]; _sumLeft.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightRegular]; _sumLeft.textColor = [UIColor labelColor]; [_summaryBar addSubview:_sumLeft];
    _sumRight = [UILabel new]; _sumRight.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightRegular]; _sumRight.textColor = [UIColor secondaryLabelColor]; _sumRight.textAlignment = NSTextAlignmentRight; [_summaryBar addSubview:_sumRight];
    _memTrack = [UIView new]; _memTrack.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.25]; _memTrack.layer.cornerRadius = 3.0; _memTrack.clipsToBounds = YES; [_summaryBar addSubview:_memTrack];
    _memFill = [UIView new]; _memFill.backgroundColor = [UIColor systemGreenColor]; [_memTrack addSubview:_memFill];
    _note = [UILabel new]; _note.font = [UIFont systemFontOfSize:10.5]; _note.textColor = [UIColor tertiaryLabelColor]; [_summaryBar addSubview:_note];

    [self dm_updateFilterTitle];
    [self dm_applyColumns];
    DM_FEATURE_MARK("activity-monitor");
    return self;
}

// ---- layout ----
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds; CGFloat tb = self.titleBarHeight, w = b.size.width;
    CGFloat lead = 80.0, cy = (tb - 30.0) / 2.0;   // (room for the traffic lights at the left of the unified toolbar)
    _toolbarBack.frame = CGRectMake(0, 0, w, tb);
    _toolbar.frame = CGRectMake(0, 0, w, tb);
    // right to left: Inspect, Quit, Search, Filter; the tabs fill what is left between the lights and the filter (so nothing overlaps)
    CGFloat rx = w - 10.0;
    _inspect.frame = CGRectMake(rx - 32, cy, 32, 30); rx -= 38;
    _quit.frame = CGRectMake(rx - 32, cy, 32, 30); rx -= 40;
    CGFloat searchW = MIN(180.0, MAX(110.0, w * 0.22));
    _search.frame = CGRectMake(rx - searchW, (tb - 34.0) / 2.0, searchW, 34.0); rx -= searchW + 8;
    [_filterButton sizeToFit];
    CGFloat fw = MIN(150.0, _filterButton.bounds.size.width + 10);
    BOOL showFilter = (rx - fw - 10 - lead) >= 200.0;   // (too narrow: hide the filter button, the tabs keep the room)
    _filterButton.hidden = !showFilter;
    if (showFilter) { _filterButton.frame = CGRectMake(rx - fw, cy, fw, 30.0); rx -= fw + 10; }
    CGFloat tabsW = MIN(360.0, MAX(200.0, rx - lead));
    _tabs.frame = CGRectMake(lead, cy, tabsW, 30.0);

    // content sits BELOW the unified toolbar (fullSizeContent: the content view reaches up under the title bar)
    CGFloat headerH = 22.0, sumH = 48.0, row1 = 26.0;   // the summary bar: the device totals on top, the plain note under them
    _headerBar.frame = CGRectMake(0, tb, w, headerH);
    _list.frame = CGRectMake(0, tb + headerH, w, b.size.height - tb - headerH - sumH);
    _summaryBar.frame = CGRectMake(0, b.size.height - sumH, w, sumH);
    [self dm_layoutColumns:w];
    CGFloat barW = 150.0;
    _memTrack.frame = CGRectMake(w - 14 - barW, (row1 - 6) / 2.0, barW, 6.0);
    _memFill.frame = CGRectMake(0, 0, _memTrack.bounds.size.width * ((_haveMem && _mem.total) ? (double)_mem.used / _mem.total : 0.0), 6.0);
    _sumLeft.frame = CGRectMake(14, 0, w * 0.42 - 20, row1);
    _sumRight.frame = CGRectMake(w * 0.40, 0, (_tab == DMAMTabMemory ? (w - 28 - barW) : (w - 14)) - w * 0.40, row1);
    _note.frame = CGRectMake(14, row1, w - 28, sumH - row1);
}

// the column x positions: a wide Name column, then the per-tab metric columns on the right (ActMonColumns.h)
- (NSArray<NSNumber *> *)dm_columnEdges:(CGFloat)w {
    double e[MSBD_AM_MAX_COLUMNS]; int n = MSBDActMonColumnEdges((int)_tab, w, e);
    NSMutableArray<NSNumber *> *edges = [NSMutableArray arrayWithCapacity:n];
    for (int i = 0; i < n; i++) [edges addObject:@(e[i])];
    return edges;
}
- (void)dm_layoutColumns:(CGFloat)w {
    NSArray<NSNumber *> *edges = [self dm_columnEdges:w];
    for (int i = 0; i < 5; i++) {
        if (i >= _colCount) { _cols[i].hidden = YES; continue; }
        _cols[i].hidden = NO;
        CGFloat x = [edges[i] doubleValue], nx = (i + 1 < (int)edges.count) ? [edges[i + 1] doubleValue] : w - kMSBDAMRightInset;
        _cols[i].frame = CGRectMake(x, 0, nx - x - kMSBDAMColumnGap, 22);
        _cols[i].textAlignment = (i == 0) ? NSTextAlignmentLeft : NSTextAlignmentRight;
    }
}
- (void)dm_applyColumns {
    const char *titles[MSBD_AM_MAX_COLUMNS];
    _colCount = MSBDActMonTitles((int)_tab, titles);
    for (int i = 0; i < 5; i++) _cols[i].text = (i < _colCount) ? @(titles[i]) : @"";
    [self dm_markSortColumn];
    [self setNeedsLayout];
}
- (void)dm_markSortColumn {
    for (int i = 0; i < _colCount; i++) {
        NSString *base = [_cols[i].text stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" ↑↓"]];
        _cols[i].text = (i == _sortCol) ? [base stringByAppendingString:(_sortDesc ? @" ↓" : @" ↑")] : base;
    }
}

// ---- data ----
// The snapshot -- every process's figures, a few reads per process, tens of ms on a busy iPad -- is read on a queue of its own, never on SpringBoard's
// main thread; the window takes it there. One at a time: a refresh asked while one is still being read is left out (the next one comes 2 s later).
static dispatch_queue_t DMAMSampleQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.activitymonitor.sample", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return q;
}
- (void)dm_sample {
    if (_sampling) return;
    _sampling = YES;
    __weak typeof(self) ws = self;
    dispatch_async(DMAMSampleQueue(), ^{
        NSArray<DMProcInfo *> *snap = DMProcListSnapshot();
        uint64_t at = mach_absolute_time();   // (the readings' time, for %CPU: right after them, as before)
        MSBDMemory m; BOOL mem = MSBDMemoryNow(&m);
        MSBDCPUTicks t; BOOL ticks = MSBDCPUTicksNow(&t);
        dispatch_async(dispatch_get_main_queue(), ^{ [ws dm_took:snap at:at memory:m haveMemory:mem ticks:t haveTicks:ticks]; });
    });
}
- (void)dm_took:(NSArray<DMProcInfo *> *)snap at:(uint64_t)nowMach memory:(MSBDMemory)m haveMemory:(BOOL)haveMem ticks:(MSBDCPUTicks)t haveTicks:(BOOL)haveTicks {
    _sampling = NO;
    NSMutableDictionary<NSNumber *, NSNumber *> *nowCpu = [NSMutableDictionary dictionaryWithCapacity:snap.count];
    uint64_t wallNs = 0; static mach_timebase_info_data_t tbi; if (!tbi.denom) mach_timebase_info(&tbi);
    if (_lastWall) wallNs = MSBDMachTicksToNs(nowMach - _lastWall, tbi.numer, tbi.denom);
    _lastWall = nowMach;
    uint64_t cont = clock_gettime_nsec_np(CLOCK_MONOTONIC);   // (Darwin: counts the time asleep too)
    BOOL paused = _lastCont && cont - _lastCont > 6000000000ULL;
    _lastCont = cont;
    if (paused) { wallNs = 0; _secondSoon = YES; }   // (after a pause -- screen off, minimized: no %CPU averaged over the pause; a fresh pair)
    for (DMProcInfo *p in snap) {
        if (p.haveStats) {
            nowCpu[@(p.pid)] = @(p.cpuNs);
            NSNumber *prev = _prevCpu[@(p.pid)];
            if (prev && wallNs) p.cpuPercent = MSBDProcCPUPercent(prev.unsignedLongLongValue, p.cpuNs, wallNs);
        }
    }
    _prevCpu = nowCpu;
    _all = snap;
    if (haveMem) { _mem = m; _haveMem = YES; }
    if (haveTicks) {
        if (_haveTicks) { double u = 0, s = 0, l = MSBDCPULoadBetween(_ticks, t, &u, &s); if (l >= 0) { _cpuLoad = l; _cpuUser = u; _cpuSystem = s; } }
        _ticks = t; _haveTicks = YES; _cores = t.cores;
    }
    [self dm_rebuildRowsInPlace:YES];
    [self dm_updateSummary];
    if (_secondSoon) {   // (the first %CPU needs two readings: the second one 0.3 s after the first is in)
        _secondSoon = NO;
        __weak typeof(self) ws = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if ([ws dm_onScreen]) [ws dm_sample]; });
    }
}
- (double)dm_metric:(DMProcInfo *)p {
    switch (_tab) {
        case DMAMTabCPU:    return p.cpuPercent;
        case DMAMTabMemory: return p.footprint;
        case DMAMTabDisk:   return p.disk;
        default:            return 0;   // Energy / Network: no per-process metric in this build
    }
}
- (void)dm_rebuildRows { [self dm_rebuildRowsInPlace:NO]; }   // (a tab, a sort, the filter, a search: the whole list again)
// The rows to show: the view filter, the search, the sort.
- (NSMutableArray<DMProcInfo *> *)dm_rowsNow {
    NSString *q = [_query lowercaseString];
    NSMutableArray<DMProcInfo *> *rows = [NSMutableArray array];
    for (DMProcInfo *p in _all) {
        if (p.ofHiddenApp) continue;
        if (_filter == DMAMFilterMine && p.uid == 0) continue;
        if (_filter == DMAMFilterSystem && p.uid != 0) continue;
        if (q.length && [p.name.lowercaseString rangeOfString:q].location == NSNotFound) continue;
        [rows addObject:p];
    }
    [rows sortUsingComparator:^NSComparisonResult(DMProcInfo *a, DMProcInfo *b) {
        NSComparisonResult r;
        if (_sortCol == 0) r = [a.name localizedCaseInsensitiveCompare:b.name];
        else if (_sortCol == _colCount - 1) r = (a.pid < b.pid ? NSOrderedAscending : a.pid > b.pid ? NSOrderedDescending : NSOrderedSame);
        // (CPU Time, the CPU tab's column 2: the process's CPU time -- 1.8.7.5, audit L77 of 1.8.7.2: it fell to the tab's metric, % CPU; a row
        //  without figures, shown "–", below every row with them, as a missing figure reads in the other columns)
        else if (_tab == DMAMTabCPU && _sortCol == 2) r = a.haveStats != b.haveStats ? (a.haveStats ? NSOrderedDescending : NSOrderedAscending)
            : !a.haveStats ? NSOrderedSame : (a.cpuNs < b.cpuNs ? NSOrderedAscending : a.cpuNs > b.cpuNs ? NSOrderedDescending : NSOrderedSame);
        else if (_tab == DMAMTabCPU && _sortCol == 3) r = (a.threads < b.threads ? NSOrderedAscending : a.threads > b.threads ? NSOrderedDescending : NSOrderedSame);
        else if (_tab != DMAMTabCPU && _sortCol == 2) r = (a.threads < b.threads ? NSOrderedAscending : a.threads > b.threads ? NSOrderedDescending : NSOrderedSame);
        else { double x = [self dm_metric:a], y = [self dm_metric:b]; r = (x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame); }
        if (r != NSOrderedSame) return _sortDesc ? (NSComparisonResult)(-r) : r;
        // (equal figures -- most processes show 0.0 %CPU -- keep one order, by name, then pid: without it they changed places at every refresh, the
        //  process list comes in no fixed order, and a row tapped a moment after a screenshot was another process, iPadOS 15.6.1 29 Oct)
        r = [a.name localizedCaseInsensitiveCompare:b.name];
        return r != NSOrderedSame ? r : (a.pid < b.pid ? NSOrderedAscending : a.pid > b.pid ? NSOrderedDescending : NSOrderedSame);
    }];
    return rows;
}
// The rows, sorted and filtered. In place (the 2 s refresh): no -reloadData -- the visible rows are filled again where they stand (only what
// changed is drawn, -dm_fillCell:), rows a process list grew or shrank by are added or taken off the end, without animation.
- (void)dm_rebuildRowsInPlace:(BOOL)inPlace {
    NSMutableArray<DMProcInfo *> *rows = [self dm_rowsNow];
    NSInteger had = (NSInteger)_rows.count, now = (NSInteger)rows.count;
    // (in place only when the list is settled on the rows it was last given, and with the data source changed INSIDE the updates, as UIKit asks of
    //  -performBatchUpdates:. The rows used to go into the data source before it: a list that reads its data source again when the updates begin
    //  (its rows not up to date -- the window's first layout still to come) then found the NEW count, the added rows counted twice, "invalid
    //  batch updates" and SpringBoard aborted -- iPadOS 18.5, 1.7.7 RC: Activity Monitor opened from the App Library's search over a Finder window,
    //  its quick second reading 0.3 s after the first. So the work UIKit still holds for the list is done here first, with the old rows, the list
    //  must then count exactly them, and the new rows go in with the updates. Anything else (no window, another count): a reload, as for a tab, a
    //  sort or a search.)
    BOOL settled = NO;
    if (inPlace && _list.window) {
        BOOL pending = _list.layer.needsLayout || self.layer.needsLayout;   // (for the debug log)
        [self layoutIfNeeded];
        settled = [_list numberOfRowsInSection:0] == had;
        if (pending) DMLog([NSString stringWithFormat:@"[actmonwin] in place: a layout was still pending -- done first, with the rows the list was given (it counts %ld, given %ld, now %ld)", (long)[_list numberOfRowsInSection:0], (long)had, (long)now]);
    }
    if (inPlace && !settled) DMLog([NSString stringWithFormat:@"[actmonwin] in place: the list was not settled (window %d, it counts %ld, it was given %ld, now %ld): reloaded", _list.window != nil, (long)[_list numberOfRowsInSection:0], (long)had, (long)now]);
    if (!settled) { _rows = rows; [_list reloadData]; }
    else {
        if (now == had) _rows = rows;
        else [UIView performWithoutAnimation:^{
            [_list performBatchUpdates:^{
                _rows = rows;   // (with the updates: a list that reads its data source again as they begin still finds the rows it was given)
                NSMutableArray<NSIndexPath *> *ends = [NSMutableArray array];
                for (NSInteger r = MIN(had, now); r < MAX(had, now); r++) [ends addObject:[NSIndexPath indexPathForRow:r inSection:0]];
                if (now > had) [_list insertRowsAtIndexPaths:ends withRowAnimation:UITableViewRowAnimationNone];
                else [_list deleteRowsAtIndexPaths:ends withRowAnimation:UITableViewRowAnimationNone];
            } completion:nil];
        }];
        CGFloat w = _list.bounds.size.width;
        for (NSIndexPath *ip in _list.indexPathsForVisibleRows) {
            UITableViewCell *cell = ip.row < now ? [_list cellForRowAtIndexPath:ip] : nil;
            if (cell) [self dm_fillCell:cell row:_rows[ip.row] width:w];
        }
    }
    // (the selected process stays selected across the refreshes, as on a Mac -- -reloadData drops the table's selection, so its row lost the
    //  highlight within 2 s while Quit and Inspect still acted on it --: found again by its pid, every refresh making new rows; a process that has
    //  gone or is no longer listed (search, filter) leaves nothing selected. In place, the selection the table keeps is a row number: moved with
    //  its process, or taken off.)
    NSIndexPath *was = _list.indexPathForSelectedRow;
    if (_selected) {
        NSUInteger at = NSNotFound;
        for (NSUInteger i = 0; i < _rows.count; i++) if (_rows[i].pid == _selected.pid) { at = i; break; }
        if (at == NSNotFound) { _selected = nil; _inspect.enabled = NO; _quit.enabled = NO; [self dm_refreshNote]; if (was) [_list deselectRowAtIndexPath:was animated:NO]; }
        else if (was.row != (NSInteger)at || !was) { _selected = _rows[at]; [_list selectRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)at inSection:0] animated:NO scrollPosition:UITableViewScrollPositionNone]; }
        else _selected = _rows[at];
    } else if (was) [_list deselectRowAtIndexPath:was animated:NO];
}
- (void)dm_updateSummary {
    char buf[32];
    if (_tab == DMAMTabMemory && _haveMem) {
        MSBDFormatBytes(_mem.used, buf, sizeof buf); NSString *used = @(buf);
        MSBDFormatBytes(_mem.available, buf, sizeof buf); NSString *avail = @(buf);
        MSBDFormatBytes(_mem.total, buf, sizeof buf);
        _sumLeft.text = [NSString stringWithFormat:@"%lu processes", (unsigned long)_rows.count];
        _sumRight.text = [NSString stringWithFormat:@"Used %@   Available %@   Total %@", used, avail, @(buf)];
        double frac = _mem.total ? (double)_mem.used / _mem.total : 0.0;
        _memFill.backgroundColor = frac > 0.9 ? [UIColor systemRedColor] : frac > 0.75 ? [UIColor systemOrangeColor] : [UIColor systemGreenColor];
        _memTrack.hidden = NO;
    } else {
        _memTrack.hidden = YES;
        if (_tab == DMAMTabCPU && _haveTicks) {
            _sumLeft.text = [NSString stringWithFormat:@"CPU Load %.0f%%", _cpuLoad * 100.0];
            _sumRight.text = [NSString stringWithFormat:@"User %.0f%%   System %.0f%%   Idle %.0f%%   %u cores   %lu processes",
                              _cpuUser * 100.0, _cpuSystem * 100.0, (1.0 - _cpuLoad) * 100.0, _cores, (unsigned long)_rows.count];
        } else {
            _sumLeft.text = [NSString stringWithFormat:@"%lu processes", (unsigned long)_rows.count];
            _sumRight.text = @"";   // (the plain note, if any, is set below; nothing here suggests a figure is coming)
        }
    }
    [self dm_refreshNote];
    [self setNeedsLayout];
}

// ---- table ----
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return _rows.count; }
- (NSString *)dm_metricText:(DMProcInfo *)p {
    char buf[32];
    switch (_tab) {
        case DMAMTabCPU:    return (p.haveStats && p.cpuPercent >= 0) ? [NSString stringWithFormat:@"%.1f", p.cpuPercent] : @"–";
        case DMAMTabMemory: if (!p.haveStats) return @"–"; MSBDFormatBytes(p.footprint, buf, sizeof buf); return @(buf);
        case DMAMTabDisk:   if (!p.haveStats) return @"–"; MSBDFormatBytes(p.disk, buf, sizeof buf); return @(buf);
        default:            return @"–";
    }
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"p"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"p"];
        cell.backgroundColor = [UIColor clearColor];
        for (int i = 0; i < 5; i++) {
            UILabel *l = [UILabel new]; l.tag = 600 + i;
            l.font = i == 0 ? [UIFont systemFontOfSize:13.0] : [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightRegular];
            l.textColor = i == 0 ? [UIColor labelColor] : [UIColor secondaryLabelColor];
            [cell.contentView addSubview:l];
        }
    }
    [self dm_fillCell:cell row:_rows[ip.row] width:tv.bounds.size.width];
    return cell;
}
// A row's labels set from its process. Only what differs is set: a label given its text again is drawn again, and the 2 s refresh redrew every
// visible label at once -- a 40-45 ms frame on SpringBoard's main thread, a hitch in any scroll or animation on the screen (iPadOS 15.6.1, 1.7.2 item 6).
- (void)dm_fillCell:(UITableViewCell *)cell row:(DMProcInfo *)p width:(CGFloat)w {
    NSArray<NSNumber *> *edges = [self dm_columnEdges:w];
    // (none of these is ever nil -- an array literal with a nil throws, inside SpringBoard: a name read from bytes that were not UTF-8 was, until
    //  DMProcInfo's name became never nil; the figures are our own ASCII)
    NSArray<NSString *> *vals = _tab == DMAMTabCPU
        ? @[p.name, [self dm_metricText:p], p.haveStats ? [self dm_cpuTime:p.cpuNs] : @"–", p.threads >= 0 ? @(p.threads).stringValue : @"–", @(p.pid).stringValue]
        : @[p.name, [self dm_metricText:p], p.threads >= 0 ? @(p.threads).stringValue : @"–", @(p.pid).stringValue];
    for (int i = 0; i < 5; i++) {
        UILabel *l = [cell.contentView viewWithTag:600 + i];
        if (i >= (int)vals.count) { if (!l.hidden) l.hidden = YES; continue; }
        if (l.hidden) l.hidden = NO;
        if (![l.text isEqualToString:vals[i]]) l.text = vals[i];
        CGFloat x = [edges[i] doubleValue], nx = (i + 1 < (int)edges.count) ? [edges[i + 1] doubleValue] : w - kMSBDAMRightInset;
        CGRect f = CGRectMake(x, 0, nx - x - kMSBDAMColumnGap, 28);
        if (!CGRectEqualToRect(l.frame, f)) l.frame = f;
        NSTextAlignment a = i == 0 ? NSTextAlignmentLeft : NSTextAlignmentRight;
        if (l.textAlignment != a) l.textAlignment = a;
    }
}
- (NSString *)dm_cpuTime:(uint64_t)ns {   // seconds.hundredths, like Activity Monitor's shorter form
    double s = ns / 1e9; unsigned m = (unsigned)(s / 60); double rem = s - m * 60;
    return m ? [NSString stringWithFormat:@"%u:%05.2f", m, rem] : [NSString stringWithFormat:@"%.2f", rem];
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    _selected = _rows[ip.row];
    _inspect.enabled = _selected != nil;
    _quit.enabled = [self dm_appForSelected] != nil;   // (Quit is for apps only, through our existing Force Quit; off for system processes)
    [self dm_refreshNote];
}
// The running app for the selected process, or nil -- the same "app" the Force Quit Apps panel uses (a Home Screen icon, not AppHider-hidden),
// including an app process relaunched in the background without an active FrontBoard process record.
- (id)dm_appForSelected {
    if (!_selected) return nil;
    for (id app in DMUserRunningApps()) if (DMPidForApp(app) == _selected.pid) return app;
    if (_selected.uid == (int)getuid()) return MSBDCoreAppForOrphanPid(_selected.pid);
    return nil;
}
- (NSString *)dm_noteText {
    if (_selected && _quit.enabled == NO && [self dm_appForSelected] == nil) {   // a row is selected and it is not an app: say why Quit is off
        const char *r = MSBDActMonQuitReason(0); if (r[0]) return @(r);
    }
    BOOL anyMissing = NO; for (DMProcInfo *p in _rows) if (!p.haveStats) { anyMissing = YES; break; }
    const char *note = MSBDActMonFooterNote((int)_tab, anyMissing ? 1 : 0);
    return note[0] ? @(note) : @"";
}
- (void)dm_refreshNote { _note.text = [self dm_noteText]; }

// ---- toolbar actions ----
- (void)dm_tabChanged { _tab = _tabs.selectedSegmentIndex; _sortCol = (_tab == DMAMTabCPU) ? 1 : 1; _sortDesc = YES; [self dm_applyColumns]; [self dm_rebuildRows]; [self dm_updateSummary]; }
- (void)dm_headerTapped:(UITapGestureRecognizer *)g {
    NSInteger col = g.view.tag - 500; if (col < 0 || col >= _colCount) return;
    if (col == _sortCol) _sortDesc = !_sortDesc; else { _sortCol = col; _sortDesc = (col != 0); }
    [self dm_markSortColumn]; [self dm_rebuildRows];
}
- (void)dm_filterTapped { _filter = (_filter + 1) % 3; [self dm_updateFilterTitle]; [self dm_rebuildRows]; [self dm_updateSummary]; }
- (void)dm_updateFilterTitle {
    NSString *t = _filter == DMAMFilterMine ? @"My Processes" : _filter == DMAMFilterSystem ? @"System Processes" : @"All Processes";
    [_filterButton setTitle:t forState:UIControlStateNormal]; [self setNeedsLayout];
}
- (void)dm_inspectTapped {
    DMProcInfo *p = _selected; if (!p) return;
    char f[32], r[32], d[32]; MSBDFormatBytes(p.footprint, f, sizeof f); MSBDFormatBytes(p.resident, r, sizeof r); MSBDFormatBytes(p.disk, d, sizeof d);
    NSString *msg = p.haveStats
        ? [NSString stringWithFormat:@"PID %d  (parent %d)\n%% CPU %@\nCPU Time %@\nMemory %@\nResident %@\nDisk %@\nThreads %d",
           p.pid, p.ppid, p.cpuPercent >= 0 ? [NSString stringWithFormat:@"%.1f", p.cpuPercent] : @"–", [self dm_cpuTime:p.cpuNs], @(f), @(r), @(d), p.threads]
        : [NSString stringWithFormat:@"PID %d  (parent %d)\n%@", p.pid, p.ppid, @(MSBDActMonInspectNote(0))];
    [self sheetTitle:p.name message:msg field:nil action:@"Done" destructive:NO then:^(NSString *t) {}];
}
- (void)dm_quitTapped {
    id app = [self dm_appForSelected];
    if (!app) return;   // (only apps can be quit; the button is off otherwise)
    NSString *name = DMCall(app, @"displayName") ?: _selected.name;
    [self sheetTitle:[NSString stringWithFormat:@"Quit %@?", name]
             message:@"The app is asked to quit, as if you swiped it up in the App Switcher."
               field:nil action:@"Quit" destructive:YES then:^(NSString *t) {
        id a = [self dm_appForSelected];   // (re-checked: it may have gone while the sheet was up)
        if (a) { DMForceQuit((SBApplication *)a); _quit.enabled = NO; }
    }];
}

// ---- search ----
- (void)dm_focusSearch {
    UIWindow *host = self.window ?: MSBDNativeLayerWindow();
    if (host && !host.isKeyWindow) [host makeKeyWindow];
    [_search becomeFirstResponder];
}
- (BOOL)dm_handleKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    if (m == UIKeyModifierCommand && MSBDCommandKeyOf(key, (long)key.keyCode, YES) == UIKeyboardHIDUsageKeyboardF) { [self dm_focusSearch]; return YES; }
    if (m == 0 && (long)key.keyCode == UIKeyboardHIDUsageKeyboardEscape && _search.isFirstResponder && !MSBDComposing(_search.searchTextField)) { [_search resignFirstResponder]; return YES; }
    return DMNativeWindowKeys(self, key);
}
- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)t { _query = t ?: @""; [self dm_rebuildRows]; [self dm_updateSummary]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)sb { [sb resignFirstResponder]; }
- (void)searchBarTextDidBeginEditing:(UISearchBar *)sb { UIWindow *host = self.window ?: MSBDNativeLayerWindow(); if (host) [host makeKeyWindow]; }

// ---- visible-only sampling ----
- (BOOL)dm_onScreen {
    UIWindow *win = self.window;
    if (!win || win.hidden || self.hidden || self.alpha < 0.01) return NO;
    for (UIView *v = self; v; v = v.superview) if (v.hidden || v.alpha < 0.01) return NO;
    return YES;
}
// The 2 s refresh runs only while the window can be seen: in a window, not minimized (hidden), and the screen on. With the screen off the
// shared gate (StatusBar.x DMGateTimer) parks it and starts it 0.05 s after the screen comes on; a minimized window stops it, its return starts
// it. Each reading sweeps every process, so a window left open with the screen off cost a sweep every 2 s all night (battery drain F3).
- (void)dm_start {
    if (_timer || self.hidden || !self.window) return;
    _secondSoon = YES;   // (the first %CPU needs two readings: the second one comes 0.3 s after the first is in, dm_took:)
    if (!MSBDCoreIsScreenOff()) [self dm_sample];
    __weak typeof(self) ws = self;
    _timer = [NSTimer timerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *t) { if (!MSBDCoreIsScreenOff() && [ws dm_onScreen]) [ws dm_sample]; }];
    _timer.tolerance = 0.4;
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    DMGateTimer(_timer);
}
- (void)dm_stop { [_timer invalidate]; _timer = nil; }
- (void)setHidden:(BOOL)hidden {   // (minimized = hidden: dm_minimizeNow; shown again by the Dock icon / the Window menu)
    BOOL was = self.hidden;
    [super setHidden:hidden];
    if (hidden && !was) [self dm_stop];
    else if (!hidden && was) [self dm_start];
}
#if DEBUG
// amrace_<k> (debug): the 1.7.7 RC crash's shape on this window's list, through -dm_rebuildRowsInPlace: as built: the list reloaded with k rows
// fewer, and in the same turn, before its next layout, the full rows coming in place (the full, unfiltered list only).
- (void)dm_raceTest:(NSInteger)k {
    if (k < 1 || !_list.window || _query.length || _filter != DMAMFilterAll || _all.count < (NSUInteger)k + 5) { DMLog(@"[amrace] not now: needs the open window's full, unfiltered list"); return; }
    NSArray<DMProcInfo *> *all = _all;
    _all = [all subarrayWithRange:NSMakeRange(0, all.count - (NSUInteger)k)];
    [self dm_rebuildRowsInPlace:NO];                       // (the reading before: k rows fewer, reloaded)
    _all = all;
    BOOL pending = _list.layer.needsLayout || self.layer.needsLayout;
    [self dm_rebuildRowsInPlace:YES];                      // (this reading, in place)
    DMLog([NSString stringWithFormat:@"[amrace] layout pending before %d; the list counts %ld, the rows %lu: %@", pending, (long)[_list numberOfRowsInSection:0], (unsigned long)_rows.count, [_list numberOfRowsInSection:0] == (NSInteger)_rows.count ? @"consistent" : @"NOT consistent"]);
}
#endif
- (void)didMoveToWindow { [super didMoveToWindow]; if (self.window) [self dm_start]; else [self dm_stop]; DMAMWindowChanged(); }
- (void)dealloc { [_timer invalidate]; }
@end

// The one window (brought forward if it is already open). Every way in comes here (the Go menu, Spotlight, Control Center's panel, the Dock, the
// App Library, Command-Tab); with Finder off too: it is a native window of its own (NativeWindow.h DMNativeMayOpen, audit M12 of 1.8.7.2).
static void DMActivityMonitorOpen(void) {
    for (DMNativeWindow *w in MSBDCoreNativeWindows()) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) { [w show]; return; }
    if (!MSBDNativeMayOpen(@"Activity Monitor")) return;
    CGRect d = MSBDNativeDesktop();
    CGFloat w = MIN(900.0, d.size.width - 40.0), h = MIN(560.0, d.size.height - 40.0);
    DMActivityMonitorWindow *win = [[DMActivityMonitorWindow alloc] initWithFrame:CGRectMake(CGRectGetMidX(d) - w / 2.0, CGRectGetMidY(d) - h / 2.0, w, h)];
    [win show];
    DMLog(@"[actmonwin] opened");
}

// ==== MemoryMenu (merged from statusbar/MemoryMenu.h) ====
// MemoryMenu.h -- Memory Monitor engine, optional Menu Bar item, Low-Memory Banner, Auto-Quit, and Jetsam History writer (1.8.9.2).
// Included into StatusBar.x after ActivityMonitor.h.
// Zero cost at rest:
//  - Menu Bar item, Low-Memory Banner, and Auto-Quit all default OFF.
//  - With all three OFF and Settings > Optimize Performance closed: 0 timers, 0 kernel pressure sources, 0 background polls.
//  - Opening Settings > Optimize Performance posts a 2 s lease on MSBD_MEM_REQ_NOTE; sampling stops automatically within 5 s of closing the page.

static const void *kMemMenuIconKey = &kMemMenuIconKey, *kMemMenuButtonKey = &kMemMenuButtonKey, *kMemMenuTextKey = &kMemMenuTextKey;
static const void *kMemMenuLabelKey = &kMemMenuLabelKey, *kMemMenuPillKey = &kMemMenuPillKey;

static BOOL gMemMenuBarOn = NO;
static NSString *gMemMenuBarStyle = @"dot_avail";
static BOOL gMemWarnOn = NO;
static BOOL gMemAutoQuitOn = NO;
static NSSet<NSString *> *gMemAllowlist = nil;

static dispatch_queue_t gMemSampleQueue = nil;
static dispatch_source_t gMemPressureSource = nil;
static NSTimer *gMemSampleTimer = nil;
static NSTimeInterval gMemSampleInterval = 0.0;
static BOOL gMemSampling = NO;
static BOOL gMemSampleAgain = NO;   // (memory got shorter while a sample was under way: one more right after it)
static BOOL gMemIPCReady = NO;

static MSBDMemDetailed gMemLastDetailed;
static BOOL gMemHaveDetailed = NO;
static NSArray<MSBDMemAppGroup *> *gMemTopGroups = nil;
static NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *gMemHistorySamples = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gMemPeakByBundle = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gMemPendingRelaunch = nil;
static NSArray<NSDictionary *> *gMemJetsamHistory = nil;

static __weak UIView *gMemPanel = nil;
static CFTimeInterval gMemLastWarnAt = -1e9;
static CFTimeInterval gMemLastAutoQuitAt = -1e9;
static UIWindow *gMemWarnWindow = nil;

static void (*gMemCrashUserQuitHook)(NSString *bundleID, int pid) = NULL;
MSBD_INTERNAL void MSBDMemorySetUserQuitCallback(MSBDUserQuitCallbackFn fn) { gMemCrashUserQuitHook = fn; }
static inline void DMCrashNoteUserQuit(NSString *bundleID, int pid) { if (gMemCrashUserQuitHook) gMemCrashUserQuitHook(bundleID, pid); }
static void DMMemMonScheduleFollow(void);
static void DMMemMonTriggerSample(BOOL writeSnapshot);
static void DMMemRelaunchBegin(NSString *bid, int pid);   // (Relaunch: a whole quit, then an open -- below, with DMMemMonNoteAppExit)
static void DMOpenMemMenu(UIButton *btn);

static BOOL DMMemMonSkipped(void) { return DMCtorSkip("memoryMenu"); }

static BOOL DMMemMonLeaseActive(void) {
    static int tok = NOTIFY_TOKEN_INVALID;
    if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_MEM_REQ_NOTE, &tok) != NOTIFY_STATUS_OK) tok = NOTIFY_TOKEN_INVALID;
    uint64_t ts = 0;
    if (tok != NOTIFY_TOKEN_INVALID) notify_get_state(tok, &ts);
    if (!ts) return NO;
    uint64_t now = (uint64_t)time(NULL);
    return (now >= ts && (now - ts) <= 5ULL) || (ts > now && (ts - now) <= 2ULL);
}

static NSString *DMMemFmtBytes(uint64_t bytes) {
    char buf[48];
    MSBDFormatBytes(bytes, buf, sizeof(buf));
    return [NSString stringWithUTF8String:buf];
}

static void DMOpenOptimizePerformanceSettings(void) {
    DMOpenStatusBarSettings(4);
}

// Resolves host app PID for WebKit / App Extension XPC helpers on gMemSampleQueue (kept per PID while the process lives, DMMemHostForgetGone).
// "No host" is asked once more at the next sweep: a helper just started may not have its host yet. (1.9.5.2: at 128 helpers everything was forgotten,
// so an iPad with more of them asked for each one again at every sweep.)
static NSMutableDictionary<NSNumber *, NSNumber *> *gMemHostByPid = nil;   // (0: no host; -1: no host, asked once)
static int DMMemHostPidForHelper(int pid) {
    NSMutableDictionary<NSNumber *, NSNumber *> *cache = gMemHostByPid ?: (gMemHostByPid = [NSMutableDictionary dictionary]);
    NSNumber *cached = cache[@(pid)];
    if (cached && cached.intValue >= 0) return cached.intValue;
    int hostPid = 0;
    Class idClass = objc_getClass("RBSProcessIdentifier"), handleClass = objc_getClass("RBSProcessHandle");
    SEL withPid = NSSelectorFromString(@"identifierWithPid:"), forId = NSSelectorFromString(@"handleForIdentifier:error:"), pidSel = @selector(pid);
    if ([idClass respondsToSelector:withPid] && [handleClass respondsToSelector:forId]) {
        id ident = ((id (*)(id, SEL, int))objc_msgSend)(idClass, withPid, pid);
        id handle = ident ? ((id (*)(id, SEL, id, NSError **))objc_msgSend)(handleClass, forId, ident, NULL) : nil;
        id host = DMCall(handle, @"hostProcess");
        if (host && [host respondsToSelector:pidSel]) {
            int h = ((int (*)(id, SEL))objc_msgSend)(host, pidSel);
            if (h > 0 && h != pid) hostPid = h;
        }
    }
    if (cached || cache.count < 1024) cache[@(pid)] = @(hostPid || cached ? hostPid : -1);
    return hostPid;
}
static void DMMemHostForgetGone(NSSet<NSNumber *> *asked) {   // (after a sweep: those that were not in it any more)
    for (NSNumber *pid in gMemHostByPid.allKeys) if (![asked containsObject:pid]) [gMemHostByPid removeObjectForKey:pid];
}

// ---- Running SBApplication lookup (main thread) ----
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void);   // (MSBDSystemMenus.m: nil until the system has answered once)
static NSDictionary<NSNumber *, NSDictionary *> *DMMemRunningAppsByPid(NSSet<NSString *> **outVisible, NSSet<NSString *> **outAudioBids, NSSet<NSString *> **outDebugBids, BOOL *outInCall) {
    NSMutableDictionary<NSNumber *, NSDictionary *> *byPid = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *vis = [NSMutableSet set];
    NSMutableSet<NSString *> *audio = [NSMutableSet set];
    NSMutableSet<NSString *> *dbg = [NSMutableSet set];
    NSString *frontBid = [DMFrontApp() bundleIdentifier];
    if (frontBid.length) [vis addObject:frontBid];
    // (every window of it minimized or on another desktop: not on screen, though Aerial keeps such an app in the foreground -- Auto-Quit never took one, 695.
    //  Asked only without another display: there an app may be shown with its iPad window away)
    NSMutableSet<NSString *> *away = [NSMutableSet set];
    BOOL alone = [UIScreen screens].count == 1;
    for (NSString *wBid in DMLiveRunningBundleIDs()) {
        if (alone && MSBDWindowAppPlacement(wBid) == 2) [away addObject:wBid];
        else if (DMStageForBundle(wBid) != nil) [vis addObject:wBid];
    }
    for (UIWindow *zw in DMZetsuAllWindows()) {
        NSString *zb = DMZetsuWindowBundle(zw);
        if (zb.length && !zw.hidden) [vis addObject:zb];
    }

    SEL fgSel = NSSelectorFromString(@"isForeground");
    SEL recSel = NSSelectorFromString(@"isRecordingAudio");
    SEL dbgSel = NSSelectorFromString(@"isDebugging");
    id appCtrl = DMSBManager("SBApplicationController");
    NSArray *apps = [DMCall(appCtrl, @"runningApplications") isKindOfClass:[NSArray class]]
                  ? DMCall(appCtrl, @"runningApplications")
                  : ([DMCall(appCtrl, @"allApplications") isKindOfClass:[NSArray class]] ? DMCall(appCtrl, @"allApplications") : @[]);
    for (id app in apps) {
        NSString *bid = [DMCall(app, @"bundleIdentifier") isKindOfClass:[NSString class]] ? DMCall(app, @"bundleIdentifier") : nil;
        if (!bid.length) continue;
        id ps = DMCall(app, @"processState");
        int pid = [ps respondsToSelector:@selector(pid)] ? ((int (*)(id, SEL))objc_msgSend)(ps, @selector(pid)) : 0;
        if (pid <= 0) continue;
        NSString *disp = [DMCall(app, @"displayName") isKindOfClass:[NSString class]] ? DMCall(app, @"displayName") : bid;
        if (![away containsObject:bid] && [ps respondsToSelector:fgSel] && ((BOOL (*)(id, SEL))objc_msgSend)(ps, fgSel)) [vis addObject:bid];
        if ([app respondsToSelector:recSel] && ((BOOL (*)(id, SEL))objc_msgSend)(app, recSel)) [audio addObject:bid];
        if ([ps respondsToSelector:dbgSel] && ((BOOL (*)(id, SEL))objc_msgSend)(ps, dbgSel)) [dbg addObject:bid];
        byPid[@(pid)] = @{ @"bundleID": bid, @"displayName": disp };
    }

    if (outVisible) *outVisible = vis;
    if (outAudioBids) {
        id media = DMSBManager("SBMediaController");
        id npApp = DMCall(media, @"nowPlayingApplication");
        NSString *ab = [DMCall(npApp, @"bundleIdentifier") isKindOfClass:[NSString class]] ? DMCall(npApp, @"bundleIdentifier") : nil;
        if (ab.length) [audio addObject:ab];
        // (that is one app: with Let Apps Play Together the others play too, and Settings promises that none of them is closed. The system's own list
        //  of what plays now, as the Audio menu shows it, 653)
        [audio addObjectsFromArray:MSBDAudioPlayingBundleIDsGet() ?: @[]];
        *outAudioBids = audio;
    }
    if (outDebugBids) *outDebugBids = dbg;
    if (outInCall) {
        BOOL call = NO;
        Class tu = objc_getClass("TUCallCenter");
        id cc = [tu respondsToSelector:@selector(sharedInstance)] ? ((id (*)(id, SEL))objc_msgSend)(tu, @selector(sharedInstance)) : nil;
        if ([cc respondsToSelector:NSSelectorFromString(@"currentCallCount")]) {
            call = ((NSUInteger (*)(id, SEL))objc_msgSend)(cc, NSSelectorFromString(@"currentCallCount")) > 0;
        }
        *outInCall = call;
    }
    return byPid;
}

// ---- Low-Memory Banner & 5-Guard Auto-Quit ----
static void DMMemMonEvaluateAlertsOnMain(MSBDMemDetailed det, NSArray<MSBDMemAppGroup *> *groups,
                                         NSSet<NSString *> *visibleBids, NSSet<NSString *> *audioBids,
                                         NSSet<NSString *> *debugBids, BOOL inCall) {
    CFTimeInterval now = CACurrentMediaTime();

    // 1. 5-Guard Auto-Quit on Critical pressure (strictly opt-in allowlist, largest eligible app first).
    if (gMemAutoQuitOn && det.pressure == kMSBDMemPressureCritical && gMemAllowlist.count > 0) {
        MSBDMemAppGroup *picked = MSBDMemPickAutoQuitCandidate(groups, ^BOOL(MSBDMemAppGroup *g, MSBDAutoQuitContext *outCtx) {
            *outCtx = (MSBDAutoQuitContext){
                .autoQuitEnabled = true,
                .pressure = det.pressure,
                .inAllowlist = [gMemAllowlist containsObject:g.bundleID],
                .isForegroundOrVisible = [visibleBids containsObject:g.bundleID],
                .isPlayingAudio = [audioBids containsObject:g.bundleID],
                .isInCallOrVoIP = inCall,
                .isNavigating = false,
                .isDebugging = [debugBids containsObject:g.bundleID],
                .secondsSinceLastAutoQuit = now - gMemLastAutoQuitAt
            };
            return YES;
        });
        if (picked) {
            gMemLastAutoQuitAt = now;
            DMLog([NSString stringWithFormat:@"[memmon] auto-quit background allowed app %@ (%@) on Critical pressure", picked.bundleID, DMMemFmtBytes(picked.totalBytes)]);
            DMCrashNoteUserQuit(picked.bundleID, picked.rootPid);
            DMForceQuitBundle(picked.bundleID);
            return;   // (no banner with the numbers of before it, and no Quit for the app that is ending: the next look tells, 695)
        }
    }

    // 2. Low-Memory Warning Banner (off by default, 60 s cooldown, respects AlertQueue).
    if (gMemWarnOn && det.pressure == kMSBDMemPressureCritical && (now - gMemLastWarnAt) >= 60.0) {
        if (!MSBDAlertLockedOrCovered() && !MSBDAlertBusy(gMemWarnWindow)) {
            gMemLastWarnAt = now;
            MSBDMemAppGroup *top = nil;
            for (MSBDMemAppGroup *g in groups) { if (g.canQuit && ![visibleBids containsObject:g.bundleID]) { top = g; break; } }   // (never the app in use: one tap ended it with its unsaved work, 695)
            NSString *msg = top
                ? [NSString stringWithFormat:@"Only %@ of %@ RAM is available. %@ is using %@.",
                   DMMemFmtBytes(det.available), DMMemFmtBytes(det.total), top.displayName, DMMemFmtBytes(top.totalBytes)]
                : [NSString stringWithFormat:@"Only %@ of %@ RAM is available.", DMMemFmtBytes(det.available), DMMemFmtBytes(det.total)];
            UIWindow *w = MSBDMakeAlertWindow(UIWindowLevelAlert + 8.0);
            gMemWarnWindow = w;
            UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Low Memory" message:msg preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"Dismiss" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
                w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
            }]];
            if (top.bundleID.length) {
                NSString *qBid = top.bundleID;
                int qPid = top.rootPid;
                [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Quit %@", top.displayName] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *act) {
                    w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
                    DMCrashNoteUserQuit(qBid, qPid);
                    DMForceQuitBundle(qBid);
                }]];
            }
            [a addAction:[UIAlertAction actionWithTitle:@"Optimize Performance…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
                w.hidden = YES; if (gMemWarnWindow == w) gMemWarnWindow = nil;
                DMOpenOptimizePerformanceSettings();
            }]];
            [w.rootViewController presentViewController:a animated:YES completion:nil];
            MSBDAlertCloseOnLock(w, ^{ if (gMemWarnWindow == w) gMemWarnWindow = nil; });
        }
    }
}

// ---- Menu Bar Pill & Popover ----
@interface DMMemMenuPillView : UIView
@property (nonatomic, strong) UIView *dotView;
@property (nonatomic, strong) UILabel *textLabel;
@end
@implementation DMMemMenuPillView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        _dotView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 7.0, 7.0)];
        _dotView.layer.cornerRadius = 3.5;
        [self addSubview:_dotView];
        _textLabel = [UILabel new];
        [self addSubview:_textLabel];
    }
    return self;
}
@end

// Custom popover row showing App Name, Memory, and inline Quit / Relaunch buttons.
@interface DMMemAppMenuRow : UIView
@property (nonatomic, strong) UILabel *nameLabel, *memLabel;
@property (nonatomic, strong) UIButton *quitButton, *relaunchButton;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic) int rootPid;
@end
@implementation DMMemAppMenuRow
- (instancetype)initWithGroup:(MSBDMemAppGroup *)g {
    if ((self = [super initWithFrame:CGRectZero])) {
        _bundleID = [g.bundleID copy];
        _rootPid = g.rootPid;
        _nameLabel = [UILabel new];
        _nameLabel.font = [UIFont systemFontOfSize:DMMenuTextPt() weight:UIFontWeightRegular];
        _nameLabel.textColor = [UIColor labelColor];
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _nameLabel.text = g.isClimbing
            ? [NSString stringWithFormat:@"%@ (+%@)", g.displayName, DMMemFmtBytes(g.climbBytes)]
            : g.displayName;
        [self addSubview:_nameLabel];

        _memLabel = [UILabel new];
        _memLabel.font = [UIFont monospacedDigitSystemFontOfSize:MAX(11.0, DMMenuTextPt() - 1.0) weight:UIFontWeightMedium];
        _memLabel.textColor = g.isClimbing ? [UIColor systemOrangeColor] : [UIColor secondaryLabelColor];
        _memLabel.textAlignment = NSTextAlignmentRight;
        _memLabel.text = DMMemFmtBytes(g.totalBytes);
        [self addSubview:_memLabel];

        if (g.canQuit && g.bundleID.length) {
            _quitButton = [UIButton buttonWithType:UIButtonTypeSystem];
            [_quitButton setTitle:@"Quit" forState:UIControlStateNormal];
            _quitButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
            _quitButton.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.18];
            _quitButton.layer.cornerRadius = 9.0;
            [_quitButton addTarget:self action:@selector(dm_quit) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:_quitButton];

            _relaunchButton = [UIButton buttonWithType:UIButtonTypeSystem];
            [_relaunchButton setTitle:@"Relaunch" forState:UIControlStateNormal];
            _relaunchButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
            _relaunchButton.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.18];
            _relaunchButton.layer.cornerRadius = 9.0;
            [_relaunchButton addTarget:self action:@selector(dm_relaunch) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:_relaunchButton];
        }
    }
    return self;
}
- (CGFloat)dmRowHeight { return MSBDMenuRowScaled(DMMenuSize(), 30.0); }
- (void)dm_quit {
    NSString *bid = _bundleID; int pid = _rootPid;
    DMCloseOverlay();
    if (bid.length) {
        DMCrashNoteUserQuit(bid, pid);
        DMForceQuitBundle(bid);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
    }
}
- (void)dm_relaunch {
    NSString *bid = _bundleID; int pid = _rootPid;
    DMCloseOverlay();
    DMMemRelaunchBegin(bid, pid);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.bounds.size.height, right = self.bounds.size.width - 12.0;
    if (_relaunchButton) {
        _relaunchButton.frame = CGRectMake(right - 62.0, (h - 20.0) / 2.0, 62.0, 20.0);
        right -= 66.0;
    }
    if (_quitButton) {
        _quitButton.frame = CGRectMake(right - 40.0, (h - 20.0) / 2.0, 40.0, 20.0);
        right -= 44.0;
    }
    _memLabel.frame = CGRectMake(right - 68.0, 0, 68.0, h);
    _nameLabel.frame = CGRectMake(14.0, 0, MAX(40.0, right - 74.0 - 14.0), h);
}
@end

static void DMMemMonRefreshAllBars(void) {
    for (UIView *fg in MSBDCoreBarCopies()) {
        if (objc_getAssociatedObject(fg, kMemMenuIconKey) || gMemMenuBarOn) [fg setNeedsLayout];
    }
}

static CGSize DMMemApplyPillState(DMMemMenuPillView *pill, UIFont *timeFont, CGFloat k) {
    MSBDMemDetailed d = gMemLastDetailed;
    if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
    UIColor *dotColor = [UIColor systemGreenColor];
    if (d.pressure == kMSBDMemPressureWarn) dotColor = [UIColor systemYellowColor];
    else if (d.pressure == kMSBDMemPressureCritical) dotColor = [UIColor systemRedColor];
    pill.dotView.backgroundColor = dotColor;

    CGFloat dotD = round(7.0 * k);
    pill.dotView.layer.cornerRadius = dotD / 2.0;

    BOOL dotOnly = [gMemMenuBarStyle isEqualToString:@"dot"];
    if (dotOnly || d.total == 0) {
        pill.textLabel.hidden = YES;
        pill.dotView.frame = CGRectMake(0, 0, dotD, dotD);
        return CGSizeMake(dotD, dotD);
    }

    uint64_t val = [gMemMenuBarStyle isEqualToString:@"dot_used"] ? d.used : d.available;
    pill.textLabel.hidden = NO;
    pill.textLabel.font = [UIFont monospacedDigitSystemFontOfSize:MAX(10.5, timeFont.pointSize - 0.5) weight:UIFontWeightMedium];
    if (!pill.textLabel.textColor) pill.textLabel.textColor = MSBDCoreStatusTextColor() ?: [UIColor whiteColor];
    pill.textLabel.text = DMMemFmtBytes(val);
    [pill.textLabel sizeToFit];
    CGSize ts = pill.textLabel.bounds.size;
    CGFloat gap = round(4.0 * k);
    CGFloat h = MAX(dotD, ceil(ts.height));
    pill.dotView.frame = CGRectMake(0, round((h - dotD) / 2.0), dotD, dotD);
    pill.textLabel.frame = CGRectMake(dotD + gap, round((h - ts.height) / 2.0), ceil(ts.width), ceil(ts.height));
    return CGSizeMake(dotD + gap + ceil(ts.width), h);
}

static CGFloat DMMemMonLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *timeFont, CGFloat k) {
    DMMemMenuPillView *pill = objc_getAssociatedObject(fg, kMemMenuIconKey);
    UIButton *btn = objc_getAssociatedObject(fg, kMemMenuButtonKey);
    BOOL show = gMemMenuBarOn && !DMMemMonSkipped() && left < CGFLOAT_MAX;
    if (!show) {
        if (pill) pill.hidden = YES;
        if (btn) btn.hidden = YES;
        return left;
    }
    if (!pill) {
        pill = [[DMMemMenuPillView alloc] initWithFrame:CGRectZero];
        [fg addSubview:pill];
        objc_setAssociatedObject(fg, kMemMenuIconKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(fg, kMemMenuTextKey, pill.textLabel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMAXButton *mb = [DMAXButton buttonWithType:UIButtonTypeCustom];
        mb.pointerInteractionEnabled = DMButtonPointerEffects();
        mb.accessibilityLabel = @"Memory Monitor";
        mb.axValue = ^NSString *{
            MSBDMemDetailed d = gMemLastDetailed;
            if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
            return [NSString stringWithFormat:@"%s, %@ available", MSBDMemPressureLabel(d.pressure), DMMemFmtBytes(d.available)];
        };
        mb.accessibilityHint = @"Opens the Memory Monitor menu.";
        __weak UIButton *weakBtn = mb;
        [mb addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { if (weakBtn) DMOpenMemMenu(weakBtn); }] forControlEvents:UIControlEventTouchUpInside];
        btn = mb;
        [fg addSubview:btn];
        objc_setAssociatedObject(fg, kMemMenuButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGSize sz = DMMemApplyPillState(pill, timeFont ?: [UIFont systemFontOfSize:12.0], k);
    CGFloat w = ceil(sz.width), h = ceil(sz.height);
    left -= 8.0 * k + w;
    BOOL rtl = DMBarRTL(fg);
    pill.frame = DMBarRect(fg, rtl, CGRectMake(left, MSBD_BAR_TOP(fg, midY - h / 2.0), w, h));
    btn.frame = DMBarRect(fg, rtl, CGRectMake(left - 5.0 * k, 0, w + 10.0 * k, DMBarCopyHeight(fg)));
    pill.hidden = btn.hidden = NO;
    [fg bringSubviewToFront:pill];
    [fg bringSubviewToFront:btn];
    return left;
}

static NSArray *DMMemMenuItems(void) {
    MSBDMemDetailed d = gMemLastDetailed;
    if (!gMemHaveDetailed) MSBDMemDetailedNow(&d);
    NSMutableArray *items = [NSMutableArray array];
    NSString *head = [NSString stringWithFormat:@"Memory Pressure: %s (%@ available)",
                      MSBDMemPressureLabel(d.pressure), DMMemFmtBytes(d.available)];
    [items addObject:[[DMRow alloc] initWithTitle:head enabled:NO handler:nil]];
    NSString *sub = [NSString stringWithFormat:@"App %@ · Wired %@ · Compressed %@",
                     DMMemFmtBytes(d.appBytes), DMMemFmtBytes(d.wired), DMMemFmtBytes(d.compressed)];
    DMRow *subRow = [[DMRow alloc] initWithTitle:sub enabled:NO handler:nil];
    subRow.label.font = [UIFont monospacedDigitSystemFontOfSize:MAX(11.0, DMMenuTextPt() - 1.5) weight:UIFontWeightRegular];
    [items addObject:subRow];

    [items addObject:[NSNull null]];
    [items addObject:[[DMWiFiHeaderRow alloc] initWithTitle:@"Using Significant Memory"]];
    NSUInteger count = MIN((NSUInteger)6, gMemTopGroups.count);
    if (count == 0) {
        [items addObject:[[DMRow alloc] initWithTitle:@"Sampling running apps…" enabled:NO handler:nil]];
    } else {
        for (NSUInteger i = 0; i < count; i++) {
            [items addObject:[[DMMemAppMenuRow alloc] initWithGroup:gMemTopGroups[i]]];
        }
    }

    [items addObject:[NSNull null]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Open Activity Monitor…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMActivityMonitorOpen(); })]];
    [items addObject:[[DMRow alloc] initWithTitle:@"Optimize Performance…" enabled:!DMRowsHostLocked() handler:DMCloseThen(^{ DMOpenOptimizePerformanceSettings(); })]];
    return items;
}

static void DMOpenMemMenu(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    DM_FEATURE_MARK("memory-menu");
    DMMemMonTriggerSample(NO);
    NSArray *items = DMMemMenuItems();
    DMPresentMenu(btn, kMemMenuLabelKey, kMemMenuPillKey, items);
    UIView *panel = MSBDCoreOverlayView().subviews.lastObject;
    if (MSBDCoreOverlayView() && panel) {
        gMemPanel = panel;
        DMMemMonScheduleFollow();
    }
}

// ---- Background Sampler ----
static void DMMemMonTriggerSample(BOOL forceWriteSnapshot) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(forceWriteSnapshot); });
        return;
    }
    if (MSBDIsInCtor() || gMemSampling) return;
    gMemSampling = YES;
    if (!gMemSampleQueue) {
        gMemSampleQueue = dispatch_queue_create("com.besiktasliseba.msbd.memmon", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }

    NSSet<NSString *> *vis = nil;
    NSSet<NSString *> *audioBids = nil;
    NSSet<NSString *> *debugBids = nil;
    BOOL inCall = NO;
    NSDictionary<NSNumber *, NSDictionary *> *appMap = DMMemRunningAppsByPid(&vis, &audioBids, &debugBids, &inCall);
    BOOL wantFile = forceWriteSnapshot || DMMemMonLeaseActive();

    dispatch_async(gMemSampleQueue, ^{
        @autoreleasepool {
            MSBDMemDetailed det;
            memset(&det, 0, sizeof(det));
            BOOL ok = MSBDMemDetailedNow(&det);
            NSArray<DMProcInfo *> *rawProcs = DMProcListSnapshot();
            NSMutableArray<MSBDMemProcEntry *> *entries = [NSMutableArray arrayWithCapacity:rawProcs.count];
            NSMutableSet<NSString *> *tracedBids = [NSMutableSet set];
            NSMutableSet<NSNumber *> *askedPids = [NSMutableSet set];
            for (DMProcInfo *p in rawProcs) {
                if (p.ofHiddenApp) continue;   // (neither the memory list nor its alerts name it)
                MSBDMemProcEntry *e = [MSBDMemProcEntry new];
                e.pid = p.pid;
                e.ppid = p.ppid;
                e.footprintBytes = p.footprint > 0 ? p.footprint : p.resident;
                e.name = p.name;
                NSDictionary *appInfo = appMap[@(p.pid)];
                if (appInfo) {
                    e.bundleID = appInfo[@"bundleID"];
                    e.displayName = appInfo[@"displayName"];
                    if (p.isTraced && e.bundleID.length) [tracedBids addObject:e.bundleID];
                }
                e.isSystemCore = [p.name isEqualToString:@"SpringBoard"] || [p.name isEqualToString:@"backboardd"] || [p.name isEqualToString:@"launchd"];
                e.jetsamCoalitionID = MSBDMemReadJetsamCoalitionID(p.pid);
                if (!e.bundleID.length && !e.isSystemCore && p.uid >= 500) {
                    e.hostPid = DMMemHostPidForHelper(p.pid);
                    [askedPids addObject:@(p.pid)];
                }
                [entries addObject:e];
            }
            DMMemHostForgetGone(askedPids);
            NSArray<MSBDMemAppGroup *> *groups = MSBDMemBuildGroups(entries);
            NSSet<NSString *> *tracedSnap = [tracedBids copy];

            dispatch_async(dispatch_get_main_queue(), ^{
                gMemSampling = NO;
                if (gMemSampleAgain) { gMemSampleAgain = NO; dispatch_async(dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(NO); }); }
                if (!gMemHistorySamples) gMemHistorySamples = [NSMutableDictionary dictionary];
                if (!gMemPeakByBundle) gMemPeakByBundle = [NSMutableDictionary dictionary];

                NSMutableSet<NSString *> *seenBids = [NSMutableSet set];
                for (MSBDMemAppGroup *g in groups) {
                    if (!g.bundleID.length) continue;
                    [seenBids addObject:g.bundleID];
                    uint64_t prevPeak = [gMemPeakByBundle[g.bundleID] unsignedLongLongValue];
                    if (g.totalBytes > prevPeak) gMemPeakByBundle[g.bundleID] = @(g.totalBytes);

                    NSMutableArray<NSNumber *> *ring = gMemHistorySamples[g.bundleID];
                    if (!ring) { ring = [NSMutableArray arrayWithCapacity:6]; gMemHistorySamples[g.bundleID] = ring; }
                    [ring addObject:@(g.totalBytes)];
                    if (ring.count > 6) [ring removeObjectAtIndex:0];
                    if (ring.count >= 4) {
                        uint64_t cbuf[6] = {0};
                        NSUInteger rc = MIN((NSUInteger)6, ring.count);
                        for (NSUInteger k = 0; k < rc; k++) cbuf[k] = [ring[k] unsignedLongLongValue];
                        uint64_t delta = 0;
                        g.isClimbing = MSBDMemCheckClimb(cbuf, rc, &delta);
                        g.climbBytes = delta;
                    }
                }
                for (NSString *oldBid in [gMemHistorySamples.allKeys copy]) {
                    if (![seenBids containsObject:oldBid]) [gMemHistorySamples removeObjectForKey:oldBid];
                }

                if (ok) { gMemLastDetailed = det; gMemHaveDetailed = YES; }
                gMemTopGroups = groups;
                DMMemMonRefreshAllBars();

                if (wantFile) {
                    NSMutableArray *appDicts = [NSMutableArray arrayWithCapacity:MIN((NSUInteger)10, groups.count)];
                    for (NSUInteger i = 0; i < MIN((NSUInteger)10, groups.count); i++) {
                        MSBDMemAppGroup *g = groups[i];
                        [appDicts addObject:@{
                            @"bundleID": g.bundleID ?: @"",
                            @"displayName": g.displayName ?: @"App",
                            @"rootPid": @(g.rootPid),
                            @"procCount": @(g.procCount),
                            @"totalBytes": @(g.totalBytes),
                            @"canQuit": @(g.canQuit),
                            @"isClimbing": @(g.isClimbing),
                            @"climbBytes": @(g.climbBytes)
                        }];
                    }
                    NSDictionary *snap = @{
                        @"timestamp": @([[NSDate date] timeIntervalSince1970]),
                        @"total": @(det.total),
                        @"used": @(det.used),
                        @"available": @(det.available),
                        @"appBytes": @(det.appBytes),
                        @"wired": @(det.wired),
                        @"compressed": @(det.compressed),
                        @"pressure": @((int)det.pressure),
                        @"apps": appDicts
                    };
                    dispatch_async(gMemSampleQueue, ^{
                        [[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_MEM_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
                        [snap writeToFile:@MSBD_MEM_SNAP_PATH atomically:YES];
                        notify_post(MSBD_MEM_SNAP_NOTE);
                    });
                }

                NSSet<NSString *> *mergedDebug = tracedSnap.count ? [(debugBids ?: [NSSet set]) setByAddingObjectsFromSet:tracedSnap] : debugBids;
                if (ok) DMMemMonEvaluateAlertsOnMain(det, groups, vis, audioBids, mergedDebug, inCall);
                DMMemMonScheduleFollow();
            });
        }
    });
}

// ---- Timer & Kernel Pressure Lifecycle (Zero at Rest) ----
static void DMMemMonScheduleFollow(void) {
    if (MSBDIsInCtor()) return;
    BOOL skipped = DMMemMonSkipped();
    BOOL lease = !skipped && DMMemMonLeaseActive();
    BOOL panelOpen = !skipped && (gMemPanel != nil && gMemPanel.window != nil);
    BOOL wantPressure = !skipped && (gMemMenuBarOn || gMemWarnOn || gMemAutoQuitOn);

    if (wantPressure && !gMemPressureSource) {
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                                       DISPATCH_MEMORYPRESSURE_NORMAL | DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
                                                       dispatch_get_main_queue());
        if (src) {
            // (iPadOS says each step once. From "short" to "critical" within the tenths of a second a sample takes, the second word fell on the running sample,
            //  which had read "short": neither Auto-Quit nor the banner came, and nothing asked again, 695)
            dispatch_source_set_event_handler(src, ^{ if (gMemSampling) gMemSampleAgain = YES; else DMMemMonTriggerSample(NO); });
            dispatch_resume(src);
            gMemPressureSource = src;
        }
    } else if (!wantPressure && gMemPressureSource) {
        dispatch_source_cancel(gMemPressureSource);
        gMemPressureSource = nil;
    }

    NSTimeInterval wantInterval = 0.0;
    if (lease || panelOpen) wantInterval = 2.0;
    else if (!skipped && gMemMenuBarOn) wantInterval = 5.0;

    if (wantInterval <= 0.0) {
        if (gMemSampleTimer) { [gMemSampleTimer invalidate]; gMemSampleTimer = nil; }
        gMemSampleInterval = 0.0;
        return;
    }
    if (!gMemSampleTimer || fabs(gMemSampleInterval - wantInterval) > 0.1) {
        [gMemSampleTimer invalidate];
        gMemSampleInterval = wantInterval;
        gMemSampleTimer = [NSTimer timerWithTimeInterval:wantInterval repeats:YES block:^(NSTimer *t) {
            if (!DMMemMonLeaseActive() && !(gMemPanel && gMemPanel.window) && !gMemMenuBarOn) {
                DMMemMonScheduleFollow();
                return;
            }
            DMMemMonTriggerSample(NO);
        }];
        gMemSampleTimer.tolerance = wantInterval * 0.2;
        [[NSRunLoop mainRunLoop] addTimer:gMemSampleTimer forMode:NSRunLoopCommonModes];
        DMGateTimer(gMemSampleTimer);
    }
}

static void DMMemMonHandleActionFile(void) {
    NSDictionary *act = [NSDictionary dictionaryWithContentsOfFile:@MSBD_MEM_ACTION_PATH];
    unlink(MSBD_MEM_ACTION_PATH);
    if (![act isKindOfClass:[NSDictionary class]]) return;
    NSString *cmd = act[@"cmd"];
    NSString *bid = act[@"bundleID"];
    if ([cmd isEqualToString:@"quit"] && bid.length) {
        DMCrashNoteUserQuit(bid, 0);
        DMForceQuitBundle(bid);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
    } else if ([cmd isEqualToString:@"relaunch"] && bid.length) {
        DMMemRelaunchBegin(bid, 0);
    } else if ([cmd isEqualToString:@"openActivityMonitor"]) {
        DMActivityMonitorOpen();
    } else if ([cmd isEqualToString:@"clearJetsamHistory"]) {
        gMemJetsamHistory = @[];
        unlink(MSBD_JETSAM_HISTORY_PATH);
        notify_post(MSBD_MEM_SNAP_NOTE);
    }
}

// ---- Advanced Diagnostics, Tweak Resource Breakdown: SpringBoard's side (1.8.9.7) ----
// While Settings > Optimize Performance > Advanced Diagnostics is open it renews its lease (MSBD_DIAG_REQ_NOTE, common/AdvDiag.h) every 2 s;
// only then does SpringBoard walk its own loaded images (common/TweakCostWalk.h: our parts' code and data, resident and dirtied) and read its own
// totals (proc_pid_rusage: physical footprint, CPU time, wakeups), into MSBD_DIAG_COST_PATH, every 2 s -- every 5 s when a walk took longer
// than its 20 ms budget. The lease gone (the page left, Settings killed: 5 s without a renewal): the timer is stopped at its next tick and
// nothing runs (zero at rest). Off the main thread (a utility queue); one walk at a time. Hold switch MSBD_ADVDIAG_SHIPPED: 0 = none of this.
#if MSBD_ADVDIAG_SHIPPED
static NSTimer *gDiagTimer = nil;
static double gDiagEvery = 0;
static BOOL gDiagBusy = NO;
static BOOL DMDiagLeaseActive(void) {
    static int tok = NOTIFY_TOKEN_INVALID;
    if (tok == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_DIAG_REQ_NOTE, &tok) != NOTIFY_STATUS_OK) tok = NOTIFY_TOKEN_INVALID;
    uint64_t ts = 0;
    if (tok != NOTIFY_TOKEN_INVALID) notify_get_state(tok, &ts);
    return MSBDDiagLeaseFresh(ts, (uint64_t)time(NULL)) != 0;
}
static void DMDiagStop(void) { [gDiagTimer invalidate]; gDiagTimer = nil; gDiagEvery = 0; }
// One reading (utility queue): our parts, and SpringBoard's totals with the rates since the reading before (none for the first one).
static NSDictionary *DMDiagCostNow(double *walkMs) {
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    static uint64_t lastCpuNs = 0, lastWake = 0, lastAt = 0; static int lastPid = 0;
    uint64_t t0 = mach_absolute_time();
    MSBDTCPart parts[64];
    int n = MSBDTCWalkSelf(parts, 64);
    uint64_t t1 = mach_absolute_time();
    *walkMs = MSBDMachTicksToNs(t1 - t0, tb.numer, tb.denom) / 1e6;
    NSMutableArray *rows = [NSMutableArray arrayWithCapacity:(NSUInteger)n];
    for (int i = 0; i < n; i++)
        [rows addObject:@{ @"name": [NSString stringWithUTF8String:parts[i].name] ?: @"?", @"kind": @(parts[i].kind), @"resident": @(parts[i].resident),
                           @"dirty": @(parts[i].dirty), @"mapped": @(parts[i].mapped) }];
    NSMutableDictionary *d = [@{ @"time": @((double)time(NULL)), @"pid": @(getpid()), @"walkMs": @(*walkMs), @"parts": rows } mutableCopy];
    struct rusage_info_v2 ri; memset(&ri, 0, sizeof ri);
    if (proc_pid_rusage(getpid(), RUSAGE_INFO_V2, (rusage_info_t *)&ri) == 0) {
        uint64_t cpuNs = MSBDMachTicksToNs(ri.ri_user_time + ri.ri_system_time, tb.numer, tb.denom), wake = ri.ri_pkg_idle_wkups + ri.ri_interrupt_wkups;
        uint64_t at = MSBDMachTicksToNs(t1, tb.numer, tb.denom);
        d[@"footprint"] = @(ri.ri_phys_footprint);
        BOOL prev = lastAt && lastPid == getpid();
        d[@"cpu"] = @(prev ? MSBDProcCPUPercent(lastCpuNs, cpuNs, at - lastAt) : -1.0);   // (% of one core, as Activity Monitor)
        d[@"wakeups"] = @(prev ? MSBDTCRatePerSec(lastWake, wake, at - lastAt) : -1.0);   // (per second)
        lastCpuNs = cpuNs; lastWake = wake; lastAt = at; lastPid = getpid();
    }
    return d;
}
static void DMDiagSchedule(double every);
static void DMDiagTick(void) {
    if (!DMDiagLeaseActive()) { DMDiagStop(); return; }
    if (gDiagBusy) return;
    gDiagBusy = YES;
    static dispatch_queue_t q;
    if (!q) q = dispatch_queue_create("com.besiktasliseba.msbd.diag", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    dispatch_async(q, ^{
        @autoreleasepool {
            double ms = 0;
            NSDictionary *d = DMDiagCostNow(&ms);
            [[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_ADVDIAG_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
            [d writeToFile:@MSBD_DIAG_COST_PATH atomically:YES];
            dispatch_async(dispatch_get_main_queue(), ^{
                gDiagBusy = NO;
                if (DMDiagLeaseActive()) DMDiagSchedule(MSBDTCNextInterval(ms)); else DMDiagStop();
            });
        }
    });
}
static void DMDiagSchedule(double every) {
    if (gDiagTimer && fabs(gDiagEvery - every) < 0.1) return;
    [gDiagTimer invalidate];
    gDiagEvery = every;
    gDiagTimer = [NSTimer timerWithTimeInterval:every repeats:YES block:^(NSTimer *t) { DMDiagTick(); }];
    gDiagTimer.tolerance = every * 0.2;
    [[NSRunLoop mainRunLoop] addTimer:gDiagTimer forMode:NSRunLoopCommonModes];
}
static void DMDiagEnsureIPC(void) {
    static int tok = NOTIFY_TOKEN_INVALID;
    if (tok != NOTIFY_TOKEN_INVALID) return;
    notify_register_dispatch(MSBD_DIAG_REQ_NOTE, &tok, dispatch_get_main_queue(), ^(int t) {
        DM_FEATURE_MARK("advanced-diagnostics");
        if (DMDiagLeaseActive()) DMDiagTick(); else DMDiagStop();   // (the page posts at open -- a reading at once -- and when it lets go)
    });
}
#else
static inline void DMDiagEnsureIPC(void) { }
#endif

static void DMMemMonEnsureIPC(void) {
    if (gMemIPCReady || MSBDIsInCtor()) return;
    gMemIPCReady = YES;
    static int reqTok = NOTIFY_TOKEN_INVALID, actTok = NOTIFY_TOKEN_INVALID;
    notify_register_dispatch(MSBD_MEM_REQ_NOTE, &reqTok, dispatch_get_main_queue(), ^(int t) {
        DMMemMonScheduleFollow();
        if (DMMemMonLeaseActive()) DMMemMonTriggerSample(YES);
    });
    notify_register_dispatch(MSBD_MEM_ACTION_NOTE, &actTok, dispatch_get_main_queue(), ^(int t) {
        DMMemMonHandleActionFile();
    });
    DMDiagEnsureIPC();
}

static void DMMemMonLoadPrefs(void) {
    BOOL menuOn = NO, warnOn = NO, autoQuitOn = NO;
    NSString *style = @"dot_avail";
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_MENU_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) menuOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_STYLE_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFStringGetTypeID()) style = [(__bridge NSString *)v copy]; CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_WARN_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) warnOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_AUTOQUIT_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) autoQuitOn = CFBooleanGetValue(v); CFRelease(v); }
    v = CFPreferencesCopyValue(CFSTR(MSBD_MEM_ALLOW_PREF_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSMutableSet<NSString *> *allow = [NSMutableSet set];
    if (v && CFGetTypeID(v) == CFArrayGetTypeID()) {
        for (id item in (__bridge NSArray *)v) if ([item isKindOfClass:[NSString class]]) [allow addObject:item];
    }
    if (v) CFRelease(v);

    BOOL changed = (menuOn != gMemMenuBarOn) || ![style isEqualToString:gMemMenuBarStyle] || (warnOn != gMemWarnOn) || (autoQuitOn != gMemAutoQuitOn);
    gMemMenuBarOn = menuOn;
    gMemMenuBarStyle = style ?: @"dot_avail";
    gMemWarnOn = warnOn;
    gMemAutoQuitOn = autoQuitOn;
    gMemAllowlist = allow;

    if (MSBDIsInCtor()) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DMMemMonEnsureIPC();
            DMMemMonScheduleFollow();
            if (gMemMenuBarOn) DMMemMonTriggerSample(NO);
        });
        return;
    }
    DMMemMonEnsureIPC();
    DMMemMonScheduleFollow();
    if (changed) {
        DMMemMonRefreshAllBars();
        if (gMemMenuBarOn) DMMemMonTriggerSample(NO);
    }
}

// Relaunch (the Memory menu's row, Optimize Performance's page) is a whole quit, then an open, in that order (QuitPurge.h MSBDRelaunchNextStep):
// the app is opened again only when its process has ended AND its window engine has no window of it any more. It was opened 0.18 s after the
// process ended, whatever was left of the quit: the force quit's second switcher removal (0.6 s after the kill) then took the new instance's scene
// away -- the relaunched app quit again with the other window of its stage (Stage Manager, iPadOS 18.5), and with Aerial 5 SpringBoard aborted
// when Aerial let go of the new window's scene host (iPadOS 15.6.1). The removal is now the quit instance's own (StatusBar.x
// DMQuitActsOn; DMOpenApp ends the quit, DMQuitOpenedAgain), and the open waits for the old window: seen gone by the window watcher's
// tick (DMMemRelaunchTick, nothing to do unless a relaunch waits), not after a time.
static NSMutableDictionary<NSString *, NSNumber *> *gMemRelaunchWaiting = nil;   // app -> since when its relaunch waits for its old window to go
// An app opened again before the end of its quit is over (QuitPurge.h MSBDOpenWaitsForEnd): the open is kept and run once by the same
// step, in Relaunch's place. app -> the open, the last one asked for.
static NSMutableDictionary<NSString *, dispatch_block_t> *gMemOpenHeld = nil;
MSBD_INTERNAL BOOL MSBDMemoryOpenIsHeld(NSString *bid);
MSBD_INTERNAL BOOL MSBDMemoryHoldOpen(NSString *bid, dispatch_block_t open) {   // NO: nothing of a quit is under way, open it now
    BOOL waitsForWindow = gMemRelaunchWaiting[bid] != nil;   // (its process has ended; the open kept for it, or Relaunch's own, still waits for the old window: one open)
    if ((!DMAppIsEnding(bid) && !waitsForWindow) || DMTestFlag("/tmp/msb-noopenhold")) return NO;   // (debug switch: opened at once, as before 1.9.5)
    if (!gMemOpenHeld) gMemOpenHeld = [NSMutableDictionary dictionary];
    dispatch_block_t kept = [open copy];
    gMemOpenHeld[bid] = kept;
    __weak dispatch_block_t still = kept;   // (its end does not come within kMSBDEndGiveUpS: given up, and let go here, with the answer a link's sender waits for)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((kMSBDEndGiveUpS + 0.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        dispatch_block_t k = still;
        if (k && gMemOpenHeld[bid] == k && !MSBDMemoryOpenIsHeld(bid)) [gMemOpenHeld removeObjectForKey:bid];
    });
    DMLog([NSString stringWithFormat:@"[action] %@ opened again while its quit still ends (process %d): opened once that is over", bid, DMAppEndingPid(bid)]);
    return YES;
}
MSBD_INTERNAL BOOL MSBDMemoryOpenIsHeld(NSString *bid) { return bid.length && gMemOpenHeld[bid] && (DMAppIsEnding(bid) || gMemRelaunchWaiting[bid]); }
// The same with Stage Manager, Zetsu and without a window engine: the icon tapped (with Zetsu: a window asked for) while the app's quit still ends went
// to the process that was ending, and nothing opened (iPadOS 16.6, Stage Manager: 13 of 30 taps in the first second after Command-Q). Not with
// MilkyWay4: it keeps the window of an app that has ended, and nobody has counted there. The one place to switch it off: return NO here (debug switch
// /tmp/msb-nolaunchwait).
MSBD_INTERNAL BOOL MSBDMemoryLaunchWaits(NSString *bid) {
    if (!bid.length || DMActiveEngine() == DMEngineMilkyWay || DMTestFlag("/tmp/msb-nolaunchwait")) return NO;
    return DMAppIsEnding(bid) || gMemRelaunchWaiting[bid] != nil;
}
MSBD_INTERNAL BOOL MSBDMemoryHoldLaunch(NSString *bid, dispatch_block_t open) { return MSBDMemoryLaunchWaits(bid) && MSBDMemoryHoldOpen(bid, open); }
// A quit that was put off never came (Stage Manager kept its strip, Guided Access began): no Relaunch waits for that end. The open kept for it, nil: none.
MSBD_INTERNAL dispatch_block_t MSBDMemoryQuitCalledOff(NSString *bid) {
    dispatch_block_t held = gMemOpenHeld[bid];
    [gMemOpenHeld removeObjectForKey:bid];
    [gMemRelaunchWaiting removeObjectForKey:bid];
    [gMemPendingRelaunch removeObjectsForKeys:@[bid, [@"quit|" stringByAppendingString:bid]]];
    return held;
}
MSBD_INTERNAL void MSBDMemoryForgetHeldOpen(NSString *bid) {   // (and its wait for the old window, else the app just quit again opened by itself)
    if (gMemOpenHeld[bid]) [gMemRelaunchWaiting removeObjectForKey:bid];
    [gMemOpenHeld removeObjectForKey:bid];
    // (every quit by us comes through here as it begins. The first one after Relaunch was asked for is Relaunch's own, put off by an open menu or not,
    //  and noted beside it under "quit|<app>"; a later one is the user's, who quit the app while it still ended: it stays quit)
    if (gMemPendingRelaunch[bid]) {
        NSString *own = [@"quit|" stringByAppendingString:bid]; NSNumber *began = gMemPendingRelaunch[own];
        if (!began) gMemPendingRelaunch[own] = @(CACurrentMediaTime());
        else if (CACurrentMediaTime() - began.doubleValue > 0.1) {   // (one quit comes twice, in the same moment: DMQuitNoteInstance)
            [gMemPendingRelaunch removeObjectsForKeys:@[bid, own]];
            DMLog([NSString stringWithFormat:@"[memory] %@ quit again while its relaunch waited for its end: it stays quit", bid]);
        }
    }
}
// Stage Manager: the last window on an extended display goes with that display's empty desktop (DMSMTVEmptyFirst), a transition of 0.7 to 0.9 s the app's
// process does not wait for. Until it is over that window still counts as on its stage: an open done then "brought it forward", and nothing opened
// (16.6: tapped 0.05 s after Command-Q, the kept open ran 0.06 to 0.08 s before the empty desktop was there, 3 of 4 lost). At most 3 s after the quit
// (DMAppQuitRecently). Debug switch /tmp/msb-notvemptyhold: not waited for, as before.
static BOOL DMMemLastWindowStillGoes(NSString *bid) {
    return MSBDWin_DMAppQuitRecently(bid) && MSBDStage_DMSMTVEmptyAwaited(bid) && !DMTestFlag("/tmp/msb-notvemptyhold");
}
static BOOL DMMemEngineWindowLeft(NSString *bid) {   // a window of the app still in its engine's list: closing or not, on any desktop
    for (UIView *st in DMAerialStagesAll()) if ([DMStageBundle(st) isEqualToString:bid]) return YES;
    return DMMemLastWindowStillGoes(bid);
}
// exitSeen: SpringBoard's exit callback for the app came (the process has ended, whatever its record still says); NO: asked now.
static void DMMemRelaunchStep(NSString *bid, BOOL exitSeen) {
    if (!bid.length) return;
    NSNumber *since = gMemRelaunchWaiting[bid];
    if (since && CACurrentMediaTime() - since.doubleValue > 10.0) {   // (a window that never went, or a watcher that slept: given up, the app stays quit)
        [gMemRelaunchWaiting removeObjectForKey:bid];
        [gMemOpenHeld removeObjectForKey:bid];
        DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its old window had not gone after 10 s: not opened again", bid]);
        return;
    }
    MSBDRelaunchStep step = MSBDRelaunchNextStep(exitSeen || DMAppPid(bid) == 0, DMMemEngineWindowLeft(bid));
    if (step == MSBDRelaunchWaitsForExit) {   // (no exit seen and still running -- its quit was refused or put off: nothing is opened over it)
        [gMemRelaunchWaiting removeObjectForKey:bid];
        DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: the app has not ended: left as it is", bid]);
        return;
    }
    if (step == MSBDRelaunchWaitsForWindow) {
        if (!gMemRelaunchWaiting) gMemRelaunchWaiting = [NSMutableDictionary dictionary];
        if (!since) {
            gMemRelaunchWaiting[bid] = @(CACurrentMediaTime());
            DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its process has ended, its old window is still closing: opened once that has gone", bid]);
        }
        return;
    }
    dispatch_block_t held = gMemOpenHeld[bid];
    [gMemOpenHeld removeObjectForKey:bid];
    [gMemRelaunchWaiting removeObjectForKey:bid];
    DMAppEndOver(bid, DMAppEndingPid(bid));
    DMLog([NSString stringWithFormat:@"[memory] relaunch of %@: its quit is over (process ended, no window of it left): opened again", bid]);
    if (held) { DMPrewarmQuitClear(bid); held(); return; }   // (the user's own open: at its place; the quit ends here for it, as in DMOpenApp)
    DMOpenApp(bid);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemMonTriggerSample(YES); });
}
static void DMMemRelaunchTick(void) {   // (the window watcher's tick, StatusBar.x DMSyncWindowsForLibraryBody)
    if (!gMemRelaunchWaiting.count) return;
    for (NSString *b in gMemRelaunchWaiting.allKeys) DMMemRelaunchStep(b, YES);   // (they wait here only after their process ended)
}
// No exit was seen yet: the app was not running, its quit was refused or put off, or it takes its time to end. While it runs its exit is waited for, up
// to 10 s as for its window (up to 1.9.5 the relaunch was given up after 2.2 s: an app that needed longer was quit and stayed quit); then the same
// ordered step decides. Not when its quit has not even begun by then (refused, MSBDMemoryForgetHeldOpen): an end for another reason is not Relaunch's.
static void DMMemRelaunchLook(NSString *bid, NSNumber *asked, int was, double after) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (![gMemPendingRelaunch[bid] isEqual:asked]) return;   // (its exit was seen, it was asked for once more -- that one looks --, or the user quit it)
        NSString *own = [@"quit|" stringByAppendingString:bid];
        int pid = DMAppPid(bid);
        if (pid && pid != was) { [gMemPendingRelaunch removeObjectForKey:bid]; [gMemPendingRelaunch removeObjectForKey:own]; return; }   // (the user has opened it again already)
        if (pid && gMemPendingRelaunch[own] && CACurrentMediaTime() - asked.doubleValue < 10.0) { DMMemRelaunchLook(bid, asked, was, 1.0); return; }
        [gMemPendingRelaunch removeObjectForKey:bid]; [gMemPendingRelaunch removeObjectForKey:own];
        DMMemRelaunchStep(bid, NO);
    });
}
static void DMMemRelaunchBegin(NSString *bid, int pid) {
    if (!bid.length) return;
    if (!gMemPendingRelaunch) gMemPendingRelaunch = [NSMutableDictionary dictionary];
    NSNumber *asked = @(CACurrentMediaTime());
    gMemPendingRelaunch[bid] = asked;
    [gMemPendingRelaunch removeObjectForKey:[@"quit|" stringByAppendingString:bid]];   // (its own quit is still to come)
    int was = DMAppPid(bid);
    DMCrashNoteUserQuit(bid, pid);
    DMForceQuitBundle(bid);
    DMMemRelaunchLook(bid, asked, was, 2.2);
}

// SpringBoard heard that an app's process has ended. A Relaunch, or an open kept for this end, goes on once the window engine had its turn with it.
// Returns YES for Relaunch's quit: not an end for the memory history.
static void DMMemEndSettled(NSString *bid, int ending, BOOL relaunch) {
    if (!relaunch && ending && !gMemOpenHeld[bid] && DMAppIsEnding(bid) && DMActiveEngine() != DMEngineMilkyWay && DMMemEngineWindowLeft(bid)) {
        // (the engine still lets the old window go, Aerial 0.36 s after the end in the iPad's log: a click until then is kept, not lost on a window that goes.
        //  kMSBDEndGiveUpS ends it, as every wait for an end)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMMemEndSettled(bid, ending, NO); });
        return;
    }
    DMAppEndOver(bid, ending);
    if (relaunch || gMemOpenHeld[bid]) DMMemRelaunchStep(bid, YES);
}
static BOOL DMMemEndHeard(NSString *bid) {
    BOOL relaunch = gMemPendingRelaunch[bid] != nil;
    int ending = DMAppEndingPid(bid);   // (0: not the user's quit)
    if (relaunch) [gMemPendingRelaunch removeObjectsForKeys:@[bid, [@"quit|" stringByAppendingString:bid]]];
    if (relaunch || ending) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDEndSettleS * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMMemEndSettled(bid, ending, relaunch);
    });
    return relaunch;
}

// Called from DMSharedAppDidExit in SwitcherExitKind.
static void DMMemMonNoteAppExit(SBApplication *app, NSString *bid, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit) {
    if (!bid.length) return;
    if (DMMemEndHeard(bid)) return;   // (a pending Relaunch goes on, the old process has exited cleanly)
    BOOL wasUserOpened = MSBDCoreWasAppOpenedByUser(bid);
    NSString *reason = MSBDJetsamReasonString(domain, code, wasVoluntaryQuit, wasUserOpened);
    if (!reason) return;
    NSString *appName = [DMCall(app, @"displayName") isKindOfClass:[NSString class]] ? DMCall(app, @"displayName") : bid;
    uint64_t peak = [gMemPeakByBundle[bid] unsignedLongLongValue];
    [gMemPeakByBundle removeObjectForKey:bid];

    if (!gMemJetsamHistory) {
        NSArray *disk = [NSArray arrayWithContentsOfFile:@MSBD_JETSAM_HISTORY_PATH];
        gMemJetsamHistory = [disk isKindOfClass:[NSArray class]] ? disk : @[];
    }
    gMemJetsamHistory = MSBDJetsamAppendHistory(gMemJetsamHistory, bid, appName, domain, code, wasVoluntaryQuit, wasUserOpened, peak, [[NSDate date] timeIntervalSince1970]);
    NSArray *toSave = [gMemJetsamHistory copy];
    if (!gMemSampleQueue) {
        gMemSampleQueue = dispatch_queue_create("com.besiktasliseba.msbd.memmon", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    dispatch_async(gMemSampleQueue, ^{
        [[NSFileManager defaultManager] createDirectoryAtPath:@MSBD_MEM_CACHE_DIR withIntermediateDirectories:YES attributes:nil error:nil];
        [toSave writeToFile:@MSBD_JETSAM_HISTORY_PATH atomically:YES];
        if (DMMemMonLeaseActive()) notify_post(MSBD_MEM_SNAP_NOTE);
    });
}

// ==== AppLibraryApps & ActMonDock (merged from statusbar/AppLibraryApps.h + ActMonDock.h) ====
// AppLibraryApps.h -- Activity Monitor in the App Library (1.7.2 item 1, KT 30 Oct: "an actual app, like Finder, inside the App Library": an icon in
// its Utilities category and in its search; a tap opens our Activity Monitor window). Included into StatusBar.x after ActivityMonitor.h.
// Finder is an app in the Dock only by our own drawing (dock/FinderIcon.m: a view of ours in the Dock's platter, not one of SpringBoard's icons). The
// App Library has no room for a view of ours: it shows SpringBoard's own icons (SBIcon). So Activity Monitor is one of those -- a leaf icon of a class
// made here at run time from SpringBoard's SBLeafIcon (DMALIconClass): its name, a picture drawn here as Finder's face is, and a launch that opens the
// window. It is never put in the icon model, so nothing of it is saved with the Home Screen's layout, and with the tweak off it is simply not there.
// How the App Library takes it (read on iPadOS 16.7.7 and 17.5.1, the same classes on 15.7.2 from its headers; 18 to check):
//  - categories: the App Library turns its category map (SBHLibraryCategoryMap: category -> app identifiers, iPadOS's own app categories) into its
//    category folders in -[SBHLibraryCategoriesFolderDataSource reloadDataSourceUsingIcons:categoryMap:], with the icon model's leaf icons. Our icon
//    joins that set and its identifier the Utilities category (prediction category 1010 or 6002, below) right after the three apps the category
//    shows large, so its tile shows it too (DMALReload);
//  - search: the search list (SBHIconLibraryTableViewController -iconLibrary:hasUpdatedQueryResult:, main thread) takes every result of iPadOS's
//    query engine (Spotlight). Ours is added to a result whose search text matches its name -- the query's own predicate decides, as for Apple's
//    apps --: in the A-Z list of the empty search under its letter (the result's own collation: main thread only, it asserts the main queue; never a
//    result made anew for the empty search: 18.5 hydrates that one off the main queue and asserts it), in a
//    search's list sorted by the query's own comparator, and to the "No Results" one (which comes without its query: the list's own current one)
//    (DMALResults); whether ours is there follows the search field's text, also when the engine's answer for a new text is unchanged and so never
//    reaches the list (DMALEngineAnswered, 1.7.3 item 13);
//  - its icon view: its own Haptic Touch menu (Open, Add to Dock / Keep in Dock / Remove from Dock) and a drag into the Dock only (1.7.3:
//    ActMonDock.h -- nothing to delete or share, and no place on the Home Screen's pages or in a folder: it lives in the App Library, and the Dock
//    if added, or while its window is open: 1.7.7).
// Settings > Status Bar > Activity Monitor > Show in App Library (activityMonitorInLibrary, on unless switched off): DMALApplyPref.
// 1.7.5 item 7: Activity Monitor is an app icon an icon theme can change, like any app's (common/IconTheme.h): its class comes from SpringBoard's
// SBApplicationIcon -- the class a theme engine themes (SnowBoard: by -applicationBundleID, com.besiktasliseba.macstatusbar.activitymonitor) --
// and overrides no image method; its picture is our drawing, given by a data source as an app's own icon. Where that chain is not as read
// (iPadOS 18, ...) it stays the SBLeafIcon of before with its own picture methods.
#define kDMALActMonIdentifier @"com.besiktasliseba.macstatusbar.activitymonitor"
#define kDMALActMonName @"Activity Monitor"
// iPadOS's prediction category of "Utilities": the App Library's own group 1010 (16.7.7 and 17.5.1), or the App Store's genre 6002 where a
// category is the genre itself (17.5.1 lists Social as the genre 6005, 16.7.7 as the group 1001). Neither there: the category Clock is in.
static const unsigned long long kDMALUtilitiesGroup = 1010, kDMALUtilitiesGenre = 6002;
typedef struct { CGSize size; double scale; double continuousCornerRadius; } DMALIconImageInfo;   // (SpringBoard's SBIconImageInfo, by its encoding)
static BOOL gDMALOn = NO;
static BOOL gDMALThemable = NO;   // (1.7.5: the icon is an SBApplicationIcon with our data source -- see IconTheme.h)
static Class gDMALIconClass;
static id gDMALIcon;
static __weak id gDMALDataSource;   // (the App Library's categories, last seen: reloaded when the switch changes)

// ---- the picture: an activity graph -- a dark tile, a faint grid, a green line with a soft glow over a light fill (drawn here, no image file) ----
static UIImage *DMALActMonImage(CGSize size, double scale, double radius) {
    if (!(size.width >= 4.0) || !(size.height >= 4.0) || !isfinite(size.width) || !isfinite(size.height)) return nil;
    static NSCache *cache; static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = MSBDMakeBoundedCache(16, 1024 * 1024); });
    NSString *key = [NSString stringWithFormat:@"%.1f %.1f %.1f %.2f", size.width, size.height, scale, radius];
    UIImage *hit = [cache objectForKey:key];
    if (hit) return hit;
    CGFloat sc = scale > 0.5 && scale < 5.0 ? (CGFloat)scale : [UIScreen mainScreen].scale;
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat(sc, NO);
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        CGFloat w = size.width, h = size.height, s = MIN(w, h);
        CGRect tile = CGRectMake((w - s) / 2.0, (h - s) / 2.0, s, s);
        CGPoint (^P)(CGFloat, CGFloat) = ^CGPoint(CGFloat x, CGFloat y) { return CGPointMake(CGRectGetMinX(tile) + s * x, CGRectGetMinY(tile) + s * y); };
        CGContextSaveGState(c);
        if (radius > 0.0) [[UIBezierPath bezierPathWithRoundedRect:tile cornerRadius:MIN(radius, s / 2.0)] addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat back[] = { 0.20, 0.21, 0.23, 1,   0.04, 0.04, 0.05, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(cs, back, NULL, 2);
        CGContextDrawLinearGradient(c, g, P(0, 0), P(0, 1), 0);
        CGGradientRelease(g);
        // the grid: three rows and five columns of hairlines
        CGContextSetLineWidth(c, MAX(0.5, s * 0.008));
        [[UIColor colorWithWhite:1.0 alpha:0.10] setStroke];
        for (int i = 1; i <= 3; i++) { CGContextMoveToPoint(c, P(0.08, 0).x, P(0, 0.2 + 0.2 * i).y); CGContextAddLineToPoint(c, P(0.92, 0).x, P(0, 0.2 + 0.2 * i).y); }
        for (int i = 1; i <= 4; i++) { CGContextMoveToPoint(c, P(0.08 + 0.168 * i, 0).x, P(0, 0.22).y); CGContextAddLineToPoint(c, P(0.08 + 0.168 * i, 0).x, P(0, 0.82).y); }
        CGContextStrokePath(c);
        // the line: a CPU graph, left to right
        static const CGFloat pts[][2] = { {0.08, 0.64}, {0.19, 0.64}, {0.26, 0.44}, {0.32, 0.70}, {0.40, 0.30}, {0.48, 0.60}, {0.55, 0.52}, {0.62, 0.67},
                                          {0.70, 0.38}, {0.78, 0.57}, {0.92, 0.57} };
        UIBezierPath *line = [UIBezierPath bezierPath];
        for (size_t i = 0; i < sizeof(pts) / sizeof(pts[0]); i++) { if (i == 0) [line moveToPoint:P(pts[i][0], pts[i][1])]; else [line addLineToPoint:P(pts[i][0], pts[i][1])]; }
        UIBezierPath *fill = [line copy];
        [fill addLineToPoint:P(0.92, 0.82)]; [fill addLineToPoint:P(0.08, 0.82)]; [fill closePath];
        CGContextSaveGState(c);
        [fill addClip];
        CGFloat green[] = { 0.20, 0.84, 0.36, 0.34,   0.20, 0.84, 0.36, 0.0 };
        g = CGGradientCreateWithColorComponents(cs, green, NULL, 2);
        CGContextDrawLinearGradient(c, g, P(0, 0.30), P(0, 0.82), 0);
        CGGradientRelease(g);
        CGContextRestoreGState(c);
        UIColor *lineColor = [UIColor colorWithRed:0.25 green:0.90 blue:0.40 alpha:1];
        line.lineWidth = MAX(1.0, s * 0.045); line.lineJoinStyle = kCGLineJoinRound; line.lineCapStyle = kCGLineCapRound;
        CGContextSetShadowWithColor(c, CGSizeZero, s * 0.05, [lineColor colorWithAlphaComponent:0.8].CGColor);
        [lineColor setStroke];
        [line stroke];
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(c);
    }];
    if (img) [cache setObject:img forKey:key cost:MSBDImageByteCost(img)];
    return img;
}

// ---- the icon: SpringBoard's SBLeafIcon with our name, picture and launch (a class made at run time, each method only where SBLeafIcon has it in
// the shape it is written for) ----
static void DMALOpen(id location);
static id DMALName(id self, SEL _cmd, id location) { return kDMALActMonName; }
static id DMALName0(id self, SEL _cmd) { return kDMALActMonName; }
static id DMALImage(id self, SEL _cmd, DMALIconImageInfo info) { return DMALActMonImage(info.size, info.scale, info.continuousCornerRadius); }
static id DMALUnmasked(id self, SEL _cmd, DMALIconImageInfo info) { return DMALActMonImage(info.size, info.scale, 0.0); }
static BOOL DMALYes(id self, SEL _cmd) { return YES; }
static BOOL DMALNo(id self, SEL _cmd) { return NO; }
static id DMALNil(id self, SEL _cmd) { return nil; }
static long long DMALZero(id self, SEL _cmd) { return 0; }
static id DMALEmpty(id self, SEL _cmd) { return @[]; }
static id DMALIdent(id self, SEL _cmd) { return kDMALActMonIdentifier; }
static id DMALFilterStrings(id self, SEL _cmd) { return @[kDMALActMonName]; }
static void DMALLaunch(id self, SEL _cmd, id location, id context) { DMALOpen(location); }
static BOOL DMALPerformLaunch(id self, SEL _cmd, id location, id context) { DMALOpen(location); return YES; }
static BOOL DMALAddMethod(Class c, Class from, NSString *sel, NSString *types, IMP imp) {
    Method m = class_getInstanceMethod(from, NSSelectorFromString(sel));
    if (!m || ![DMMSWBareTypes(method_getTypeEncoding(m)) isEqualToString:types]) return NO;
    return class_addMethod(c, NSSelectorFromString(sel), imp, method_getTypeEncoding(m));
}
static Class DMALIconClass(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class leaf = objc_getClass("SBLeafIcon");
        if (!DMMSWHasMethod(leaf, @"initWithLeafIdentifier:applicationBundleID:", @"@@:@@") || !DMMSWHasMethod(leaf, @"displayNameForLocation:", @"@@:@")) {
            DMLog(@"[applib] SBLeafIcon is not as read here: Activity Monitor stays out of the App Library"); return;
        }
        BOOL themable = MSBDIconThemeShapeOK();   // (1.7.5: the app icon class a theme engine sees, its picture from our data source -- shapes only
                                                  //  here, in the constructor; the probe runs before the first icon is made, DMALIcon)
        Class base = themable ? objc_getClass("SBApplicationIcon") : leaf;
        Class c = objc_allocateClassPair(base, "DMALActivityMonitorIcon", 0);
        if (!c) return;
        leaf = base;   // (the methods below are read and replaced on the class it comes from: the leaf icon's, inherited)
        NSString *img = @"@@:{SBIconImageInfo={CGSize=dd}dd}";
        int launches = 0, images = 0;
        DMALAddMethod(c, leaf, @"displayNameForLocation:", @"@@:@", (IMP)DMALName);
        DMALAddMethod(c, leaf, @"displayName", @"@@:", (IMP)DMALName0);
        DMALAddMethod(c, leaf, @"iconLibraryQueryingAlphaSortString", @"@@:", (IMP)DMALName0);
        DMALAddMethod(c, leaf, @"iconLibraryQueryingFilterStrings", @"@@:", (IMP)DMALFilterStrings);
        DMALAddMethod(c, leaf, @"_sbhIconLibraryCollationString", @"@@:", (IMP)DMALName0);
        if (!themable) {   // (its own picture methods: SpringBoard's chain is not as read here)
            images += DMALAddMethod(c, leaf, @"iconImageWithInfo:", img, (IMP)DMALImage);
            images += DMALAddMethod(c, leaf, @"generateIconImageWithInfo:", img, (IMP)DMALImage);
            DMALAddMethod(c, leaf, @"genericIconImageWithInfo:", img, (IMP)DMALImage);
            DMALAddMethod(c, leaf, @"unmaskedIconImageWithInfo:", img, (IMP)DMALUnmasked);
        } else images = 1;   // (the picture: our data source, DMALIcon)
        DMALAddMethod(c, leaf, @"iconImageCacheIdentifier", @"@@:", (IMP)DMALIdent);
        launches += DMALAddMethod(c, leaf, @"launchFromLocation:context:", @"v@:@@", (IMP)DMALLaunch);   // (16; 17 still has it, 18: to check)
        launches += DMALAddMethod(c, leaf, @"performLaunchFromLocation:context:", @"B@:@@", (IMP)DMALPerformLaunch);   // (17)
        DMALAddMethod(c, leaf, @"isLaunchEnabled", @"B@:", (IMP)DMALYes);
        for (NSString *n in @[@"isUninstallSupported", @"canBeAddedToMultiItemDrag", @"canBeAddedToSubfolder", @"canReceiveGrabbedIcon", @"canBeReceivedByIcon", @"isTimedOut", @"isProgressPaused"])
            DMALAddMethod(c, leaf, n, @"B@:", (IMP)DMALNo);
        DMALAddMethod(c, leaf, @"badgeNumberOrString", @"@@:", (IMP)DMALNil);
        DMALAddMethod(c, leaf, @"labelAccessoryType", @"q@:", (IMP)DMALZero);
        DMALAddMethod(c, leaf, @"progressState", @"q@:", (IMP)DMALZero);
        DMALAddMethod(c, leaf, @"iTunesCategoriesOrderedByRelevancy", @"@@:", (IMP)DMALEmpty);
        if (!images || !launches) { DMLog([NSString stringWithFormat:@"[applib] SBLeafIcon has no picture (%d) or launch (%d) method as read here: Activity Monitor stays out of the App Library", images, launches]); return; }
        if (themable) MSBDIconThemeAppOverrides(c, base);   // (an app icon without an app: -application nil, not "an application icon" for SpringBoard)
        objc_registerClassPair(c);
        gDMALIconClass = c;
        gDMALThemable = themable;
        DMLog([NSString stringWithFormat:@"[applib] Activity Monitor's icon: %@ (%@)", NSStringFromClass(base), themable ? @"an app icon an icon theme can change" : @"its own picture methods"]);
    });
    return gDMALIconClass;
}
// SpringBoard's icon chain did not pass the probe after all (IconTheme.h MSBDIconThemeReady): the class gets its own picture methods, as before 1.7.5.
static void DMALThemeOff(void) {
    Class c = gDMALIconClass, from = class_getSuperclass(c);
    NSString *img = @"@@:{SBIconImageInfo={CGSize=dd}dd}";
    DMALAddMethod(c, from, @"iconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"generateIconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"genericIconImageWithInfo:", img, (IMP)DMALImage);
    DMALAddMethod(c, from, @"unmaskedIconImageWithInfo:", img, (IMP)DMALUnmasked);
    gDMALThemable = NO;
    DMLog(@"[applib] Activity Monitor's icon draws its own picture (SpringBoard's icon chain is not as read)");
}
static id DMALIcon(void) {
    if (gDMALIcon || !DMALIconClass()) return gDMALIcon;
    if (gDMALThemable && !MSBDIconThemeReady()) DMALThemeOff();
    // (1.7.5: its bundle identifier is its own identifier -- what a theme names its picture by, and what SpringBoard caches its picture by)
    id icon = ((id (*)(id, SEL, id, id))objc_msgSend)([gDMALIconClass alloc], NSSelectorFromString(@"initWithLeafIdentifier:applicationBundleID:"), kDMALActMonIdentifier, gDMALThemable ? kDMALActMonIdentifier : nil);
    if (icon && gDMALThemable && !MSBDIconAttachSource(icon, MSBDIconActivityMonitor, ^UIImage *(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) { return DMALActMonImage(size, scale, masked ? radius : 0.0); })) {
        DMLog(@"[applib] Activity Monitor's picture source could not be added: it stays out of the App Library"); return nil;
    }
    gDMALIcon = icon;
    if (gDMALIcon) DM_FEATURE_MARK("actmon-app-library");
    return gDMALIcon;
}
static BOOL DMALIsOurs(id icon) { return gDMALIconClass && icon && [icon isKindOfClass:gDMALIconClass]; }

// A tap on it (the category's tile, its expanded list, a search result): the App Library goes, as when an app opens from it, then the window comes.
static BOOL DMAMLocationInDock(id loc);
static void DMALOpen(id location) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMALOpen(location); }); return; }
    if (DMAMLocationInDock(location)) {   // (its icon in the Dock -- kept (1.7.3), or its running entry after the Dock's apps or in its recents (1.7.7): the
                                          //  window comes, or comes forward -- back from the Dock when minimized)
        DM_FEATURE_MARK("actmon-dock-open");
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor opened from the Dock (%@)", location]);
        DMActivityMonitorOpen();
        return;
    }
    DM_FEATURE_MARK("actmon-app-library-open");
    NSString *how = DMLibraryShowCall(NO);
    DMLog([NSString stringWithFormat:@"[applib] Activity Monitor opened from the App Library (%@): the App Library goes (%@), the window comes", location, how ?: @"no call"]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMActivityMonitorOpen(); });
}

// ---- the categories (DMALReload): our identifier in Utilities, our icon among the icons the folders are made from ----
static NSArray *DMALItems(id o) {
    if ([o isKindOfClass:[NSArray class]]) return o;
    if ([o isKindOfClass:[NSOrderedSet class]]) return [o array];
    if ([o respondsToSelector:@selector(allObjects)]) return [o allObjects];
    return @[];
}
static id DMALMapWithOurs(id map) {
    SEL sorted = NSSelectorFromString(@"sortedApplicationIdentifiersForCategoryIdentifier:"), set = NSSelectorFromString(@"setSortedApplicationIdentifiers:forCategoryIdentifier:");
    SEL pidSel = NSSelectorFromString(@"predictionCategoryID");
    if (![map respondsToSelector:sorted]) return nil;
    id utilities = nil, withClock = nil;
    for (id ci in DMALItems(DMCall(map, @"categoryIdentifiers"))) {
        unsigned long long pid = [ci respondsToSelector:pidSel] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(ci, pidSel) : 0;
        if (pid == kDMALUtilitiesGroup || pid == kDMALUtilitiesGenre) { utilities = ci; break; }
        if (withClock || pid < 1000) continue;   // (an app category: not Suggestions (3), Recently Added (4) or the like)
        NSArray *its = ((id (*)(id, SEL, id))objc_msgSend)(map, sorted, ci);
        if ([its isKindOfClass:[NSArray class]] && [its containsObject:@"com.apple.mobiletimer"]) withClock = ci;
    }
    if (!utilities) utilities = withClock;
    if (!utilities) { static BOOL told; if (!told) { told = YES; DMLog(@"[applib] the App Library has no Utilities category in its map: Activity Monitor stays out of the categories"); } return nil; }
    NSArray *apps = ((id (*)(id, SEL, id))objc_msgSend)(map, sorted, utilities);
    if ([apps isKindOfClass:[NSArray class]] && [apps containsObject:kDMALActMonIdentifier]) return map;
    id m = [map respondsToSelector:@selector(mutableCopyWithZone:)] ? [map mutableCopy] : nil;
    if (![m respondsToSelector:set]) return nil;
    NSMutableArray *list = [apps isKindOfClass:[NSArray class]] ? [apps mutableCopy] : [NSMutableArray array];
    [list insertObject:kDMALActMonIdentifier atIndex:MIN((NSUInteger)3, list.count)];   // (after the three the category's tile shows large)
    ((void (*)(id, SEL, id, id))objc_msgSend)(m, set, [list copy], utilities);
    return m;
}
static id (*o_DMALReload)(id, SEL, id, id);
static id DMALReload(id self, SEL _cmd, id icons, id map) {
    gDMALDataSource = self;
    id icon = gDMALOn ? DMALIcon() : nil;
    id withOurs = icon ? DMALMapWithOurs(map) : nil;
    if (withOurs && ([icons isKindOfClass:[NSSet class]] || [icons isKindOfClass:[NSArray class]])) {
        id more = [icons isKindOfClass:[NSSet class]] ? (id)[(NSSet *)icons setByAddingObject:icon] : (id)([(NSArray *)icons containsObject:icon] ? icons : [(NSArray *)icons arrayByAddingObject:icon]);
        if ([icons isKindOfClass:[NSMutableSet class]] || [icons isKindOfClass:[NSMutableArray class]]) more = [more mutableCopy];   // (the same kind it came as)
        static BOOL told; if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[applib] Activity Monitor joins the App Library's Utilities (%lu icons, a %@)", (unsigned long)[icons count], NSStringFromClass([icons class])]); }
        return o_DMALReload(self, _cmd, more, withOurs);
    }
    return o_DMALReload(self, _cmd, icons, map);
}

// ---- the search (DMALResults): ours in a result whose search text matches its name, in its place among the rest ----
static BOOL DMALQueryMatches(id query, id icon) {
    NSString *s = DMCall(query, @"searchString");
    if (![s isKindOfClass:[NSString class]]) s = @"";
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!s.length) return YES;   // (the empty search: the list of every app, A to Z)
    NSPredicate *p = DMCall(query, @"predicate");
    if ([p isKindOfClass:[NSPredicate class]]) {   // (the query's own test, as iPadOS applies it to its icons)
        @try { return [p evaluateWithObject:icon]; } @catch (id e) {}
    }
    // (no predicate to ask: each typed word starts a word of the name, any case and accents)
    NSArray *words = [kDMALActMonName componentsSeparatedByString:@" "];
    for (NSString *t in [s componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]) {
        if (!t.length) continue;
        BOOL hit = NO;
        for (NSString *w in words) if ([w rangeOfString:t options:(MSBDAWSpaceless(t) ? 0 : NSAnchoredSearch) | NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) { hit = YES; break; }   // (no spaces in its script: anywhere in the name)
        if (!hit) return NO;
    }
    return YES;
}
// The A-Z list (a result with a collation, the empty search): the result's own snapshot with our item in its letter's section, in alphabetical
// place there, rebuilt with the same collation and sort -- as iPadOS lists its apps. nil when any part is not as read here.
static id DMALResultCollated(id result, id query, id icon) {
    Class rc = object_getClass(result);
    NSString *full = @"initWithQuery:icons:snapshot:collationStrategy:iconForitemIdentifier:sortMethodology:";
    id collation = DMCall(result, @"collationStrategy");
    NSDiffableDataSourceSnapshot *snap = DMCall(result, @"snapshot");
    Ivar mi = class_getInstanceVariable(rc, "_iconForItemIdentifier");   // (no getter: the result's own map, item -> icon)
    const char *mt = mi ? ivar_getTypeEncoding(mi) : NULL;
    NSDictionary *map = (mt && mt[0] == '@') ? object_getIvar(result, mi) : nil;
    SEL secSel = NSSelectorFromString(@"sectionForObject:collationStringSelector:"), titleSel = NSSelectorFromString(@"titleForSectionIdentifier:");
    if (!collation || ![snap isKindOfClass:[NSDiffableDataSourceSnapshot class]] || ![map isKindOfClass:[NSDictionary class]] || !DMMSWHasMethod(rc, full, @"@@:@@@@@Q")
        || ![collation respondsToSelector:secSel] || ![result respondsToSelector:titleSel]) return nil;
    SEL key = NSSelectorFromString(@"_sbhIconLibraryCollationString");
    if (![icon respondsToSelector:key] || ![NSThread isMainThread]) return nil;   // (the collation asserts the main queue: 16.7.7 crashed when asked on the engine's)
    NSInteger sec = ((NSInteger (*)(id, SEL, id, SEL))objc_msgSend)(collation, secSel, icon, key);
    NSArray *titles = DMCall(collation, @"sectionTitles");
    if (sec < 0 || ![titles isKindOfClass:[NSArray class]] || sec >= (NSInteger)titles.count) return nil;
    id section = nil;
    for (id sid in snap.sectionIdentifiers) if ([((id (*)(id, SEL, id))objc_msgSend)(result, titleSel, sid) isEqual:titles[sec]]) { section = sid; break; }
    if (!section) return nil;   // (no app under that letter yet: the plain way below)
    NSDiffableDataSourceSnapshot *s2 = [snap copy];
    id before = nil;
    for (id item in [s2 itemIdentifiersInSectionWithIdentifier:section]) {
        id other = map[item];
        NSString *name = [other respondsToSelector:key] ? ((id (*)(id, SEL))objc_msgSend)(other, key) : DMCall(other, @"displayName");
        if ([name isKindOfClass:[NSString class]] && [kDMALActMonName localizedStandardCompare:name] == NSOrderedAscending) { before = item; break; }
    }
    if (before) [s2 insertItemsWithIdentifiers:@[kDMALActMonIdentifier] beforeItemWithIdentifier:before];
    else [s2 appendItemsWithIdentifiers:@[kDMALActMonIdentifier] intoSectionWithIdentifier:section];
    NSMutableDictionary *m2 = [map mutableCopy]; m2[kDMALActMonIdentifier] = icon;
    unsigned long long how = [result respondsToSelector:NSSelectorFromString(@"sortMethodology")] ? ((unsigned long long (*)(id, SEL))objc_msgSend)(result, NSSelectorFromString(@"sortMethodology")) : 0;
    NSSet *icons = DMCall(result, @"icons") ?: [NSSet set];
    return ((id (*)(id, SEL, id, id, id, id, id, unsigned long long))objc_msgSend)([rc alloc], NSSelectorFromString(full), query, [icons setByAddingObject:icon], s2, collation, [m2 copy], how);
}
// Ours is in the list exactly when the search field's text matches its name (1.7.3 item 13) -- `current`, the list's query for its field
// (DMALFieldQuery) --, not the text a result was found for: with keys ~25 ms apart the engine's answer comes back for a text already typed over
// ("a" while the field says "actx", 18.5), or inside the list's own call for a new text. The result keeps its own query (the list's own rule for
// which text it shows a result for).
static id DMALResultWithOurs(id result, id current) {
    id icon = DMALIcon(), query = DMCall(result, @"query");
    SEL nq = NSSelectorFromString(@"isNullQueryResult");
    BOOL empty = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
    if (!query || empty) query = current;   // (nothing found: no query with it -- the list's own current one)
    id decide = current ?: query;
    NSSet *icons = DMCall(result, @"icons");
    if (![icons isKindOfClass:[NSSet class]]) icons = [NSSet set];
    if (!icon || !query || !decide || [icons containsObject:icon] || !DMALQueryMatches(decide, icon)) return nil;
    id r = empty ? nil : DMALResultCollated(result, query, icon);
    // The empty search (the A-Z list) only ever gets ours in the engine's own result, in its letter's section (above): a result made anew for it
    // hydrates the A-Z collation, which 18.5 runs off the main queue and asserts so (+[SBHIconLibraryQueryResult _hydrateSnapshot:...]:
    // BSDispatchQueueAssertNotMain) -- SpringBoard crashed when the search field was cleared after a text that found nothing (iPadOS 18.5, 31 Oct),
    // as the list's "nothing found" result then came back for the empty text. The engine's own A-Z result follows the clearing anyway. (Neither the
    // result's text nor the list's may be empty for a result made anew.)
    if (!r && !MSBDALMayMakeAnew(DMCall(query, @"searchString"), DMCall(decide, @"searchString"))) return nil;
    if (!r) {   // (a search's own list: every icon sorted by the query's own comparator, ours among them)
        Class rc = objc_getClass("SBHIconLibraryQueryResult");
        if (!DMMSWHasMethod(rc, @"initWithQuery:icons:sortComparator:", @"@@:@@@?")) return nil;
        r = ((id (*)(id, SEL, id, id, id))objc_msgSend)([rc alloc], NSSelectorFromString(@"initWithQuery:icons:sortComparator:"), query, [icons setByAddingObject:icon], DMCall(query, @"comparator"));
    }
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        NSDiffableDataSourceSnapshot *sn = DMCall(r, @"snapshot");
        DMLog([NSString stringWithFormat:@"[applib] search '%@': Activity Monitor added (%@): %lu sections, %lu items, collation %@", DMCall(query, @"searchString"),
            empty ? @"to a result with nothing found" : (DMCall(result, @"collationStrategy") ? @"in its letter's section" : @"sorted by the query"),
            (unsigned long)sn.numberOfSections, (unsigned long)sn.numberOfItems, DMCall(r, @"collationStrategy") ? @"yes" : @"no"]);
    }
#endif
    return r;
}
// The search list (SBHIconLibraryTableViewController) takes each result on the main thread; it keeps the query it asked for (_currentQuery).
static id DMALIvarObj(id o, const char *name) {
    Ivar iv = o ? class_getInstanceVariable(object_getClass(o), name) : NULL;
    const char *t = iv ? ivar_getTypeEncoding(iv) : NULL;
    return (t && t[0] == '@') ? object_getIvar(o, iv) : nil;
}
static BOOL gDMALShown = NO;   // (the list's last result had ours: DMALEngineAnswered)
static __weak id gDMALAsked;   // (the query the list is asking for right now: its result can come back inside that call, before the list keeps it)
static __weak id gDMALList;    // (the App Library's search list: the engine's answers are checked against its field, DMALEngineAnswered)
static void (*o_DMALResults)(id, SEL, id, id);
#if DEBUG
static NSString *DMALText(id query) { id t = DMCall(query, @"searchString"); return [t isKindOfClass:[NSString class]] ? t : @""; }
#endif
// The text the list stands for: its search field's, as the list makes its query from it (-_queryForCurrentSearchTextField) -- not the query the list
// keeps (_currentQuery: it takes each result's own query, a late one's too, so it can lag behind the field); else the one it is asking for right
// now, else the one it keeps.
static id DMALFieldQuery(id list) {
    static int has = -1;
    if (has < 0 && list) has = DMMSWHasMethod(object_getClass(list), @"_queryForCurrentSearchTextField", @"@@:");
    id q = nil;
    if (has == 1) @try { q = ((id (*)(id, SEL))objc_msgSend)(list, NSSelectorFromString(@"_queryForCurrentSearchTextField")); } @catch (id e) { q = nil; }
    return q ?: (gDMALAsked ?: DMALIvarObj(list, "_currentQuery"));
}
static void DMALResults(id self, SEL _cmd, id library, id result) {
    id withOurs = nil;
    if ([NSThread isMainThread]) gDMALList = self;
    if (gDMALOn && [NSThread isMainThread]) @try { withOurs = DMALResultWithOurs(result, DMALFieldQuery(self)); } @catch (id e) { withOurs = nil; }
    if ([NSThread isMainThread]) { id shownIcons = DMCall(withOurs ?: result, @"icons"); gDMALShown = gDMALIcon && [shownIcons isKindOfClass:[NSSet class]] && [shownIcons containsObject:gDMALIcon]; }
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) {
        SEL nq = NSSelectorFromString(@"isNullQueryResult");
        BOOL null = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
        DMLog([NSString stringWithFormat:@"[alsearch] result for \"%@\" (list's text \"%@\"): %@%lu icons, main %d -> shown with Activity Monitor %d",
               DMALText(DMCall(result, @"query")), DMALText(DMALIvarObj(self, "_currentQuery")), null ? @"nothing found, " : @"", (unsigned long)[DMCall(result, @"icons") count], [NSThread isMainThread], gDMALShown]);
    }
#endif
    o_DMALResults(self, _cmd, library, withOurs ?: result);
}
// The list asks for a new text: kept as the one being asked for while the list's call runs (a result can come back inside it).
static BOOL (*o_DMALExecute)(id, SEL, id);
static BOOL DMALExecute(id self, SEL _cmd, id query) {
    id was = gDMALAsked; gDMALAsked = query;
    BOOL r = o_DMALExecute(self, _cmd, query);
    gDMALAsked = was;
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] query \"%@\" asked (%d)", DMALText(query), r]);
#endif
    if ([NSThread isMainThread]) gDMALList = self;
    return r;
}

#if DEBUG
// (debug, item 13: what the library passes on to the list)
static void (*o_DMALDbgDispatch)(id, SEL, id);
static void DMALDbgDispatch(id self, SEL _cmd, id result) {
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] library dispatches \"%@\" (%lu icons)", DMALText(DMCall(result, @"query")), (unsigned long)[DMCall(result, @"icons") count]]);
    o_DMALDbgDispatch(self, _cmd, result);
}
#endif
// The engine's answer to the library: the list hears only of a changed one, so an unchanged answer for a new text -- nothing found after nothing found
// ("act" -> "actx", 16.7.7 and 18.5), the same apps for "Ac" and "Act" (15.6.1 lost ours with keys ~25 ms apart) -- left the list showing ours for a
// text that no longer matches it, or without ours for one that does. The shared rule (common/ActMonDock.h MSBDALGiveAnswer) decides when the list
// is given the answer anyway, through DMALResults (ours by the field's text) -- at the moment the engine answers that text, never on a guess.
static void DMALEngineAnswered(id library, id result) {
    id list = gDMALList, icon = gDMALIcon;
    if (!gDMALOn || !list || !icon || !result || DMALIvarObj(list, "_library") != library) return;
    id field = DMALFieldQuery(list);
    SEL nq = NSSelectorFromString(@"isNullQueryResult");
    BOOL nothing = [result respondsToSelector:nq] && ((BOOL (*)(id, SEL))objc_msgSend)(result, nq);
    if (!field || !MSBDALGiveAnswer(nothing, DMCall(DMCall(result, @"query"), @"searchString"), DMCall(field, @"searchString"), DMALQueryMatches(field, icon), gDMALShown)) return;
    DM_FEATURE_MARK("actmon-search-answer");
#if DEBUG
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[alsearch] the engine's unchanged answer for \"%@\" given to the list (Activity Monitor %@)", DMALText(field), gDMALShown ? @"no longer matches" : @"matches now"]);
#endif
    DMALResults(list, NSSelectorFromString(@"iconLibrary:hasUpdatedQueryResult:"), library, result);
}
static void (*o_DMALEngine)(id, SEL, id, id);
static void DMALEngine(id self, SEL _cmd, id engine, id result) {
    o_DMALEngine(self, _cmd, engine, result);
    __weak id wl = self; id r = result;
    if ([NSThread isMainThread]) DMALEngineAnswered(self, result);   // (after the library's own dispatch: a changed answer has reached the list through DMALResults)
    else dispatch_async(dispatch_get_main_queue(), ^{ id l = wl; if (l) DMALEngineAnswered(l, r); });
}
static BOOL DMALHook(NSString *cls, NSString *sel, NSString *types, IMP repl, IMP *orig) {
    Class c = objc_getClass(cls.UTF8String);
    if (!DMMSWHasMethod(c, sel, types)) { DMLog([NSString stringWithFormat:@"[applib] -[%@ %@] is not as read here: not hooked", cls, sel]); return NO; }
    MSHookMessageEx(c, NSSelectorFromString(sel), repl, orig);
    return YES;
}
// ==== ActMonDock (merged from statusbar/ActMonDock.h) ====
// ActMonDock.h -- Activity Monitor in the Dock (1.7.3 item 5, KT 31 Oct: added to the Dock by the user like a normal app, not a permanent slot).
// Included at the end of AppLibraryApps.h (StatusBar.x). The App Library's Activity Monitor icon (DMALIcon: one of SpringBoard's own leaf icons)
// goes into SpringBoard's own Dock list, so the Dock treats it as an app: SpringBoard's drag in from the App Library, its reordering, layout and
// magnification, the tap (the icon's launch: the window comes or comes forward), the Dock's running dot (RunningIndicator.m, MSBDOwnAppsRunning).
// Its identifier is never saved in SpringBoard's layout:
//  - SpringBoard's store gets the layout without it (-saveCurrentIconState:error: / -saveDesiredIconState:error:, common/ActMonDock.h
//    MSBDLayoutWithout): IconState.plist never names it, so with the tweak removed, switched off, in Safe Mode or on an untested iPadOS no dead
//    icon can stay -- nothing for postrm to clean. It only goes into the Dock where that hook is in;
//  - its place is our own record (activityMonitorDock: its index among the Dock's icons; absent = not in the Dock), kept at each save of
//    SpringBoard's layout while it is in the Dock, cleared when it is taken out (its menu, a drag out of the Dock, the Dock's Trash), read at start:
//    once SpringBoard has laid out its Dock list, the icon goes back in at that place (again if SpringBoard makes the list anew);
//  - only the Dock: the root folder refuses it in any other list (-iconListModel:isAllowedToContainIcon:): it can't be dropped on a page or in a
//    folder; dragged out of the Dock and let go anywhere else (no taker: the drop is cancelled) it leaves the Dock, as on a Mac.
// It follows Settings > Status Bar > Activity Monitor > Show in App Library (DMALApplyPref): off, it leaves the Dock and the record stays; on, it
// comes back. Its menus (DMAMMenu): Open, Add to Dock ("Dock full" greyed) / Keep in Dock (its running entry) / Remove from Dock.
// Its running entry (1.7.7 item 1b, KT 1 Nov: an open app is in the Dock, as on a Mac): while its window exists (open, minimized, or on another
// desktop) and it is not kept in the Dock, it shows there as an open app -- the running dot, "Keep in Dock" in its menu, gone with the window
// (common/ActMonDock.h MSBDActMonRunningSpot):
//  - in the Dock's recent apps while the Dock shows them (iPadOS's place for an open app the Dock does not keep; Settings' Show Suggested and Recent
//    Apps in Dock, our Recent Apps count not None): SpringBoard's recents model makes the list the Dock shows from its recents (-[SBFloatingDock
//    SuggestionsModel _updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:], read on 18.5) -- while it makes it, its recents are a copy
//    with our display item first, so its own cull, its diff and the Dock's insert / remove animations take ours as one of its items, and the recents
//    it keeps and saves never hold it; the Dock's recents view asks for each item's icon (-[SBFloatingDockSuggestionsViewController
//    _iconForDisplayItem:]): ours is Activity Monitor's;
//  - else after the Dock's own apps, in SpringBoard's Dock list as a kept icon is, but never recorded (and, as any icon of ours, never saved).
// Where SpringBoard's recents are not as read here, or do not take ours, it goes after the Dock's apps. It is put in or taken out when its window
// comes or goes (ActivityMonitor.h DMAMWindowChanged), and follows the Dock's own changes (its recents switched on or off, an icon kept or let go).
#define kDMAMDockKey CFSTR("activityMonitorDock")
static BOOL gDMAMReady = NO;            // the store's hook is in: only then does the icon ever go into the Dock
static BOOL gDMAMStarted = NO;          // the start's look for SpringBoard's Dock list is done (before it, a save never changes the record)
static __weak id gDMAMListPutIn;        // the Dock list the icon was last put into by us (a new list from SpringBoard: put in again, once)
static NSInteger gDMAMRecord = -2;      // the record as last read or written (-2: not read yet)
// its running entry (1.7.7)
static BOOL gDMAMTemp = NO;             // it is in SpringBoard's Dock list as the running entry (after the Dock's apps): never recorded
static BOOL gDMAMInRecents = NO;        // it is in the Dock's recents as the running entry
static int gDMAMRecentsPath = -1;       // the recents path: 1 in; 0 not as read here, or ours not taken (after the Dock's apps then); -1 not looked at
static Ivar gDMAMRecentsIvar;           // the recents model's own recents (_currentRecentDisplayItems): the Dock's shown list is made from them
static __weak id gDMAMModelSeen;        // the recents model last seen making its list
static MSBDActMonSpot gDMAMSpotDone = MSBDActMonSpotNone;   // where the running entry was last put (DMAMRunningSync)
static __weak id gDMAMTempRefused;      // a Dock list that let go of the running entry by itself: not put in that one again while the window is open

static id DMAMModel(void) { return DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"); }
static id DMAMDockList(void) { return DMCall(DMCall(DMAMModel(), @"rootFolder"), @"dock"); }
static NSArray *DMAMIconsOf(id list) { id a = DMCall(list, @"icons"); return [a isKindOfClass:[NSArray class]] ? a : nil; }
static NSInteger DMAMDockIndex(void) {   // its place in the Dock list now, -1 when not there
    id icon = gDMALIcon; NSArray *a = icon ? DMAMIconsOf(DMAMDockList()) : nil;
    NSUInteger i = a ? [a indexOfObjectIdenticalTo:icon] : NSNotFound;
    return i == NSNotFound ? -1 : (NSInteger)i;
}
// The Dock's own icons -- not its recent apps (SBIconLocationFloatingDockSuggestions), not the App Library opened from its button.
static BOOL DMAMLocationIsDock(id loc) {
    return [loc isKindOfClass:[NSString class]] && [loc containsString:@"Dock"] && ![loc containsString:@"Library"] && ![loc containsString:@"Suggestions"] && ![loc containsString:@"Recent"];
}
// Any part of the Dock -- its own icons or its recent apps --, not the App Library opened from its button.
static BOOL DMAMLocationInDock(id loc) {
    return [loc isKindOfClass:[NSString class]] && [loc containsString:@"Dock"] && ![loc containsString:@"Library"];
}

// ---- the record: our own preference, never SpringBoard's layout ----
static NSInteger DMAMRecordRead(void) {
    if (gDMAMRecord != -2) return gDMAMRecord;
    CFPropertyListRef v = CFPreferencesCopyValue(kDMAMDockKey, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDMAMRecord = MSBDActMonDockRecord((__bridge id)v);
    if (v) CFRelease(v);
    return gDMAMRecord;
}
static void DMAMRecordWrite(NSInteger place, NSString *why) {
    if (place < 0) place = -1;
    if (place == DMAMRecordRead()) return;
    CFPreferencesSetValue(kDMAMDockKey, place >= 0 ? (__bridge CFPropertyListRef)@(place) : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDMAMRecord = place;
    DMLog([NSString stringWithFormat:@"[amdock] record: %@ (%@)", place >= 0 ? [NSString stringWithFormat:@"place %ld in the Dock", (long)place] : @"not in the Dock", why]);
}

// ---- in and out of SpringBoard's Dock list ----
static void DMAMSaveLayout(void) {   // (as after any change of the Home Screen: SpringBoard's own save -- which comes back through the store's hook)
    id model = DMAMModel();
    if ([model respondsToSelector:NSSelectorFromString(@"markIconStateDirty")]) ((void (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"markIconStateDirty"));
    if ([model respondsToSelector:NSSelectorFromString(@"saveIconStateIfNeeded")]) ((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"saveIconStateIfNeeded"));
}
static BOOL DMAMDockHasRoom(id dock, id icon) {   // (the list's own rule: its room, and what it may hold -- the root folder's, with our hook below)
    SEL allows = NSSelectorFromString(@"allowsAddingIcon:");
    if (dock && icon && [dock respondsToSelector:allows]) return ((BOOL (*)(id, SEL, id))objc_msgSend)(dock, allows, icon);
    SEL full = NSSelectorFromString(@"isFull");
    return dock && !([dock respondsToSelector:full] && ((BOOL (*)(id, SEL))objc_msgSend)(dock, full));
}
static BOOL DMAMDockPutIn(NSInteger at, NSString *why) {
    id dock = DMAMDockList(), icon = DMALIcon();
    NSArray *icons = DMAMIconsOf(dock);
    if (!gDMAMReady || !gDMALOn || !dock || !icon || !icons) return NO;
    if ([icons indexOfObjectIdenticalTo:icon] != NSNotFound) { gDMAMListPutIn = dock; return YES; }
    SEL ins = NSSelectorFromString(@"insertIcons:atIndex:options:");
    if (![dock respondsToSelector:ins]) { DMLog(@"[amdock] the Dock list takes no -insertIcons:atIndex:options: here: not put in"); return NO; }
    if (!DMAMDockHasRoom(dock, icon)) { DMLog([NSString stringWithFormat:@"[amdock] no room in the Dock (%lu icons): not put in (%@)", (unsigned long)icons.count, why]); return NO; }
    NSUInteger i = (NSUInteger)MAX((NSInteger)0, MIN(at, (NSInteger)icons.count));
    @try { ((void (*)(id, SEL, id, NSUInteger, unsigned long long))objc_msgSend)(dock, ins, @[icon], i, 0); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[amdock] the Dock list refused it: %@", e.reason]); return NO; }
    gDMAMListPutIn = dock;
    NSInteger now = DMAMDockIndex();
    DM_FEATURE_MARK("actmon-dock-in");
    DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor put in the Dock at %ld of %lu (%@)%@", (long)now, (unsigned long)DMAMIconsOf(dock).count, why, now < 0 ? @": NOT there after it" : @""]);
    return now >= 0;
}
static BOOL DMAMDockLeave(NSString *why, BOOL forget, BOOL save) {
    id dock = DMAMDockList(), icon = gDMALIcon;
    if (forget) DMAMRecordWrite(-1, why);
    if (!dock || !icon || DMAMDockIndex() < 0) return NO;
    SEL rm = NSSelectorFromString(@"removeIcons:");   // (as the Dock's Remove from Dock does, Dock.x)
    if (![dock respondsToSelector:rm]) return NO;
    ((void (*)(id, SEL, id))objc_msgSend)(dock, rm, @[icon]);
    DM_FEATURE_MARK("actmon-dock-out");
    DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor taken out of the Dock (%@)%@", why, DMAMDockIndex() >= 0 ? @": STILL there" : @""]);
    if (save) DMAMSaveLayout();   // (not for the running entry: no saved layout ever had it, nothing to save)
    return YES;
}
static BOOL DMAMDockTakeOut(NSString *why, BOOL forget) { return DMAMDockLeave(why, forget, YES); }
static void DMAMUnkeep(NSString *why);
// Removal from outside (the Dock's Trash, dock/TrashIcon.m through Dock.x; found with dlsym): no longer kept, the record cleared (its running
// entry, while the window is open, is not taken: an open app stays in the Dock).
__attribute__((visibility("default"))) BOOL MSBDActMonDockRemove(void) {
    if (![NSThread isMainThread] || DMAMDockIndex() < 0 || gDMAMTemp) return NO;
    DMAMUnkeep(@"dropped on the Dock's Trash");
    return YES;
}
// Its window exists: open or minimized (the native windows), or on another desktop (the Mac Switcher's) -- it runs, as an app on a Mac does with a
// window in another Space.
static BOOL DMAMWindowExists(void) {
    for (DMNativeWindow *w in MSBDCoreNativeWindows()) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) return YES;
    for (DMNativeWindow *w in MSBDCoreMSWAwayNatives()) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) return YES;
    return NO;
}
// For the Dock's running dots (RunningIndicator.m, dlsym): Activity Monitor runs while its window exists, as an app on a Mac.
__attribute__((visibility("default"))) NSSet<NSString *> *MSBDOwnAppsRunning(void) {
    if (![NSThread isMainThread]) return nil;
    return DMAMWindowExists() ? [NSSet setWithObject:kDMALActMonIdentifier] : nil;
}

// Anywhere but the Dock (a page, a folder, the App Library's own list): SpringBoard's drop never puts it there (the root folder refuses it), but
// should any path of SpringBoard's ever do it -- its own simulated drop (a test call) put it on a new page of iPadOS 16.7.7 --, it leaves that
// list at once: it lives in the App Library, and the Dock when added.
static void DMAMTakeOutElsewhere(void) {
    id root = DMCall(DMAMModel(), @"rootFolder"), dock = DMAMDockList(), icon = gDMALIcon;
    if (!root || !icon) return;
    NSMutableArray *lists = [NSMutableArray arrayWithArray:DMALItems(DMCall(root, @"lists"))];
    id ignored = DMCall(root, @"ignoredList"); if (ignored) [lists addObject:ignored];
    SEL isFolder = NSSelectorFromString(@"isFolderIcon");
    for (id list in [lists arrayByAddingObject:dock ?: [NSNull null]]) for (id i in DMAMIconsOf(list) ?: @[])   // (folders on the pages and in the Dock: their lists)
        if ([i respondsToSelector:isFolder] && ((BOOL (*)(id, SEL))objc_msgSend)(i, isFolder)) [lists addObjectsFromArray:DMALItems(DMCall(DMCall(i, @"folder"), @"lists"))];
    SEL has = NSSelectorFromString(@"directlyContainsIcon:"), rm = NSSelectorFromString(@"removeIcons:");
    for (id list in lists) {
        if (list == dock || ![list respondsToSelector:has] || ![list respondsToSelector:rm] || !((BOOL (*)(id, SEL, id))objc_msgSend)(list, has, icon)) continue;
        ((void (*)(id, SEL, id))objc_msgSend)(list, rm, @[icon]);
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor was in a list other than the Dock (%@): taken out of it", NSStringFromClass([list class])]);
    }
}
// ---- the start, and a Dock list made anew: it goes back in at its recorded place ----
static void DMAMRunningSyncSoon(NSString *why);
static void DMAMDockCheck(NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMDockCheck(why); }); return; }
    id dock = DMAMDockList();
    NSArray *icons = DMAMIconsOf(dock);
    if (!gDMAMReady || !icons) return;
    DMAMTakeOutElsewhere();
    NSInteger here = DMAMDockIndex();
    if (here >= 0) {   // (in the Dock: its place, after a move SpringBoard saved -- also a drop from the App Library, SpringBoard's own)
        gDMAMListPutIn = dock;
        if (gDMAMTemp) return;   // (its running entry: never recorded, wherever it is moved)
        if (gDMAMStarted && gDMALOn) DMAMRecordWrite(here, why);
        return;
    }
    if (gDMAMTemp) {   // (the running entry is not in the Dock's list: the list it was put in let go of it by SpringBoard's own doing -- not put back into
                       //  that list while the window is open --, or SpringBoard made the list anew (the layout reloaded or restored) and the new one never
                       //  had it: put in again. A new list refused it too before, so it stayed out until the window closed: the 1.7.7 code review's N2)
        BOOL letGo = dock == gDMAMListPutIn;
        gDMAMTemp = NO;
        if (letGo) gDMAMTempRefused = dock;
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor's running entry %@ (%@)", letGo ? @"left the Dock's list without us" : @"is not in the Dock's new list: put in again", why]);
        DMAMRunningSyncSoon(why);
    }
    gDMAMStarted = YES;
    NSInteger rec = DMAMRecordRead();
    if (!gDMALOn || rec < 0 || gDMAMListPutIn == dock) return;   // (switched off, not wanted, or SpringBoard took it out of the list we put it in: left out)
    SEL maxSel = NSSelectorFromString(@"maxNumberOfIcons");
    NSUInteger room = [dock respondsToSelector:maxSel] ? ((NSUInteger (*)(id, SEL))objc_msgSend)(dock, maxSel) : NSUIntegerMax;
    NSInteger at = MSBDActMonDockPlace(rec, icons.count, room ?: NSUIntegerMax);
    gDMAMListPutIn = dock;   // (once per list: SpringBoard's own reasons to take it out are not fought)
    if (at >= 0) DMAMDockPutIn(at, why);
    else DMLog([NSString stringWithFormat:@"[amdock] its place %ld: the Dock is full (%lu icons): not put back (%@)", (long)rec, (unsigned long)icons.count, why]);
}
static void DMAMStartLook(int tries) {   // (SpringBoard lays out its Home Screen during its start: until its Dock list is there, every 0.5 s, up to 60 s)
    if (DMAMIconsOf(DMAMDockList()) || tries >= 120) { DMAMDockCheck(@"SpringBoard's start"); gDMAMStarted = YES; return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAMStartLook(tries + 1); });
}

// ---- its running entry (1.7.7 item 1b): in the Dock while its window exists, until it is kept or the window goes ----
// The Dock's recents models: each floating Dock's (its root view controller's; the main screen's first), and the one last seen making its list.
static NSArray *DMAMRecentsModels(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        id m = DMCall(w.rootViewController, @"suggestionsModel");
        if (!m || [out indexOfObjectIdenticalTo:m] != NSNotFound) continue;
        if (w.screen == [UIScreen mainScreen]) [out insertObject:m atIndex:0]; else [out addObject:m];
    }
    id seen = gDMAMModelSeen;
    if (seen && [out indexOfObjectIdenticalTo:seen] == NSNotFound) [out addObject:seen];
    return out;
}
// (ours among the recents' display items: an app's display item with our identifier, one kept for good. Made once, only where the recents path is
//  hooked (DMAMApply), and a throw caught as WindowCards.h asks for one: SpringBoard's maker takes no scene identifier from us -- read on 18.5 only)
static id DMAMRecentsItem(void) {
    static id item; static BOOL asked = NO;
    if (item || asked) return item;
    asked = YES;
    Class di = objc_getClass("SBDisplayItem");
    if (!di || !DMMSWHasMethod(object_getClass((id)di), @"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:", @"@@:@@")) return nil;
    @try { item = ((id (*)(id, SEL, id, id))objc_msgSend)((id)di, NSSelectorFromString(@"applicationDisplayItemWithBundleIdentifier:sceneIdentifier:"), kDMALActMonIdentifier, nil); }
    @catch (NSException *e) { item = nil; DMLog([NSString stringWithFormat:@"[amdock] SpringBoard made no display item for Activity Monitor (%@): its running entry goes after the Dock's apps", e.reason]); }
    return item;
}
static BOOL DMAMIsRecentsItem(id item) { return item && [DMCall(item, @"bundleIdentifier") isEqual:kDMALActMonIdentifier]; }
static BOOL DMAMRecentsShownBy(id model) {   // (the Dock shows its recents: the model's own flag -- Settings' switch, and our Recent Apps count not None, Dock.x)
    SEL s = NSSelectorFromString(@"recentsEnabled");
    return model && [model respondsToSelector:s] && ((BOOL (*)(id, SEL))objc_msgSend)(model, s);
}
// Kept in the Dock: recorded, or in its list as an icon the user put there (a drop SpringBoard has not saved yet) -- anything but the running entry.
static BOOL DMAMKept(void) { return DMAMRecordRead() >= 0 || (DMAMDockIndex() >= 0 && !gDMAMTemp); }
static MSBDActMonSpot DMAMSpotFor(id model) {
    return MSBDActMonRunningSpot(gDMAMReady && gDMALOn, DMAMKept(), DMAMWindowExists(), gDMAMRecentsPath == 1 && DMAMRecentsShownBy(model));
}
static void DMAMRecentsRemake(id model) {   // (SpringBoard's own remake of the list the Dock shows, the Dock told of each change -- ours through DMAMShownList)
    SEL s = NSSelectorFromString(@"_updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:");
    if ([model respondsToSelector:s]) ((void (*)(id, SEL, BOOL, BOOL))objc_msgSend)(model, s, NO, YES);
}
static BOOL DMAMRecentsShowOurs(id model) {
    for (id it in DMALItems(DMCall(model, @"currentDisplayItems"))) if (DMAMIsRecentsItem(it)) return YES;
    return NO;
}
// The Dock's recents view parks a change while an app is in front of the Home Screen, for the end of a full-screen transition (windows make none):
// run now, as the Dock part does for its own changes (Dock.x MSBDDockRecentsFlush, dlsym).
static void DMAMRecentsFlush(void) {
    static void (*flush)(NSString *) = NULL; static int tries = 0;
    if (!flush && tries < 40) { tries++; flush = (void (*)(NSString *))dlsym(RTLD_DEFAULT, "MSBDDockRecentsFlush"); }
    if (flush) flush(@"Activity Monitor's running entry");
}
// Where the running entry is now follows where it belongs (MSBDActMonRunningSpot): out of the places it no longer belongs, into the one it does.
static void DMAMRunningSync(NSString *why) {
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMRunningSync(why); }); return; }
    if (!gDMAMReady) return;
    NSArray *models = DMAMRecentsModels();
    MSBDActMonSpot spot = DMAMSpotFor(models.firstObject);
    gDMAMSpotDone = spot;   // (first: the remakes below come back through DMAMShownList, which then finds nothing to follow)
    if (spot == MSBDActMonSpotNone) gDMAMTempRefused = nil;
    // out of the Dock's list: the running entry, when it belongs elsewhere (never an icon the user put there)
    if (gDMAMTemp && spot != MSBDActMonSpotDockEnd) {
        gDMAMTemp = NO;
        if (DMAMDockIndex() >= 0) DMAMDockLeave([NSString stringWithFormat:@"the running entry leaves the Dock's list: %@", why], NO, NO);
    }
    // the recents: SpringBoard's model makes its shown list again (DMAMShownList puts ours in or leaves it out); the Dock animates the change
    BOOL recents = spot == MSBDActMonSpotRecents;
    if (recents != gDMAMInRecents) {
        gDMAMInRecents = recents;
        for (id m in models) DMAMRecentsRemake(m);
        DMAMRecentsFlush();
        if (recents && DMAMDockIndex() < 0 && !DMAMRecentsShowOurs(models.firstObject)) {   // (not taken here: after the Dock's apps, from now on)
            gDMAMRecentsPath = 0; gDMAMInRecents = NO;
            for (id m in models) DMAMRecentsRemake(m);
            DMLog([NSString stringWithFormat:@"[amdock] the Dock's recents did not take Activity Monitor (%lu models): its running entry goes after the Dock's apps", (unsigned long)models.count]);
            spot = gDMAMSpotDone = DMAMSpotFor(models.firstObject);
        } else {
            if (recents) DM_FEATURE_MARK("actmon-dock-recents");
            DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor's running entry %@ the Dock's recents (%@)", recents ? @"in" : @"out of", why]);
        }
    }
    // after the Dock's own apps (the Dock shows no recents)
    if (spot == MSBDActMonSpotDockEnd && !gDMAMTemp && DMAMDockIndex() < 0) {
        id dock = DMAMDockList();
        if (dock && dock != gDMAMTempRefused) {
            gDMAMTemp = YES;   // (before it goes in: what SpringBoard does on the insert sees the running entry, never a kept icon)
            if (DMAMDockPutIn((NSInteger)DMAMIconsOf(dock).count, [NSString stringWithFormat:@"its running entry: %@", why])) DM_FEATURE_MARK("actmon-dock-running");
            else gDMAMTemp = NO;
        }
    }
}
static void DMAMRunningSyncSoon(NSString *why) {   // (once per turn of the main queue: a window that goes and comes in one turn changes nothing)
    static BOOL queued = NO;
    if (![NSThread isMainThread]) { dispatch_async(dispatch_get_main_queue(), ^{ DMAMRunningSyncSoon(why); }); return; }
    if (queued) return;
    queued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ queued = NO; DMAMRunningSync(why); });
}
// Its window came or went (ActivityMonitor.h: the window's -didMoveToWindow -- opened, closed, to or from another desktop).
static void DMAMWindowChanged(void) { if (gDMAMReady) DMAMRunningSyncSoon(DMAMWindowExists() ? @"its window is open" : @"its window closed"); }
// Keep in Dock (its running entry's menu) / Add to Dock (the App Library's): a kept icon of the Dock, as 1.7.3 adds it -- where it is when it is in
// the Dock's list already (the running entry there), else at the Dock's end. The record first: from then on the recents leave it out.
static void DMAMKeep(NSString *why) {
    NSInteger here = DMAMDockIndex();
    if (here >= 0) { gDMAMTemp = NO; DMAMRecordWrite(here, why); }
    else {
        NSInteger end = (NSInteger)DMAMIconsOf(DMAMDockList()).count;
        DMAMRecordWrite(end, why);
        if (!DMAMDockPutIn(end, why)) { DMAMRecordWrite(-1, @"not put in"); DMAMRunningSync(why); return; }
        DMAMRecordWrite(DMAMDockIndex(), why);
    }
    DM_FEATURE_MARK("actmon-dock-keep");
    DMAMSaveLayout();
    DMAMRunningSync(why);
}
// No longer kept (its menu's Remove from Dock, a drag out of the Dock, the Trash): the record cleared and out of the Dock -- but while its window
// exists it stays as its running entry: in its place when that entry goes after the Dock's apps, else in the recents (DMAMRunningSync).
static void DMAMUnkeep(NSString *why) {
    BOOL recents = gDMAMRecentsPath == 1 && DMAMRecentsShownBy(DMAMRecentsModels().firstObject);
    if (DMAMDockIndex() >= 0 && MSBDActMonUnkeptStaysInPlace(gDMAMReady && gDMALOn, DMAMWindowExists(), recents)) {
        gDMAMTemp = YES; gDMAMSpotDone = MSBDActMonSpotDockEnd;
        DMAMRecordWrite(-1, why);
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor no longer kept (%@): its window is open, it stays in its place as its running entry", why]);
        return;
    }
    DMAMDockTakeOut(why, YES);
    DMAMRunningSync(why);
}

// ---- the hooks ----
// SpringBoard's store: the layout without our icon, whatever list it is in; then the record follows (main thread: the icon model's).
// (each store class that has the method itself -- 15.6.1's SBDefaultIconModelStore has its own -saveCurrentIconState:error:, 16-18 inherit
//  SBIconModelPropertyListFileStore's -- gets its own trampoline with its own original: a subclass's call to super runs the base's, never its
//  own again. Taking our identifier out twice changes nothing.)
typedef BOOL (*DMAMSaveIMP)(id, SEL, id, NSError **);
static BOOL DMAMSaveVia(DMAMSaveIMP orig, id self, SEL _cmd, id state, NSError **err, BOOL current) {
    NSUInteger n = 0;
    id clean = MSBDLayoutWithout(state, kDMALActMonIdentifier, &n);
    if (n) DMLog([NSString stringWithFormat:@"[amdock] SpringBoard's %@ saved without Activity Monitor (%lu taken out)", current ? @"layout" : @"desired layout", (unsigned long)n]);
    BOOL ok = orig ? orig(self, _cmd, clean, err) : NO;
    if (current) dispatch_async(dispatch_get_main_queue(), ^{ DMAMDockCheck(@"SpringBoard saved its layout"); });   // (after SpringBoard's save has run its course)
    return ok;
}
#define DMAM_STORE_TRAMPOLINES(N) \
    static DMAMSaveIMP o_DMAMSave##N, o_DMAMDesired##N; \
    static BOOL DMAMSave##N(id self, SEL _cmd, id state, NSError **err) { return DMAMSaveVia(o_DMAMSave##N, self, _cmd, state, err, YES); } \
    static BOOL DMAMDesired##N(id self, SEL _cmd, id state, NSError **err) { return DMAMSaveVia(o_DMAMDesired##N, self, _cmd, state, err, NO); }
DMAM_STORE_TRAMPOLINES(0)
DMAM_STORE_TRAMPOLINES(1)
DMAM_STORE_TRAMPOLINES(2)
static BOOL DMAMOwnMethod(Class c, NSString *sel) {
    unsigned n = 0; Method *ms = c ? class_copyMethodList(c, &n) : NULL; BOOL own = NO;
    for (unsigned i = 0; i < n; i++) if (sel_isEqual(method_getName(ms[i]), NSSelectorFromString(sel)) && [DMMSWBareTypes(method_getTypeEncoding(ms[i])) isEqualToString:@"B@:@^@"]) own = YES;
    free(ms);
    return own;
}
// The store classes' saves hooked where each has its own; *names lists them. YES when every class with a current-layout save of its own is hooked
// and at least one is.
static BOOL DMAMHookStores(BOOL *desiredOut, NSMutableArray *names) {
    NSArray *classes = @[@"SBIconModelPropertyListFileStore", @"SBDefaultIconModelStore", @"SBDefaultAutomaticIconModelStore"];
    IMP saves[3] = { (IMP)DMAMSave0, (IMP)DMAMSave1, (IMP)DMAMSave2 }, desires[3] = { (IMP)DMAMDesired0, (IMP)DMAMDesired1, (IMP)DMAMDesired2 };
    DMAMSaveIMP *saveOrig[3] = { &o_DMAMSave0, &o_DMAMSave1, &o_DMAMSave2 }, *desiredOrig[3] = { &o_DMAMDesired0, &o_DMAMDesired1, &o_DMAMDesired2 };
    BOOL any = NO, all = YES, desired = YES, anyDesired = NO;
    for (NSUInteger i = 0; i < classes.count; i++) {
        Class c = objc_getClass([classes[i] UTF8String]);
        if (DMAMOwnMethod(c, @"saveCurrentIconState:error:")) {
            MSHookMessageEx(c, NSSelectorFromString(@"saveCurrentIconState:error:"), saves[i], (IMP *)saveOrig[i]);
            if (*saveOrig[i]) { any = YES; [names addObject:classes[i]]; } else all = NO;
        }
        if (DMAMOwnMethod(c, @"saveDesiredIconState:error:")) {
            MSHookMessageEx(c, NSSelectorFromString(@"saveDesiredIconState:error:"), desires[i], (IMP *)desiredOrig[i]);
            if (*desiredOrig[i]) anyDesired = YES; else desired = NO;
        }
    }
    if (desiredOut) *desiredOut = desired && anyDesired;
    return any && all;
}
// The Home Screen's folders decide what their lists may hold: ours only the Dock list. The App Library's own folders (SBHLibraryCategoryFolder:
// its category tiles and their opened lists, SBFolders too) keep SpringBoard's rule (1.7.5): refused there, Activity Monitor was left out of a
// category's first build quietly, and the next update of that category inserted past its list's end -- SpringBoard's assertion "Bad proposed
// index for insertIcons" (-[SBHLibraryCategory updateCategoryWithIcons:]): the App Library opened after SnowBoard's Apply (which reloads the
// icon model) took SpringBoard down since 1.7.3.
static BOOL DMAMLibraryFolder(id folder) {
    SEL s = NSSelectorFromString(@"isLibraryCategoryFolder");
    if ([folder respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(folder, s);
    return [NSStringFromClass([folder class]) containsString:@"Library"];
}
static BOOL (*o_DMAMAllowed)(id, SEL, id, id);
static BOOL DMAMAllowed(id self, SEL _cmd, id list, id icon) {
    if (!DMALIsOurs(icon) || DMAMLibraryFolder(self)) return o_DMAMAllowed(self, _cmd, list, icon);
    id dock = DMAMDockList();
    if (!gDMAMReady || !gDMALOn || !dock || !list) return NO;
    // (the Dock list itself, or SpringBoard's copy of it -- a drop's room is worked out on a copy of the list: same unique identifier)
    id did = DMCall(dock, @"uniqueIdentifier"), lid = DMCall(list, @"uniqueIdentifier");
    BOOL isDock = list == dock || ([did isKindOfClass:[NSString class]] && [did isEqual:lid] && DMCall(list, @"folder") == DMCall(dock, @"folder"));
    return isDock && o_DMAMAllowed(self, _cmd, list, icon);
}
// SpringBoard's drop: a list view takes a drag of ours only when its list is the Dock's (the folder's rule above, asked earlier: no room made for it,
// no drop, on a page or anywhere else).
static BOOL (*o_DMAMCanAccept)(id, SEL, id, id);
static BOOL DMAMCanAccept(id self, SEL _cmd, id session, id listView) {
    BOOL ok = o_DMAMCanAccept(self, _cmd, session, listView);
    if (!ok || !gDMALIconClass) return ok;
    BOOL ours = NO;
    @try {
        SEL ctxSel = NSSelectorFromString(@"iconDragContextForDropSession:");
        id ctx = [self respondsToSelector:ctxSel] ? ((id (*)(id, SEL, id))objc_msgSend)(self, ctxSel, session) : nil;
        for (id icon in DMALItems(DMCall(ctx, @"draggedIcons"))) if (DMALIsOurs(icon)) ours = YES;
        if (DMALIsOurs(DMCall(DMCall(ctx, @"primaryIconView"), @"icon"))) ours = YES;
    } @catch (id e) { ours = NO; }
    if (!ours) return ok;
    id list = DMCall(listView, @"model"), dock = DMAMDockList();
    id did = DMCall(dock, @"uniqueIdentifier");
    return list && dock && (list == dock || ([did isKindOfClass:[NSString class]] && [did isEqual:DMCall(list, @"uniqueIdentifier")]));
}
// A drag of it out of the Dock, let go where nothing took it (the drop cancelled, outside the Dock): it leaves the Dock, as a Mac's Dock does.
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v);   // (MSBDDisplayRegistry.m: the display a view is on, nil: the iPad)
#define DMExternalScreenOf MSBDDisp_DMExternalScreenOf
static UIView *DMAMDockPlatter(void) {
    Class platter = objc_getClass("SBFloatingDockPlatterView");
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || DMExternalScreenOf(w)) continue;   // (measured against a display's Dock, a drag inside the iPad's ended outside it)
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if (platter && [v isKindOfClass:platter]) return v; [todo addObjectsFromArray:v.subviews]; }
    }
    return nil;
}
// (UIKit's own end of a drag that began on an icon view: -[SBIconView dragInteraction:session:didEndWithOperation:], 15-18)
static void (*o_DMAMDragEnded)(id, SEL, id, id, unsigned long long);
static void DMAMDragEnded(id self, SEL _cmd, id interaction, id session, unsigned long long op) {
    id iconView = self;
    BOOL ours = NO, fromDock = NO, outside = NO;
    @try {
        ours = DMALIsOurs(DMCall(iconView, @"icon"));
        fromDock = ours && DMAMLocationIsDock(DMCall(iconView, @"location"));
        UIView *platter = fromDock ? DMAMDockPlatter() : nil;
        if (platter && [session respondsToSelector:@selector(locationInView:)]) {
            CGPoint p = [(id<UIDragSession>)session locationInView:platter];
            outside = !CGRectContainsPoint(CGRectInset(platter.bounds, -6.0, -6.0), p);
        }
    } @catch (id e) { ours = NO; }
    o_DMAMDragEnded(self, _cmd, interaction, session, op);
    if (!ours) return;
    DMLog([NSString stringWithFormat:@"[amdock] a drag of Activity Monitor ended: from the Dock %d, let go outside it %d, operation %llu", fromDock, outside, op]);
    if (fromDock && outside && op <= 1)   // (UIDropOperationCancel / Forbidden: nothing took it; after SpringBoard has put it back in its place)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (gDMAMTemp) DMLog(@"[amdock] its running entry stays in the Dock: its window is open");   // (an open app's icon on a Mac comes back too)
            else DMAMUnkeep(@"dragged out of the Dock");
        });
}

// The list the Dock shows after its divider (SpringBoard's recents model: its recents, a suggested app last, culled to its room; the Dock told of each
// change): while the running entry belongs in the recents and is not in the Dock's own list, ours is first among the recents it is made from -- a
// copy, put back right after, so the recents SpringBoard keeps and saves never hold it. Each remake also lets the running entry follow the Dock's
// own changes (its recents switched on or off -- the model's reset remakes the list --, an icon kept in its list).
static void (*o_DMAMShownList)(id, SEL, BOOL, BOOL);
static void DMAMShownList(id self, SEL _cmd, BOOL continuity, BOOL notify) {
    if (![NSThread isMainThread]) { o_DMAMShownList(self, _cmd, continuity, notify); return; }
    gDMAMModelSeen = self;
    MSBDActMonSpot spot = DMAMSpotFor(self);
    id was = nil; NSMutableOrderedSet *with = nil;
    if (spot == MSBDActMonSpotRecents && gDMAMRecentsIvar && DMAMDockIndex() < 0 && DMALIcon()) {   // (never an item without its icon: the view would get none)
        was = object_getIvar(self, gDMAMRecentsIvar);
        with = MSBDActMonRecentsWithOurs(was, DMAMRecentsItem());
        if (with) object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, with);
    }
    @try { o_DMAMShownList(self, _cmd, continuity, notify); }
    @catch (NSException *e) {
        if (!with) @throw;
        object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, was); with = nil;   // (SpringBoard's own list again, and the Dock given it whole)
        gDMAMRecentsPath = 0;
        DMLog([NSString stringWithFormat:@"[amdock] the Dock's recents refused Activity Monitor (%@: %@): its running entry goes after the Dock's apps", e.name, e.reason]);
        SEL reload = NSSelectorFromString(@"_reloadRecentsAndSuggestions");
        if ([self respondsToSelector:reload]) ((void (*)(id, SEL))objc_msgSend)(self, reload); else o_DMAMShownList(self, _cmd, continuity, notify);
    }
    if (with) object_setIvarWithStrongDefault(self, gDMAMRecentsIvar, was);
    if (DMAMSpotFor(self) != gDMAMSpotDone) DMAMRunningSyncSoon(@"the Dock's recents changed");
}
// The Dock's recents view asks for each item's icon (SpringBoard's icon model, by the app's identifier): ours is Activity Monitor's own.
static id (*o_DMAMRecentsIcon)(id, SEL, id);
static id DMAMRecentsIcon(id self, SEL _cmd, id item) {
    id icon = DMAMIsRecentsItem(item) ? DMALIcon() : nil;
    return icon ?: o_DMAMRecentsIcon(self, _cmd, item);
}

#if DEBUG
static void (*o_DMAMDebugDragBegins)(id, SEL, id, id);
static void DMAMDebugDragBegins(id self, SEL _cmd, id interaction, id session) {
    if (DMALIsOurs(DMCall(self, @"icon"))) DMLog([NSString stringWithFormat:@"[amdock] a drag of Activity Monitor begins (from %@)", DMCall(self, @"location")]);
    o_DMAMDebugDragBegins(self, _cmd, interaction, session);
}
#endif

// ---- its menu (App Library and Dock): Open, Add to Dock / Keep in Dock (its running entry) / Remove from Dock ----
static void DMAMAfterMenu(void (^block)(void)) {   // (once the menu has closed -- its preview animates the icon back into its place first)
    __block BOOL ran = NO;
    void (^once)(void) = ^{ if (ran) return; ran = YES; block(); };
    id mgr = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager");
    if (DMMSWHasMethod(object_getClass(mgr), @"performAfterIconContextMenuDismissesUsingBlock:", @"v@:@?"))
        ((void (*)(id, SEL, id))objc_msgSend)(mgr, NSSelectorFromString(@"performAfterIconContextMenuDismissesUsingBlock:"), ^{ dispatch_async(dispatch_get_main_queue(), once); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), once);
}
static UIMenu *DMAMMenu(id location) {
    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:[UIAction actionWithTitle:@"Open" image:[UIImage systemImageNamed:@"macwindow"] identifier:nil handler:^(UIAction *a) {
        DMAMAfterMenu(^{ DMALOpen(location); });
    }]];
    if (gDMAMReady && gDMALOn) {
        BOOL inList = DMAMDockIndex() >= 0;
        // (the running entry's own icon: the one after the Dock's apps, or ours in the Dock's recents)
        BOOL runningHere = DMAMLocationInDock(location) && (DMAMLocationIsDock(location) ? gDMAMTemp : YES);
        MSBDActMonRow row = MSBDActMonMenuRow(inList && !gDMAMTemp, runningHere);
        if (row == MSBDActMonRowRemove) {
            [rows addObject:[UIAction actionWithTitle:@"Remove from Dock" image:[UIImage systemImageNamed:@"minus.circle"] identifier:nil handler:^(UIAction *a) {
                DMAMAfterMenu(^{ DMAMUnkeep(@"Remove from Dock in its menu"); });
            }]];
        } else {
            BOOL keep = row == MSBDActMonRowKeep, room = inList || DMAMDockHasRoom(DMAMDockList(), DMALIcon());
            UIAction *add = [UIAction actionWithTitle:keep ? @"Keep in Dock" : @"Add to Dock" image:[UIImage systemImageNamed:@"plus.circle"] identifier:nil handler:^(UIAction *a) {
                DMAMAfterMenu(^{ DMAMKeep(keep ? @"Keep in Dock in its menu" : @"Add to Dock in its menu"); });
            }];
            if (!room) { add.attributes = UIMenuElementAttributesDisabled; if (@available(iOS 15.0, *)) add.subtitle = @"Dock full"; }
            [rows addObject:add];
        }
    }
    return [UIMenu menuWithTitle:@"" children:@[[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:rows]]];
}

// ---- iPadOS's Command-Tab (1.7.8 item 10, KT 2 Nov: Activity Monitor there while its window exists; the Mac Switcher shows its window already) ----
// While its window exists (open, minimized, or on another desktop) Activity Monitor is one of Command-Tab's apps, with its icon, where its last use
// puts it among them (common/ActMonDock.h MSBDActMonCmdTabIndex: first while its window is the active one). The switcher's view controller is given
// SpringBoard's recents with ours added -- a copy (-[SBCommandTabViewController initWithRecentDisplayItems:]), so SpringBoard's recents controller and
// the data store it persists them to never hold it, as the Dock's running entry (1.7.7). The switcher asks the icon model for each app's icon: while
// it builds, ours is Activity Monitor's (the model itself never holds it). Picked -- Command let go on it, or a tap -- its window comes forward
// (from minimized too; its desktop first when it is on another); Command-Q on it closes the window, as Command-Q quits an app there.
// Our own Command-Tab list: none (the Mac Switcher is Mission Control's, and lists the window already). Whatever Show in App Library says (KT, 1.7.8
// review m2: an open app is in Command-Tab on a Mac however it is kept): its hooks go in at the start, where read (StatusBar.x DMLoadPrefs), not with
// the App Library's and the Dock's on that switch's first on.
static NSArray<NSString *> *gDMAMCmdTabSnapshot;   // (the recents' bundle identifiers when its window was last the active one)
static NSMutableArray<NSString *> *gDMAMCmdTabUsed;   // (the apps seen in front since then: all used after it)
static CFTimeInterval gDMAMCmdTabQuietUntil = 0;     // (no look at the app in front until then: the native windows just handed the screen back)
static int gDMAMCmdTabBuilding = 0;               // (the switcher builds its icons: the icon model answers ours for our identifier)
static BOOL gDMAMCmdTabReady = NO;
static id DMAMCmdTabController(void) {
    Class c = objc_getClass("SBCommandTabController");
    return c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? DMCall(c, @"sharedInstance") : nil;
}
static NSArray<NSString *> *DMAMBundlesOf(id items) {
    NSMutableArray *out = [NSMutableArray array];
    for (id it in DMALItems(items)) { id b = DMCall(it, @"bundleIdentifier"); if ([b isKindOfClass:[NSString class]]) [out addObject:b]; }
    return out;
}
static NSArray<NSString *> *DMAMRecentsNow(void) {   // (SpringBoard's own recents, as Command-Tab takes them)
    return DMAMBundlesOf(DMCall(DMALIvarObj(DMAMCmdTabController(), "_recentDisplayItemsController"), @"recentDisplayItems"));
}
// Its window became the active one (ActivityMonitor.h, the window's onActiveChanged): the recents as they are now -- whatever comes to the front later
// is used after it.
static void DMAMCmdTabNoteActive(void) { if (gDMAMCmdTabReady) { gDMAMCmdTabSnapshot = DMAMRecentsNow(); gDMAMCmdTabUsed = [NSMutableArray array]; } }
static BOOL DMAMActiveNow(void) { return [DMNativeActiveApp() isKindOfClass:[DMActivityMonitorWindow class]]; }
// Since then, while its window is there and neither it nor another native window (Finder) is the active one: the app in front, seen every 0.2 s by
// the watcher (DMSyncWindowsForLibraryBody) once SpringBoard has settled -- no workspace transaction, no switcher transition for 0.35 s, the App
// Library and the App Switcher gone (as DMSMBarsSettleCheck) -- and not in the first 0.5 s after the native windows handed the screen back to the
// apps (a touch on another app's window brings that one forward only as the finger lifts; the app in front behind them until then is not used).
// What the recents cannot tell (common/ActMonDock.h, MSBDActMonCmdTabIndex's usedSince); also an app picked in Command-Tab, at once.
static void DMAMCmdTabUsedApp(NSString *b) {
    if (![b isKindOfClass:[NSString class]] || !b.length || !gDMAMCmdTabUsed || [gDMAMCmdTabUsed containsObject:b]) return;
    [gDMAMCmdTabUsed addObject:b];
    DMLog([NSString stringWithFormat:@"[amcmdtab] %@ in front since Activity Monitor was: after it in Command-Tab", b]);
}
static void DMAMCmdTabTick(void) {
    if (!gDMAMCmdTabReady || !gDMAMCmdTabUsed || MSBDCoreNativeActiveWindow() || !DMAMWindowExists()) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now < gDMAMCmdTabQuietUntil || DMSMWorkspaceBusy() || now - MSBDCoreSwitcherEventAt() < 0.35 || DMSwitcherVisible() || DMLibraryVisible()) return;
    DMAMCmdTabUsedApp([DMActiveApp() bundleIdentifier]);
}
static void DMAMCmdTabAppsForward(void) { gDMAMCmdTabQuietUntil = CACurrentMediaTime() + 0.5; }   // (NativeWindow.h, DMNativeSetActive(nil))
static id (*o_DMAMCmdTabInit)(id, SEL, id);
static id DMAMCmdTabInit(id self, SEL _cmd, id items) {
    id with = items, ours = gDMAMCmdTabReady && DMAMWindowExists() && DMALIcon() ? DMAMRecentsItem() : nil;   // (whatever Show in App Library says)
    NSUInteger at = NSNotFound;
    if (ours && ([items isKindOfClass:[NSOrderedSet class]] || [items isKindOfClass:[NSArray class]]) && ![DMALItems(items) containsObject:ours]) {
        at = MSBDActMonCmdTabIndex(DMAMBundlesOf(items), gDMAMCmdTabSnapshot, gDMAMCmdTabUsed, DMAMActiveNow());
        id m = [items mutableCopy];
        at = MIN(at, (NSUInteger)[m count]);
        [m insertObject:ours atIndex:at];
        with = m;
    }
    gDMAMCmdTabBuilding++;
    id r = nil;
    @try { r = o_DMAMCmdTabInit(self, _cmd, with); } @finally { gDMAMCmdTabBuilding--; }
    if (with != items) { DM_FEATURE_MARK("actmon-cmdtab"); DMLog([NSString stringWithFormat:@"[amcmdtab] Command-Tab: Activity Monitor at %lu of %lu (%@)", (unsigned long)at, (unsigned long)[with count], DMAMActiveNow() ? @"its window is the active one" : @"by its last use"]); }
    return r;
}
// (the switcher's own builds of its icons: its view, an icon model change)
static void (*o_DMAMCmdTabViewDidLoad)(id, SEL);
static void DMAMCmdTabViewDidLoad(id self, SEL _cmd) { gDMAMCmdTabBuilding++; @try { o_DMAMCmdTabViewDidLoad(self, _cmd); } @finally { gDMAMCmdTabBuilding--; } }
static void (*o_DMAMCmdTabModelChanged)(id, SEL, id);
static void DMAMCmdTabModelChanged(id self, SEL _cmd, id n) { gDMAMCmdTabBuilding++; @try { o_DMAMCmdTabModelChanged(self, _cmd, n); } @finally { gDMAMCmdTabBuilding--; } }
// The icon model's lookups while the switcher builds: ours for our identifier (each logged once in debug builds: which one the switcher asks).
#define DMAM_CMDTAB_LOOKUP(N, SELNAME) \
    static id (*o_DMAMLookup##N)(id, SEL, id); \
    static id DMAMLookup##N(id self, SEL _cmd, id ident) { \
        if (gDMAMCmdTabBuilding && [ident isEqual:kDMALActMonIdentifier]) { id i = DMALIcon(); \
            static BOOL told = NO; if (i && !told) { told = YES; DMLog(@"[amcmdtab] the switcher asked the icon model for Activity Monitor's icon (" SELNAME ")"); } \
            if (i) return i; } \
        return o_DMAMLookup##N(self, _cmd, ident); }
DMAM_CMDTAB_LOOKUP(0, "applicationIconForBundleIdentifier:")
DMAM_CMDTAB_LOOKUP(1, "expectedIconForDisplayIdentifier:")
DMAM_CMDTAB_LOOKUP(2, "leafIconForIdentifier:")
// Its window forward: from minimized too ([w show]); on another desktop, that desktop first (the Mac Switcher's switch); none: opened.
static void DMAMBringForward(NSString *why) {
    for (DMNativeWindow *w in MSBDCoreNativeWindows()) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) { [w show]; DMLog([NSString stringWithFormat:@"[amcmdtab] its window forward (%@)", why]); return; }
    for (DMNativeWindow *w in [MSBDCoreMSWAwayNatives() copy]) {
        if (![w isKindOfClass:[DMActivityMonitorWindow class]]) continue;
        NSNumber *did = MSBDCoreMSWNativeDeskOf(w);
        NSUInteger at = DMMSWForMain() && DMMSWMulti() && [did isKindOfClass:[NSNumber class]] ? [MSBDCoreMSWDesks() indexOfObject:did] : NSNotFound;   // (the iPad's desktops, 1.8.7)
        __weak DMNativeWindow *ww = w;
        void (^then)(void) = ^{ DMNativeWindow *x = ww; if (x && [MSBDCoreNativeWindows() containsObject:x]) [x show]; };
        DMLog([NSString stringWithFormat:@"[amcmdtab] its window is on another desktop: that desktop, then the window (%@)", why]);
        if (at == NSNotFound || at == MSBDCoreMSWCur()) then(); else DMMSWSwitchTo(at, @"Command-Tab", then);
        return;
    }
    DMActivityMonitorOpen();
}
// Picked -- a tap on it (-viewController:selectedApplicationWithDisplayItem:) or Command let go on it (-launchCurrentSelectedApplication): the
// switcher goes and its window comes forward; never SpringBoard's launch of an app by its identifier. Hooked here, whatever the engine (StatusBar.x's
// own hooks of the same calls are an engine's only).
static BOOL DMAMCmdTabPicked(id controller, id item) {
    if (!gDMAMCmdTabReady || !DMAMIsRecentsItem(item)) return NO;
    if ([controller respondsToSelector:@selector(dismiss)]) ((void (*)(id, SEL))objc_msgSend)(controller, @selector(dismiss));
    dispatch_async(dispatch_get_main_queue(), ^{ DMAMBringForward(@"Command-Tab"); });
    return YES;
}
// Another app picked while a native window is the active one -- with Activity Monitor first in the list, Command-Tab's own pick is the app in front
// behind it: SpringBoard has nothing to switch, and the native windows stayed in front (iPadOS 16.7.7, Stage Manager). After SpringBoard's own pick
// they step back, as from the Dock: every engine -- StatusBar.x's hooks, which do it before theirs and read the active window first, are an engine's only.
static void DMAMCmdTabOtherPicked(id item) { if (!item) return; DMNativeStepBack(@"an app picked in Command-Tab"); DMAMCmdTabUsedApp(DMCall(item, @"bundleIdentifier")); }
static void (*o_DMAMCmdTabSelected)(id, SEL, id, id);
static void DMAMCmdTabSelected(id self, SEL _cmd, id vc, id item) {
    if (DMAMCmdTabPicked(self, item)) return;
    o_DMAMCmdTabSelected(self, _cmd, vc, item);
    DMAMCmdTabOtherPicked(item);
}
static void (*o_DMAMCmdTabLaunch)(id, SEL);
static void DMAMCmdTabLaunch(id self, SEL _cmd) {
    id item = DMCmdTabSelectedItem(DMALIvarObj(self, "_commandTabViewController"));
    if (DMAMCmdTabPicked(self, item)) return;
    o_DMAMCmdTabLaunch(self, _cmd);
    DMAMCmdTabOtherPicked(item);
}
// Command-Tab brought up while its window is the active one: the switcher's first pick skips it, as SpringBoard's skips the app in front. With an
// engine's windows SpringBoard has no app in front (the Home Screen is under them) and starts on the list's first app -- ours, then: a quick Command-Tab
// picked Activity Monitor itself and nothing changed (iPadOS 16.7.7, Aerial). With Stage Manager it starts on the app behind it already. Only when
// the switcher's list is made anew (no list before): a Tab while it is up moves on as before.
static void (*o_DMAMCmdTabActivate)(id, SEL, BOOL);
static void DMAMCmdTabActivate(id self, SEL _cmd, BOOL forward) {
    id before = DMALIvarObj(self, "_commandTabViewController");
    o_DMAMCmdTabActivate(self, _cmd, forward);
    id vc = DMALIvarObj(self, "_commandTabViewController");
#if MSBD_EXT15
    if (DM_EXT15 && !before && [vc isKindOfClass:[UIViewController class]]) MSBExt15CmdTabShown(vc);   // (the iPadOS 15 TV desktop: the strip shows where the pointer is)
#endif
    if (before || !vc || !forward || !gDMAMCmdTabReady || !DMAMActiveNow() || !DMAMIsRecentsItem(DMCmdTabSelectedItem(vc))) return;
    if (!DMMSWHasMethod(object_getClass(self), @"next", @"v@:")) return;
    ((void (*)(id, SEL))objc_msgSend)(self, NSSelectorFromString(@"next"));
    DMLog(@"[amcmdtab] Command-Tab started on Activity Monitor, the active window: its first pick is the next app");
}
// Command-Q on it in the switcher: its window closes (an app is quit there), and it leaves the switcher's list.
static void (*o_DMAMCmdTabRemove)(id, SEL);
static void DMAMCmdTabRemove(id self, SEL _cmd) {
    id vc = DMALIvarObj(self, "_commandTabViewController");
    id item = DMCmdTabSelectedItem(vc);
    if (!DMAMIsRecentsItem(item)) {
        NSString *bid = [item respondsToSelector:NSSelectorFromString(@"bundleIdentifier")] ? DMCall(item, @"bundleIdentifier") : nil;
        o_DMAMCmdTabRemove(self, _cmd);
        if ([bid isKindOfClass:[NSString class]] && bid.length) DMQuitPurgeFromCmdTab(bid);
        return;
    }
    DMLog(@"[amcmdtab] Command-Q on Activity Monitor in the switcher: its window closes");
    if ([vc respondsToSelector:NSSelectorFromString(@"removeDisplayItem:")]) ((void (*)(id, SEL, id))objc_msgSend)(vc, NSSelectorFromString(@"removeDisplayItem:"), item);
    for (DMNativeWindow *w in [MSBDCoreNativeWindows() copy]) if ([w isKindOfClass:[DMActivityMonitorWindow class]]) [w close];
}
static void DMAMCmdTabInstall(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    // (SpringBoard's own model class, by its name: never its instance -- this runs in our constructor, inside SpringBoard's start, and asking for
    //  SBIconController's shared instance there hung SpringBoard before its first frame, iPadOS 15.6.1, debug ui01)
    NSString *modelClass = objc_getClass("SBIconModel") ? @"SBIconModel" : objc_getClass("SBHIconModel") ? @"SBHIconModel" : nil;
    BOOL init = DMALHook(@"SBCommandTabViewController", @"initWithRecentDisplayItems:", @"@@:@", (IMP)DMAMCmdTabInit, (IMP *)&o_DMAMCmdTabInit);
    BOOL view = init && DMALHook(@"SBCommandTabViewController", @"viewDidLoad", @"v@:", (IMP)DMAMCmdTabViewDidLoad, (IMP *)&o_DMAMCmdTabViewDidLoad);
    if (init) DMALHook(@"SBCommandTabViewController", @"iconModelDidChange:", @"v@:@", (IMP)DMAMCmdTabModelChanged, (IMP *)&o_DMAMCmdTabModelChanged);
    int lookups = 0;
    if (init && modelClass) {
        lookups += DMALHook(modelClass, @"applicationIconForBundleIdentifier:", @"@@:@", (IMP)DMAMLookup0, (IMP *)&o_DMAMLookup0);
        lookups += DMALHook(modelClass, @"expectedIconForDisplayIdentifier:", @"@@:@", (IMP)DMAMLookup1, (IMP *)&o_DMAMLookup1);
        lookups += DMALHook(modelClass, @"leafIconForIdentifier:", @"@@:@", (IMP)DMAMLookup2, (IMP *)&o_DMAMLookup2);
    }
    BOOL quit = init && DMALHook(@"SBCommandTabController", @"removeCurrentSelectedApplication", @"v@:", (IMP)DMAMCmdTabRemove, (IMP *)&o_DMAMCmdTabRemove);
    BOOL picks = init && DMALHook(@"SBCommandTabController", @"viewController:selectedApplicationWithDisplayItem:", @"v@:@@", (IMP)DMAMCmdTabSelected, (IMP *)&o_DMAMCmdTabSelected)
                      && DMALHook(@"SBCommandTabController", @"launchCurrentSelectedApplication", @"v@:", (IMP)DMAMCmdTabLaunch, (IMP *)&o_DMAMCmdTabLaunch);
    BOOL start = picks && DMALHook(@"SBCommandTabController", @"_activateWithForwardDirection:", @"v@:B", (IMP)DMAMCmdTabActivate, (IMP *)&o_DMAMCmdTabActivate);
    gDMAMCmdTabReady = init && view && picks && lookups > 0 && DMAMRecentsItem() != nil;   // (never in the list without its pick: SpringBoard would launch a bundle that is no app)
    DMLog([NSString stringWithFormat:@"[amcmdtab] Activity Monitor in Command-Tab: %@ (the list %@, its view %@, picks %@, the icon model's lookups %d of 3 on %@, Command-Q %@, the first pick %@)", gDMAMCmdTabReady ? @"ready" : @"NOT here",
           init ? @"hooked" : @"NOT as read", view ? @"hooked" : @"NOT hooked", picks ? @"hooked" : @"NOT hooked", lookups, modelClass ?: @"no model", quit ? @"hooked" : @"NOT hooked", start ? @"hooked" : @"NOT hooked"]);
}

// ---- switched on / off (DMALApplyPref): the hooks go in the first time; off takes it out of the Dock (the record stays) ----
static void DMAMApply(BOOL on) {
    static BOOL hooked = NO;
    if (on && !hooked && DMALIconClass()) {
        hooked = YES;
        NSMutableArray *stores = [NSMutableArray array]; BOOL desired = NO;
        BOOL save = DMAMHookStores(&desired, stores);
        BOOL allowed = save && DMALHook(@"SBFolder", @"iconListModel:isAllowedToContainIcon:", @"B@:@@", (IMP)DMAMAllowed, (IMP *)&o_DMAMAllowed);
        BOOL drop = allowed && DMALHook(@"SBIconDragManager", @"canAcceptDropInSession:inIconListView:", @"B@:@@", (IMP)DMAMCanAccept, (IMP *)&o_DMAMCanAccept);
        BOOL drag = allowed && DMALHook(@"SBIconView", @"dragInteraction:session:didEndWithOperation:", @"v@:@@Q", (IMP)DMAMDragEnded, (IMP *)&o_DMAMDragEnded);
#if DEBUG
        DMALHook(@"SBIconView", @"dragInteraction:sessionWillBegin:", @"v@:@@", (IMP)DMAMDebugDragBegins, (IMP *)&o_DMAMDebugDragBegins);
#endif
        gDMAMReady = save && desired && allowed;   // (never in the Dock without its layout kept clean and the Dock-only rule)
        DMLog([NSString stringWithFormat:@"[amdock] Activity Monitor in the Dock: %@ (store's save %@ [%@], desired %@, Dock only %@, drops %@, drag out %@)", gDMAMReady ? @"ready" : @"NOT possible here",
               save ? @"hooked" : @"NOT hooked", [stores componentsJoinedByString:@", "], desired ? @"hooked" : @"NOT hooked", allowed ? @"hooked" : @"NOT hooked",
               drop ? @"hooked" : @"NOT hooked (the folder's rule only)", drag ? @"hooked" : @"NOT hooked (Remove from Dock only)"]);
        // (its running entry in the Dock's recents, 1.7.7: SpringBoard's recents model and the Dock's recents view as read on 18.5 -- after the Dock's
        //  apps where they are not)
        BOOL shown = gDMAMReady && DMALHook(@"SBFloatingDockSuggestionsModel", @"_updateCurrentDisplayItemsAfterContinuityChange:notifyDelegate:", @"v@:BB", (IMP)DMAMShownList, (IMP *)&o_DMAMShownList);
        BOOL icons = shown && DMALHook(@"SBFloatingDockSuggestionsViewController", @"_iconForDisplayItem:", @"@@:@", (IMP)DMAMRecentsIcon, (IMP *)&o_DMAMRecentsIcon);
        Ivar iv = class_getInstanceVariable(objc_getClass("SBFloatingDockSuggestionsModel"), "_currentRecentDisplayItems");
        const char *ivt = iv ? ivar_getTypeEncoding(iv) : NULL;
        gDMAMRecentsIvar = (ivt && ivt[0] == '@') ? iv : NULL;
        id item = icons && gDMAMRecentsIvar ? DMAMRecentsItem() : nil;   // (asked only where the recents path is in: every start ran it before, hooks or not)
        gDMAMRecentsPath = item ? 1 : 0;
        if (gDMAMReady) DMLog([NSString stringWithFormat:@"[amdock] its running entry: %@ (recents' list %@, icons %@, their recents %@, display item %@)",
                               gDMAMRecentsPath == 1 ? @"the Dock's recents while shown, else after the Dock's apps" : @"after the Dock's apps", shown ? @"hooked" : @"NOT hooked",
                               icons ? @"hooked" : @"NOT hooked", gDMAMRecentsIvar ? @"read" : @"NOT as read", item ? @"made" : icons && gDMAMRecentsIvar ? @"NOT made" : @"not asked"]);
        // (SpringBoard lays out its Home Screen during its start, on the main thread: the look begins once the main queue runs, 3 s on)
        if (gDMAMReady) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMAMStartLook(0); });
    }
    if (!gDMAMReady) return;
    if (!on) { DMAMRunningSync(@"Show in App Library switched off"); DMAMDockTakeOut(@"Show in App Library switched off", NO); }
    else if (gDMAMStarted) { gDMAMListPutIn = nil; DMAMDockCheck(@"Show in App Library switched on"); DMAMRunningSync(@"Show in App Library switched on"); }
}

#if DEBUG
// ---- debug triggers (amdbg_..., from DMRunTrigger): the Dock's state, its menu's actions, typing in the App Library's search, the app-folder scan ----
static UITextField *DMAMLibrarySearchField(void) {   // (the App Library's search field: a text field under a view of the App Library's)
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
            if (![v isKindOfClass:[UITextField class]] || !v.window || v.hidden) continue;
            if ([NSStringFromClass([v class]) isEqualToString:@"SBHSearchTextField"]) return (UITextField *)v;   // (18.5: the App Library's own field class)
            for (UIView *a = v.superview; a; a = a.superview) if ([NSStringFromClass([a class]) containsString:@"Library"]) return (UITextField *)v;
        }
    }
    return nil;
}
static void DMAMDebugScan(void);
static void DMAMDebugTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"amdbg_dock"]) {
        id model = DMAMModel(), dock = DMAMDockList(), icon = gDMALIcon;
        SEL track = NSSelectorFromString(@"isTrackingIcon:"), leaf = NSSelectorFromString(@"leafIconForIdentifier:");
        BOOL tracked = icon && [model respondsToSelector:track] && ((BOOL (*)(id, SEL, id))objc_msgSend)(model, track, icon);
        id byId = [model respondsToSelector:leaf] ? ((id (*)(id, SEL, id))objc_msgSend)(model, leaf, kDMALActMonIdentifier) : nil;
        id ignored = DMCall(DMCall(model, @"rootFolder"), @"ignoredList");
        BOOL inIgnored = icon && [DMAMIconsOf(ignored) indexOfObjectIdenticalTo:icon] != NSNotFound;
        SEL maxSel = NSSelectorFromString(@"maxNumberOfIcons");
        DMLog([NSString stringWithFormat:@"[amdbg] ready %d started %d on %d; record %ld; in the Dock at %ld of %lu (max %@, list %@ %@); model tracks it %d, leafIconForIdentifier %@, in the ignored list %d; room %d",
               gDMAMReady, gDMAMStarted, gDMALOn, (long)DMAMRecordRead(), (long)DMAMDockIndex(), (unsigned long)DMAMIconsOf(dock).count,
               [dock respondsToSelector:maxSel] ? @(((NSUInteger (*)(id, SEL))objc_msgSend)(dock, maxSel)) : @"?", NSStringFromClass([dock class]), DMCall(dock, @"uniqueIdentifier"),
               tracked, byId ? (byId == icon ? @"ours" : NSStringFromClass([byId class])) : @"nil", inIgnored, DMAMDockHasRoom(dock, DMALIcon())]);
        NSArray *models = DMAMRecentsModels(); id m = models.firstObject;
        NSArray *spots = @[@"none", @"the recents", @"after the Dock's apps"];
        DMLog([NSString stringWithFormat:@"[amdbg] running entry: window %d, kept %d, belongs %@ (last put %@); in the Dock's list %d, in the recents %d (path %d, %lu models, recents shown %d, the shown list has ours %d)",
               DMAMWindowExists(), DMAMKept(), spots[DMAMSpotFor(m)], spots[gDMAMSpotDone], gDMAMTemp, gDMAMInRecents, gDMAMRecentsPath, (unsigned long)models.count, DMAMRecentsShownBy(m), DMAMRecentsShowOurs(m)]);
    }
    else if ([cmd isEqualToString:@"amdbg_recents"]) {   // the Dock's recents: each model's shown list (ours at, of), and the Dock's recents view's own list
        for (id m in DMAMRecentsModels()) {
            NSArray *items = DMALItems(DMCall(m, @"currentDisplayItems")); NSInteger at = -1;
            for (NSUInteger i = 0; i < items.count; i++) if (DMAMIsRecentsItem(items[i])) at = (NSInteger)i;
            id vc = DMCall(m, @"delegate"); NSArray *icons = DMAMIconsOf(DMCall(vc, @"suggestionsIconListModel"));
            NSUInteger vi = gDMALIcon ? [icons indexOfObjectIdenticalTo:gDMALIcon] : NSNotFound;
            DMLog([NSString stringWithFormat:@"[amdbg] recents model %p: enabled %d, max %@, shown %lu (ours at %ld); its recents %lu; view %@: %lu icons (ours at %ld), parked %lu",
                   m, DMAMRecentsShownBy(m), [m respondsToSelector:NSSelectorFromString(@"maxSuggestions")] ? [m valueForKey:@"maxSuggestions"] : @"?", (unsigned long)items.count, (long)at,
                   (unsigned long)DMALItems(DMCall(m, @"currentRecentDisplayItems")).count, vc ? NSStringFromClass([vc class]) : @"none", (unsigned long)icons.count,
                   vi == NSNotFound ? -1L : (long)vi, (unsigned long)[DMCall(vc, @"deferredIconUpdates") count]]);
        }
    }
    else if ([cmd hasPrefix:@"amdbg_cmdtab_"]) {   // amdbg_cmdtab_<1|0>: iPadOS's Command-Tab switcher shown (as Command-Tab shows it) / dismissed without a switch, and
                                                   // whether its apps include Activity Monitor (read-only otherwise)
        Class c = objc_getClass("SBCommandTabController");
        id ct = c && DMMSWHasMethod(object_getClass((id)c), @"sharedInstance", @"@@:") ? DMCall(c, @"sharedInstance") : nil;
        if (!ct || !DMMSWHasMethod(object_getClass(ct), @"_activateWithForwardDirection:", @"v@:B") || !DMMSWHasMethod(object_getClass(ct), @"dismiss", @"v@:")) { DMLog(@"[amdbg] no Command-Tab controller as read"); return; }
        if ([cmd hasSuffix:@"1"]) ((void (*)(id, SEL, BOOL))objc_msgSend)(ct, NSSelectorFromString(@"_activateWithForwardDirection:"), YES);
        else ((void (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"dismiss"));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id vc = DMALIvarObj(ct, "_commandTabViewController");
            NSArray *items = DMALItems(DMALIvarObj(vc, "_recentDisplayItems")); BOOL ours = NO;
            for (id it in items) if (DMAMIsRecentsItem(it)) ours = YES;
            BOOL visible = DMMSWHasMethod(object_getClass(ct), @"isVisible", @"B@:") && ((BOOL (*)(id, SEL))objc_msgSend)(ct, NSSelectorFromString(@"isVisible"));
            DMLog([NSString stringWithFormat:@"[amdbg] Command-Tab: visible %d, %lu apps, Activity Monitor among them %d", visible, (unsigned long)items.count, ours]);
        });
    }
    else if ([cmd isEqualToString:@"amdbg_add"] || [cmd isEqualToString:@"amdbg_keep"]) DMAMKeep(@"debug");
    else if ([cmd hasPrefix:@"amdbg_addat_"]) { if (DMAMDockPutIn([[cmd substringFromIndex:12] integerValue], @"debug")) { DMAMRecordWrite(DMAMDockIndex(), @"debug"); DMAMSaveLayout(); } }
    else if ([cmd isEqualToString:@"amdbg_remove"]) DMAMUnkeep(@"debug");
    else if ([cmd isEqualToString:@"amdbg_sync"]) DMAMRunningSync(@"debug");
    else if ([cmd hasPrefix:@"amdbg_dockrecents_"]) {   // amdbg_dockrecents_<0|1>: Settings' "Show Suggested and Recent Apps in Dock", the way its switch sets it
                                                        // (SBFloatingDockDefaults recentsEnabled; the recents model follows the defaults)
        id d = DMCall(DMCall(objc_getClass("SBDefaults"), @"localDefaults"), @"floatingDockDefaults");
        SEL get = NSSelectorFromString(@"recentsEnabled"), set = NSSelectorFromString(@"setRecentsEnabled:");
        if (![d respondsToSelector:get] || ![d respondsToSelector:set]) { DMLog(@"[amdbg] no floating Dock defaults with recentsEnabled here"); return; }
        BOOL before = ((BOOL (*)(id, SEL))objc_msgSend)(d, get);
        ((void (*)(id, SEL, BOOL))objc_msgSend)(d, set, [[cmd substringFromIndex:18] boolValue]);
        DMLog([NSString stringWithFormat:@"[amdbg] Show Suggested and Recent Apps in Dock: %d -> %d", before, ((BOOL (*)(id, SEL))objc_msgSend)(d, get)]);
    }
    else if ([cmd isEqualToString:@"amdbg_menu"]) {
        for (NSString *loc in @[@"SBIconLocationAppLibrary", @"SBIconLocationFloatingDock", @"SBIconLocationFloatingDockSuggestions"]) {
            NSMutableArray *t = [NSMutableArray array];
            for (UIMenu *sec in DMAMMenu(loc).children) for (UIMenuElement *e in ([sec isKindOfClass:[UIMenu class]] ? sec.children : @[sec])) {
                UIAction *a = [e isKindOfClass:[UIAction class]] ? (UIAction *)e : nil;
                NSString *sub = nil; if (@available(iOS 15.0, *)) sub = a.subtitle;
                [t addObject:[NSString stringWithFormat:@"%@%@%@", e.title, a && (a.attributes & UIMenuElementAttributesDisabled) ? @" (greyed)" : @"", sub.length ? [NSString stringWithFormat:@" \"%@\"", sub] : @""]];
            }
            DMLog([NSString stringWithFormat:@"[amdbg] menu at %@: %@", loc, [t componentsJoinedByString:@" | "]]);
        }
    }
    else if ([cmd hasPrefix:@"amdbg_type_"]) {   // amdbg_type_<text>_<ms>: the App Library's search field gets the text one letter every <ms> ms (as typed)
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        NSString *text = q.firstObject ?: @""; double ms = q.count > 1 ? [q[1] doubleValue] : 100.0;
        UITextField *f = DMAMLibrarySearchField();
        if (!f) { DMLog(@"[amdbg] no App Library search field on screen"); return; }
        if (!f.isFirstResponder) [f becomeFirstResponder];
        DMLog([NSString stringWithFormat:@"[amdbg] typing \"%@\" into the App Library's search, a letter every %.0f ms", text, ms]);
        for (NSUInteger i = 0; i < text.length; i++) {
            NSString *ch = [text substringWithRange:NSMakeRange(i, 1)];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.15 + ms / 1000.0 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [f insertText:ch]; });
        }
    }
    else if ([cmd hasPrefix:@"amdbg_back_"]) {   // amdbg_back_<n>_<ms>: <n> backspaces, one every <ms> ms
        NSArray *q = [[cmd substringFromIndex:11] componentsSeparatedByString:@"_"];
        NSInteger n = [q.firstObject integerValue]; double ms = q.count > 1 ? [q[1] doubleValue] : 100.0;
        UITextField *f = DMAMLibrarySearchField();
        if (!f) { DMLog(@"[amdbg] no App Library search field on screen"); return; }
        for (NSInteger i = 0; i < n; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.15 + ms / 1000.0 * i) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [f deleteBackward]; });
    }
    else if ([cmd isEqualToString:@"amdbg_search"]) {   // what the search list shows now: its text, and whether Activity Monitor is in its list
        UITextField *f = DMAMLibrarySearchField();
        DMLog([NSString stringWithFormat:@"[amdbg] search field \"%@\" (first responder %d); the list's last result had Activity Monitor: %d", f.text, f.isFirstResponder, gDMALShown]);
    }
    else if ([cmd isEqualToString:@"amdbg_scan"]) DMAMDebugScan();
    else if ([cmd hasPrefix:@"amdbg_simdrop_"]) {   // amdbg_simdrop_<dock|page>: SpringBoard's own simulated icon drag (its test calls) of our icon view on
                                                   // screen, dropped into the Dock's list or the Home Screen page's -- what SpringBoard's drop does with it
        BOOL toDock = [cmd hasSuffix:@"dock"];
        id drags = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconDragManager");
        Class ivc = objc_getClass("SBIconView"), lvc = objc_getClass("SBIconListView");
        UIView *source = nil, *target = nil;
        id dock = DMAMDockList(), firstPage = [DMCall(DMCall(DMAMModel(), @"rootFolder"), @"lists") firstObject];
        for (UIWindow *w in DMAllWindows()) {
            if (w.hidden) continue;
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (!source && ivc && [v isKindOfClass:ivc] && DMALIsOurs(DMCall(v, @"icon")) && v.window) source = v;
                if (!target && lvc && [v isKindOfClass:lvc] && v.window && DMCall(v, @"model") == (toDock ? dock : firstPage)) target = v;
            }
        }
        SEL start = NSSelectorFromString(@"simulateDragStartedFromIconView:"), pause = NSSelectorFromString(@"simulateIconDragWithIdentifier:didPauseAtLocation:inIconListView:");
        SEL drop = NSSelectorFromString(@"simulatePerformIconDropWithIdentifier:inIconListView:"), end = NSSelectorFromString(@"simulateIconDraggingEndedWithIdentifier:");
        if (!source || !target || ![drags respondsToSelector:start] || ![drags respondsToSelector:pause] || ![drags respondsToSelector:drop] || ![drags respondsToSelector:end]) {
            DMLog([NSString stringWithFormat:@"[amdbg] simulated drop: source %@, target %@ (%@), calls %d", source ? DMCall(source, @"location") : @"none", target ? NSStringFromClass([target class]) : @"none", toDock ? @"Dock" : @"page", [drags respondsToSelector:start]]);
            return;
        }
        id ident = ((id (*)(id, SEL, id))objc_msgSend)(drags, start, source);
        DMLog([NSString stringWithFormat:@"[amdbg] simulated drag from %@: %@", DMCall(source, @"location"), ident]);
        if (!ident) return;
        CGPoint at = CGPointMake(CGRectGetMaxX(target.bounds) - 10.0, CGRectGetMidY(target.bounds));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ((void (*)(id, SEL, id, CGPoint, id))objc_msgSend)(drags, pause, ident, at, target);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                ((void (*)(id, SEL, id, id))objc_msgSend)(drags, drop, ident, target);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    ((void (*)(id, SEL, id))objc_msgSend)(drags, end, ident);
                    DMLog([NSString stringWithFormat:@"[amdbg] simulated drop into the %@ done: in the Dock at %ld", toDock ? @"Dock" : @"page", (long)DMAMDockIndex()]);
                });
            });
        });
    }
    else if ([cmd isEqualToString:@"amdbg_views"]) {   // its icon views on screen: where, and what SpringBoard says about dragging them
        Class ivc = objc_getClass("SBIconView");
        id drags = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconDragManager");
        for (UIWindow *w in DMAllWindows()) {
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) {
                UIView *v = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:v.subviews];
                if (!ivc || ![v isKindOfClass:ivc] || !DMALIsOurs(DMCall(v, @"icon"))) continue;
                SEL can = NSSelectorFromString(@"canBeginDrags"), mgrCan = NSSelectorFromString(@"iconViewCanBeginDrags:");
                BOOL c1 = [v respondsToSelector:can] && ((BOOL (*)(id, SEL))objc_msgSend)(v, can);
                BOOL c2 = [drags respondsToSelector:mgrCan] && ((BOOL (*)(id, SEL, id))objc_msgSend)(drags, mgrCan, v);
                UIDragInteraction *di = DMCall(v, @"dragInteraction");
                id del = DMCall(v, @"delegate"), dragDel = DMCall(v, @"dragDelegate");
                DMLog([NSString stringWithFormat:@"[amdbg] icon view in %@ (%@) at %@: canBeginDrags %d, drag manager says %d, drag interaction %@ enabled %d, delegate %@, drag delegate %@, editing %d",
                       NSStringFromClass([w class]), DMCall(v, @"location"), NSStringFromCGRect([v convertRect:v.bounds toView:nil]), c1, c2, di ? @"yes" : @"no", di.enabled,
                       NSStringFromClass([del class]), NSStringFromClass([dragDel class]),
                       [v respondsToSelector:NSSelectorFromString(@"isEditing")] && ((BOOL (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"isEditing"))]);
            }
        }
    }
    else if ([cmd isEqualToString:@"amdbg_windows"]) {
        NSMutableArray *t = [NSMutableArray array];
        for (DMNativeWindow *w in MSBDCoreNativeWindows()) [t addObject:[NSString stringWithFormat:@"%@%@%@", w.title, w.hidden ? @" (hidden)" : @"", w == MSBDCoreNativeActiveWindow() ? @" (active)" : @""]];
        DMLog([NSString stringWithFormat:@"[amdbg] native windows, back to front: %@; active app %@", [t componentsJoinedByString:@", "], DMNativeActiveApp().title]);
    }
}
// Finder's On My iPad app-folder scan (Finder.h DMFinderAppFoldersScan), step by step with the time each takes, in SpringBoard, off the main thread
// (5.2 s on iPadOS 15.6.1 from Finder, 57 ms for the same calls from a command-line tool as mobile).
static double DMAMms(void) { return CACurrentMediaTime() * 1000.0; }
static void DMAMDebugScan(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableString *out = [NSMutableString string];
        double t0 = DMAMms(), a = DMAMms();
        NSSet *hidden = DMFinderHiddenApps();
        [out appendFormat:@"hidden apps %.1f ms; ", DMAMms() - a];
        a = DMAMms();
        NSArray *proxies = DMCall(DMCall(objc_getClass("LSApplicationWorkspace"), @"defaultWorkspace"), @"allInstalledApplications");
        [out appendFormat:@"allInstalledApplications %lu in %.1f ms; ", (unsigned long)proxies.count, DMAMms() - a];
        SEL infoKey = NSSelectorFromString(@"objectForInfoDictionaryKey:ofClass:"), sharing = NSSelectorFromString(@"fileSharingEnabled"), inPlace = NSSelectorFromString(@"supportsOpenInPlace");
        Class meta = objc_getClass("FPAppMetadata"); SEL custom = NSSelectorFromString(@"_localizedCustomDisplayNameForAppProxy:");
        BOOL askCustom = meta && [meta respondsToSelector:custom];
        double tShare = 0, tPlace = 0, tInfo = 0, tData = 0, tCustom = 0, tName = 0, tNorm = 0, tDir = 0, worst = 0; int cand = 0; NSString *worstWhat = @"";
        for (id proxy in proxies) {
            a = DMAMms(); BOOL share = [proxy respondsToSelector:sharing] && ((BOOL (*)(id, SEL))objc_msgSend)(proxy, sharing); tShare += DMAMms() - a;
            BOOL ok = NO;
            if (share) {
                a = DMAMms();
                if ([proxy respondsToSelector:inPlace]) ok = ((BOOL (*)(id, SEL))objc_msgSend)(proxy, inPlace);
                else { id rec = DMCall(proxy, @"correspondingApplicationRecord"); if (rec && [rec respondsToSelector:inPlace]) ok = ((BOOL (*)(id, SEL))objc_msgSend)(rec, inPlace); }
                tPlace += DMAMms() - a;
            }
            if (!ok) {
                a = DMAMms();
                id v = [proxy respondsToSelector:infoKey] ? ((id (*)(id, SEL, id, Class))objc_msgSend)(proxy, infoKey, @"UISupportsDocumentBrowser", [NSNumber class]) : nil;
                double d = DMAMms() - a; tInfo += d; if (d > worst) { worst = d; worstWhat = @"Info.plist key"; }
                ok = [v isKindOfClass:[NSNumber class]] && [v boolValue];
            }
            if (!ok) continue;
            cand++;
            a = DMAMms(); NSURL *data = DMCall(proxy, @"dataContainerURL"); double d = DMAMms() - a; tData += d; if (d > worst) { worst = d; worstWhat = @"dataContainerURL"; }
            if (![data isKindOfClass:[NSURL class]]) continue;
            a = DMAMms(); NSString *docs = DMFinderNorm([data.path stringByAppendingPathComponent:@"Documents"]); d = DMAMms() - a; tNorm += d; if (d > worst) { worst = d; worstWhat = @"DMFinderNorm"; }
            struct stat st; if (lstat(docs.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) continue;
            if (askCustom) { a = DMAMms(); ((id (*)(id, SEL, id))objc_msgSend)((id)meta, custom, proxy); d = DMAMms() - a; tCustom += d; if (d > worst) { worst = d; worstWhat = @"FPAppMetadata name"; } }
            a = DMAMms(); DMCall(proxy, @"localizedName"); tName += DMAMms() - a;
            a = DMAMms(); DIR *dd = opendir(docs.fileSystemRepresentation); if (dd) { readdir(dd); closedir(dd); } tDir += DMAMms() - a;
        }
        [out appendFormat:@"fileSharingEnabled %.1f, supportsOpenInPlace %.1f, Info.plist key %.1f, dataContainerURL %.1f, DMFinderNorm %.1f, FPAppMetadata name %.1f (asked %d), localizedName %.1f, opendir %.1f ms; %d candidates (%lu hidden apps); slowest single call %.1f ms (%@); total %.1f ms",
            tShare, tPlace, tInfo, tData, tNorm, tCustom, askCustom, tName, tDir, cand, (unsigned long)hidden.count, worst, worstWhat, DMAMms() - t0];
        a = DMAMms(); NSArray *real = DMFinderAppFoldersScan(); double tReal = DMAMms() - a;
        DMLog([NSString stringWithFormat:@"[amdbg] app-folder scan, step by step: %@; then DMFinderAppFoldersScan itself: %lu folders in %.1f ms", out, (unsigned long)real.count, tReal]);
    });
}
#endif

// ---- its icon view: its own menu, and a drag only into the Dock (ActMonDock.h) ----
// Its Haptic Touch menu (1.7.3 item 5, KT: Open, Add to Dock / Remove from Dock): SpringBoard's own menu for the icon -- its preview and look --
// with our rows in place of SpringBoard's (an app's would be its shortcuts, Share and Remove App: none of them is Activity Monitor's).
static id (*o_DMALMenuConfig)(id, SEL, id, CGPoint);
static id DMALMenuConfig(id self, SEL _cmd, id interaction, CGPoint p) {
    if (!DMALIsOurs(DMCall(self, @"icon"))) return o_DMALMenuConfig(self, _cmd, interaction, p);
    id cfg = o_DMALMenuConfig(self, _cmd, interaction, p);
    UIContextMenuActionProvider provider = nil; @try { provider = [cfg valueForKey:@"actionProvider"]; } @catch (id e) {}
    if (!cfg || !provider) { static BOOL told; if (!told) { told = YES; DMLog(@"[applib] SpringBoard gives Activity Monitor's icon no menu here: none"); } return nil; }
    id location = DMCall(self, @"location");
    UIContextMenuActionProvider ours = ^UIMenu *(NSArray<UIMenuElement *> *suggested) { return DMAMMenu(location); };
    @try { [cfg setValue:ours forKey:@"actionProvider"]; } @catch (id e) { return nil; }
    DM_FEATURE_MARK("actmon-menu");
    return cfg;
}
static BOOL (*o_DMALCanDrag)(id, SEL);
static BOOL DMALCanDrag(id self, SEL _cmd) {
    if (DMALIsOurs(DMCall(self, @"icon"))) return gDMAMReady && gDMALOn && o_DMALCanDrag(self, _cmd);   // (into the Dock only: the root folder refuses it in any other list)
    return o_DMALCanDrag(self, _cmd);
}

// Settings > Status Bar > Activity Monitor > Show in App Library (DMLoadPrefs). The hooks go in the first time it is on; a change reloads the App
// Library's categories (its search list asks again by itself).
static void DMALApplyPref(BOOL want) {
    static BOOL hooked = NO;
    if (want && !hooked && DMALIconClass()) {
        hooked = YES;
        BOOL a = DMALHook(@"SBHLibraryCategoriesFolderDataSource", @"reloadDataSourceUsingIcons:categoryMap:", @"@@:@@", (IMP)DMALReload, (IMP *)&o_DMALReload);
        BOOL b = DMALHook(@"SBHIconLibraryTableViewController", @"iconLibrary:hasUpdatedQueryResult:", @"v@:@@", (IMP)DMALResults, (IMP *)&o_DMALResults)
              && DMALHook(@"SBHIconLibraryTableViewController", @"_executeQuery:", @"B@:@", (IMP)DMALExecute, (IMP *)&o_DMALExecute);
        DMALHook(@"SBIconView", @"contextMenuInteraction:configurationForMenuAtLocation:", @"@@:@{CGPoint=dd}", (IMP)DMALMenuConfig, (IMP *)&o_DMALMenuConfig);
        DMALHook(@"SBIconView", @"canBeginDrags", @"B@:", (IMP)DMALCanDrag, (IMP *)&o_DMALCanDrag);
        BOOL c = DMALHook(@"SBHTableViewIconLibrary", @"engine:queryResultsWereUpdated:", @"v@:@@", (IMP)DMALEngine, (IMP *)&o_DMALEngine);   // (1.7.3 item 13)
#if DEBUG
        DMALHook(@"SBHTableViewIconLibrary", @"_dispatchQueryResult:", @"v@:@", (IMP)DMALDbgDispatch, (IMP *)&o_DMALDbgDispatch);
#endif
        DMLog([NSString stringWithFormat:@"[applib] Activity Monitor in the App Library: categories %@, search %@, the engine's unchanged answers %@", a ? @"hooked" : @"NOT hooked", b ? @"hooked" : @"NOT hooked", c ? @"hooked" : @"NOT hooked"]);
    }
    BOOL on = want && hooked;
    if (on == gDMALOn) return;
    gDMALOn = on;
    id ds = gDMALDataSource;
    if (ds && [ds respondsToSelector:NSSelectorFromString(@"reloadData")]) dispatch_async(dispatch_get_main_queue(), ^{ ((id (*)(id, SEL))objc_msgSend)(ds, NSSelectorFromString(@"reloadData")); });
    DMLog([NSString stringWithFormat:@"[applib] Activity Monitor in the App Library %@", on ? @"on" : @"off"]);
    DMAMApply(on);   // (the Dock follows: its hooks the first time, out of the Dock when off -- the record kept --, back when on; ActMonDock.h)
}

// ---- iPadOS 18's controls gallery: the sections of our controls (1.7.6 items 1, 3) ----
// "Add a Control" lists every control that is not in one of Apple's own sections under its app: RAM & CPU's app is Activity Monitor, SSH's is Settings
// (their module settings, common/CCModuleRegister.h -- made as Apple's DefaultModuleSettings.plist makes theirs). Each app's section is an
// SBHApplicationWidgetCollection (SpringBoardHome) made by the gallery manager in ControlCenterUIServices with a bare leaf icon of its own
// (-initWithIcon:galleryItems:vendorName:uniqueIdentifier:; for a module's section without even the app's identifier), and the section's header
// (-[SBHAddWidgetSheetViewController collectionView:cellForItemAtIndexPath:itemIdentifier:], 18.5) shows: the section's own image when it has one
// (Apple's named sections, -initWithCustomImage:...), else the image of its type, else the INSTALLED app's icon for the icon's applicationBundleID
// (SBHGetApplicationIconImageWithTraitCollection) -- and as its title the icon's name, else the first control's app name. The section holds its
// icon and its image only weakly. Ours came as a blank icon titled "RAM & CPU" and one titled "Settings" (third-party modules: a blank one titled
// "SpringBoard"; iPadOS 18.5, 1 Nov). So:
//  - Activity Monitor (RAM & CPU): no app is installed under its identifier, so the section is made as Apple makes its own named sections, with its
//    own image -- our Activity Monitor icon (the App Library's picture) -- and its name (nothing installed, nothing in LaunchServices).
//    Independent of Show in App Library: the control belongs to Activity Monitor either way -- its module settings ask this part
//    (MSBDCCActivityMonitorSectionReady: this hook is in), not the App Library's icon class, which exists only while that setting is on (with it
//    off RAM & CPU stayed with SpringBoard, and SpringBoard's whole section, other tweaks' controls too, was named Activity Monitor: 1.7.6 review).
//    Only the section made for Activity Monitor (common/CCModuleList.h, MSBDCCGallerySectionIsActivityMonitor): never SpringBoard's.
//  - Settings (SSH): the Settings app's icon from SpringBoard's own icon model (its name; the installed Settings app's picture). Settings' icon on one section only: the
//    sheet takes a section's app for its identity, and two sections of one app made it throw (iPadOS 18.5, 4 Nov).
//  - Our Mac tiles (1.8.1, offered only with the Mac layout in force: common/CCModuleRegister.h): the gallery makes a section per module; they are shown as one, with a
//    picture and a name of their own (DMALGalleryMerged, DMALMacTilesImage).
// Every other section is made as the gallery makes it.
static NSArray *DMALGalleryModules(id items) {   // (the module identifiers of a gallery section's controls; [NSNull null] for one without)
    if (![items isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *out = [NSMutableArray array];
    for (id i in (NSArray *)items) {
        id m = [i respondsToSelector:NSSelectorFromString(@"moduleIdentifier")] ? DMCall(i, @"moduleIdentifier") : nil;
        [out addObject:[m isKindOfClass:[NSString class]] ? m : [NSNull null]];
    }
    return out;
}
static NSString *DMALGalleryOurs(NSArray *modules) {   // (the control of ours a gallery section holds; nil for every other section)
    for (id m in modules) if ([m isEqual:kMSBDCCModuleID] || [m isEqual:kMSBDCCSSHModuleID]) return m;
    return nil;
}
#define kDMALMacTilesName @"Mac Control Center"
#define kDMALMacTilesSectionID @"3F0C8A5E-71B2-4C6D-9A1E-5D2E8B7F4C10"   // (its identity in the sheet: ours, the same each time)
static UIImage *DMALMacTilesImage(void) {   // (kept here: a section holds its image only weakly, as RAM & CPU's)
    static UIImage *picture;
    if (picture) return picture;
    CGSize size = CGSizeMake(40.0, 40.0);
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat([UIScreen mainScreen].scale, NO);
    UIImage *symbol = [[UIImage systemImageNamed:@"switch.2" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightSemibold]] imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
    picture = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:9.0] addClip];
        [[UIColor colorWithWhite:0.30 alpha:1.0] setFill];
        UIRectFill(CGRectMake(0, 0, size.width, size.height));
        CGSize n = symbol.size;
        [symbol drawInRect:CGRectMake((size.width - n.width) / 2.0, (size.height - n.height) / 2.0, n.width, n.height)];
    }];
    return picture;
}
static __thread BOOL tDMALMakingOurs;   // (our own -initWithCustomImage:... comes back through here: made as asked then)
// (noinline: its own range in the release crash map, test-crashstep -- Control Center Style's, while DMALCollIcon that may call it is Show in App Library's)
__attribute__((noinline)) static id DMALMacTilesSection(id section, NSArray *items, id vendor) {   // (`section`: allocated; nil when it cannot be made so)
    SEL custom = NSSelectorFromString(@"initWithCustomImage:iconBackgroundColor:displayName:galleryItems:vendorName:uniqueIdentifier:");
    UIImage *picture = DMALMacTilesImage();
    if (!picture || ![section respondsToSelector:custom]) return nil;
    tDMALMakingOurs = YES;
    id made = ((id (*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(section, custom, picture, nil, kDMALMacTilesName, items, vendor, kDMALMacTilesSectionID);
    tDMALMakingOurs = NO;
    return made;
}
// The sections Control Center adds to the gallery (-[CCUIPagingViewController customApplicationWidgetCollectionsForControlsGalleryViewController:], 18.5): our Mac tiles' as one, in the panel's order.
// Only with the Mac layout in force (they are offered only then, CCModuleRegister.h): iPadOS's style has nothing of this, so the crash guard's Control Center Style really removes it (tools/crashmap-rules.txt).
__attribute__((visibility("default"))) BOOL MSBDCCMacLayoutInForce(void);   // (CC18Shape.h)
static id (*o_DMALGalleryMerged)(id, SEL, id);
static id DMALGalleryMerged(id self, SEL _cmd, id gallery) {
    id all = o_DMALGalleryMerged(self, _cmd, gallery);
    if (!MSBDCCMacLayoutInForce() || ![all isKindOfClass:[NSArray class]]) return all;
    NSMutableArray *rest = [NSMutableArray array], *items = [NSMutableArray array];
    id vendor = nil;
    for (id c in (NSArray *)all) {
        NSArray *its = DMCall(c, @"widgetDescriptors");
        if (MSBDCCGallerySectionIsMacTiles(DMALGalleryModules(its))) { [items addObjectsFromArray:its]; if (!vendor) vendor = DMCall(c, @"vendorName"); }
        else [rest addObject:c];
    }
    if (!items.count) return all;
    [items sortUsingComparator:^NSComparisonResult(id a, id b) { NSInteger x = MSBDCCMacTileOrder(DMCall(a, @"moduleIdentifier")), y = MSBDCCMacTileOrder(DMCall(b, @"moduleIdentifier")); return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame; }];
    id section = DMALMacTilesSection([NSClassFromString(@"SBHApplicationWidgetCollection") alloc], items, vendor);
    if (!section) return all;
    [rest addObject:section];
    DM_FEATURE_MARK("cc-mac-tiles-gallery");
    DMLog([NSString stringWithFormat:@"[applib] Control Center's gallery: our %lu Mac tiles in one section", (unsigned long)items.count]);
    return rest;
}
static BOOL gDMALGalleryReady;   // (DMALGalleryIconInit's hook is in: RAM & CPU's module settings give it Activity Monitor as its app)
__attribute__((visibility("default"))) BOOL MSBDCCActivityMonitorSectionReady(void) { return gDMALGalleryReady; }   // (kMSBDCCActivityMonitorSectionFn)
static id (*o_DMALCollIcon)(id, SEL, id, id, id, id);
static id DMALCollIcon(id self, SEL _cmd, id icon, id items, id vendor, id uid) {
    static Class leaf; if (!leaf) leaf = objc_getClass("SBLeafIcon");
    // (a section is made again from the one shown -- with its icon, nil for a named one, and its name set afterwards: ours is made with its own
    //  image each time, iPadOS 18.5)
    BOOL bare = !tDMALMakingOurs && (!icon || (object_getClass(icon) == leaf && !DMCall(icon, @"activeDataSource")));
    NSArray *modules = bare ? DMALGalleryModules(items) : nil;
    NSString *ours = DMALGalleryOurs(modules);
    if (!icon && MSBDCCGallerySectionIsMacTiles(modules)) {   // (the section of DMALGalleryMerged made again from the one shown)
        id made = DMALMacTilesSection(self, items, vendor);
        if (made) return made;
    }
#if DEBUG
    if (ours) DMLog([NSString stringWithFormat:@"[ccgallery] made: %@ icon %@ leaf %@ app %@ vendor %@ uid %@ controls %@", ours, icon ? NSStringFromClass([icon class]) : @"none", DMCall(icon, @"leafIdentifier"), DMCall(icon, @"applicationBundleID"), vendor, uid, [modules componentsJoinedByString:@" "]]);
#endif
    SEL custom = NSSelectorFromString(@"initWithCustomImage:iconBackgroundColor:displayName:galleryItems:vendorName:uniqueIdentifier:");
    if ([ours isEqualToString:kMSBDCCModuleID] && [self respondsToSelector:custom]
        && MSBDCCGallerySectionIsActivityMonitor(icon ? DMCall(icon, @"applicationBundleID") : nil, modules)) {
        // (kept here: a section holds its image only weakly, as its icon -- Apple's are UIKit's own symbol images, kept by UIKit; one made only for it
        //  was gone before its header was drawn: a blank icon, iPadOS 18.5)
        static UIImage *picture;
        if (!picture) picture = DMALActMonImage(CGSizeMake(40.0, 40.0), [UIScreen mainScreen].scale, 9.0);   // (an app icon's size in the header, its corners)
        if (picture) {
            DM_FEATURE_MARK("actmon-cc-gallery");
            DMLog(@"[applib] Control Center's gallery: RAM & CPU's section made as Activity Monitor, with its picture");
            tDMALMakingOurs = YES;
            id made = ((id (*)(id, SEL, id, id, id, id, id, id))objc_msgSend)(self, custom, picture, nil, kDMALActMonName, items, vendor, uid);   // (it comes back here with no icon)
            tDMALMakingOurs = NO;
            return made;
        }
    } else if ([ours isEqualToString:kMSBDCCSSHModuleID]) {
        id model = DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"model");
        SEL byID = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
        id settings = [model respondsToSelector:byID] ? ((id (*)(id, SEL, id))objc_msgSend)(model, byID, kMSBDCCSettingsAppID) : nil;
        if (settings) {
            DM_FEATURE_MARK("ssh-cc-gallery");
            DMLog([NSString stringWithFormat:@"[applib] Control Center's gallery: SSH's section made with Settings' own icon (%@)", NSStringFromClass([settings class])]);
            icon = settings;
        }
    }
    return o_DMALCollIcon(self, _cmd, icon, items, vendor, uid);
}
#if DEBUG
// ccgallery (debug trigger): every app section of an open "Add a Control" sheet, as the sheet holds them -- read-only
static NSMutableSet *gDMALGallerySeen;   // (one dump: each sheet once)
static void DMALGalleryDumpView(UIView *v, int depth) {
    if (depth > 40) return;
    for (UIResponder *r = v.nextResponder; r; r = r.nextResponder) {
        if (![NSStringFromClass([r class]) containsString:@"AddSheetViewController"] && ![NSStringFromClass([r class]) containsString:@"AddWidgetSheetViewController"]) continue;
        NSMutableSet *seen = gDMALGallerySeen;
        NSValue *key = [NSValue valueWithNonretainedObject:r];
        if ([seen containsObject:key]) break;
        [seen addObject:key];
        for (NSString *ivar in @[@"_applicationWidgetCollections", @"_customApplicationWidgetCollections", @"_favoredApplicationWidgetCollections"]) {
            Ivar iv = class_getInstanceVariable([r class], ivar.UTF8String);
            id list = iv ? object_getIvar(r, iv) : nil;
            if (![list respondsToSelector:@selector(count)]) continue;
            DMLog([NSString stringWithFormat:@"[ccgallery] %@ %@: %lu", NSStringFromClass([r class]), ivar, (unsigned long)[list count]]);
            for (id c in list) {
                id icon = DMCall(c, @"icon");
                DMLog([NSString stringWithFormat:@"[ccgallery]   %p \"%@\" icon %@ leaf %@ app %@ type %@ own image %d uid %@ coll %@ container %@ iconapp %@ vendor %@ controls %@", c, DMCall(c, @"displayName"), icon ? NSStringFromClass([icon class]) : @"none", icon ? DMCall(icon, @"leafIdentifier") : nil, icon ? DMCall(icon, @"applicationBundleID") : nil, DMCall(c, @"typeIdentifier"), DMCall(c, @"customImage") != nil, DMCall(c, @"uniqueIdentifier"), DMCall(c, @"collectionIdentifier"), DMCall(c, @"containerName"), DMCall(c, @"iconImageApplicationBundleIdentifier"), DMCall(c, @"vendorName"), [DMALGalleryModules(DMCall(c, @"widgetDescriptors")) componentsJoinedByString:@" "]]);
            }
        }
        break;
    }
    for (UIView *s in v.subviews) DMALGalleryDumpView(s, depth + 1);
}
static void DMALGalleryDump(void) {
    gDMALGallerySeen = [NSMutableSet set];
    for (UIWindow *w in DMAllWindows()) DMALGalleryDumpView(w, 0);
    DMLog(@"[ccgallery] done");
}
#endif
static void DMALGalleryIconInit(void) {   // (SpringBoard's start, iPadOS 18 and later: the gallery is 18's)
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 18) return;
    gDMALGalleryReady = DMALHook(@"SBHApplicationWidgetCollection", @"initWithIcon:galleryItems:vendorName:uniqueIdentifier:", @"@@:@@@@", (IMP)DMALCollIcon, (IMP *)&o_DMALCollIcon);
    DMALHook(@"CCUIPagingViewController", @"customApplicationWidgetCollectionsForControlsGalleryViewController:", @"@@:@", (IMP)DMALGalleryMerged, (IMP *)&o_DMALGalleryMerged);
}

#if DEBUG
// ==== ActMonProbe (merged from statusbar/ActMonProbe.h) ====
// ActMonProbe.h -- DEBUG BUILDS ONLY (included under #if DEBUG): the read-only groundwork for our Activity Monitor feature (the Mac-style process
// window, 1.7.0 research). It reads the process list and each process's figures the same way the RAM & CPU tile reads the whole device, logs them
// in an Activity-Monitor-shaped table, and -- the point of the probe -- reports how many processes SpringBoard could read each figure for, so phase 2
// sees on the real devices (iPadOS 18.5, iPadOS 16.7.7, later 17.5) exactly which columns are available to code running inside SpringBoard and which
// are not. Nothing here changes what SpringBoard does: it only reads and logs. Trigger: `actmon` (one snapshot, ~1 s apart for the %CPU deltas).
//
// What it reads, all per the same user SpringBoard runs as (mobile), no extra rights:
//   - the process list: sysctl KERN_PROC_ALL (pid, ppid, name, uid) -- the same call DMCPUSample and DMSSHSessionActive already make;
//   - CPU time, physical footprint, resident size, disk I/O, started-at: proc_pid_rusage(RUSAGE_INFO_V2) -- the same call DMFootprintBytes makes;
//   - thread count and a resident-size cross-check: proc_pidinfo(PROC_PIDTASKINFO);
//   - the executable path: proc_pidpath.
// %CPU is worked out by common/ProcSample.h from two rusage readings an interval apart, as macOS's Activity Monitor does.
// The libproc declarations and struct MSBDProcTaskInfo live in ProcList.h (included earlier in StatusBar.x); this probe reuses them.

// pid -> cumulative CPU time in nanoseconds (user + system from rusage, via the device's timebase), for the two-sample %CPU.
static NSDictionary<NSNumber *, NSNumber *> *DMActMonCPUNanos(void) {
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
    if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) return @{};
    struct kinfo_proc *procs = malloc(len);
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    if (procs && sysctl(mib, 4, procs, &len, NULL, 0) == 0)
        for (size_t i = 0; i < len / sizeof(struct kinfo_proc); i++) {
            int pid = procs[i].kp_proc.p_pid; if (pid <= 0) continue;
            struct rusage_info_v2 ri; memset(&ri, 0, sizeof(ri));
            if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ri) != 0) continue;
            out[@(pid)] = @(MSBDMachTicksToNs(ri.ri_user_time + ri.ri_system_time, tb.numer, tb.denom));
        }
    free(procs);
    return out;
}

// One Activity-Monitor-shaped snapshot into the log: a first CPU-time reading, an interval, then the full table and the readability counts.
static void DMActMonProbe(void) {
    NSDictionary<NSNumber *, NSNumber *> *before = DMActMonCPUNanos();
    uint64_t wallThen = mach_absolute_time();
    DMLog([NSString stringWithFormat:@"[actmon] first reading: %lu processes; sampling 1 s for %%CPU...", (unsigned long)before.count]);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
        uint64_t wallNs = MSBDMachTicksToNs(mach_absolute_time() - wallThen, tb.numer, tb.denom);
        int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0;
        if (sysctl(mib, 4, NULL, &len, NULL, 0) != 0 || !len) { DMLog(@"[actmon] the process list could not be read"); return; }
        struct kinfo_proc *procs = malloc(len);
        if (!procs || sysctl(mib, 4, procs, &len, NULL, 0) != 0) { free(procs); DMLog(@"[actmon] the process list could not be read"); return; }
        size_t n = len / sizeof(struct kinfo_proc);
        NSUInteger total = 0, rusageOK = 0, taskinfoOK = 0, pathOK = 0;
        NSUInteger mobileTotal = 0, mobileRU = 0, rootTotal = 0, rootRU = 0;   // (the owner split: how much a root helper would add)
        NSMutableArray *rows = [NSMutableArray array];
        for (size_t i = 0; i < n; i++) {
            int pid = procs[i].kp_proc.p_pid; if (pid <= 0) continue;
            total++;
            int ppid = procs[i].kp_eproc.e_ppid, uid = procs[i].kp_eproc.e_ucred.cr_uid;
            if (uid == 0) rootTotal++; else mobileTotal++;
            char comm[MAXCOMLEN + 1]; memcpy(comm, procs[i].kp_proc.p_comm, MAXCOMLEN); comm[MAXCOMLEN] = 0;
            struct rusage_info_v2 ri; memset(&ri, 0, sizeof(ri));
            BOOL haveRU = proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ri) == 0;
            if (haveRU) { rusageOK++; if (uid == 0) rootRU++; else mobileRU++; }
            struct MSBDProcTaskInfo ti; memset(&ti, 0, sizeof(ti));
            BOOL haveTI = proc_pidinfo(pid, MSBD_PROC_PIDTASKINFO, 0, &ti, sizeof(ti)) == (int)sizeof(ti);
            if (haveTI) taskinfoOK++;
            char path[1024]; path[0] = 0; BOOL havePath = proc_pidpath(pid, path, sizeof(path)) > 0;
            if (havePath) pathOK++;
            uint64_t cpuNow = haveRU ? MSBDMachTicksToNs(ri.ri_user_time + ri.ri_system_time, tb.numer, tb.denom) : 0;
            NSNumber *cpuThen = before[@(pid)];
            double pct = (haveRU && cpuThen) ? MSBDProcCPUPercent(cpuThen.unsignedLongLongValue, cpuNow, wallNs) : -1.0;
            char pctBuf[16], memBuf[32], resBuf[32], diskBuf[32]; MSBDFormatPercent(pct, pctBuf, sizeof pctBuf);
            MSBDFormatBytes(ri.ri_phys_footprint, memBuf, sizeof memBuf); MSBDFormatBytes(ri.ri_resident_size, resBuf, sizeof resBuf);
            MSBDFormatBytes(ri.ri_diskio_bytesread + ri.ri_diskio_byteswritten, diskBuf, sizeof diskBuf);   // (the Disk tab: rusage carries it, no helper)
            NSString *name = havePath ? [@(path) lastPathComponent] : @(comm);
            [rows addObject:@[ @(pct < 0 ? 0.0 : pct),
                [NSString stringWithFormat:@"%5d %5d  %-5s cpu %6s  mem %9s  res %9s  disk %9s  thr %3d  %@",
                    pid, ppid, uid == 0 ? "root" : "mob", pctBuf, memBuf, resBuf, diskBuf, haveTI ? ti.pti_threadnum : -1, name] ]];
        }
        free(procs);
        [rows sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [b[0] compare:a[0]]; }];
        DMLog([NSString stringWithFormat:@"[actmon] ==== process table (by %%CPU), interval %.0f ms ====", wallNs / 1e6]);
        DMLog(@"[actmon]   pid  ppid   uid  %CPU        memory(footprint)  resident    disk(r+w)   thr  name");
        for (NSUInteger i = 0; i < rows.count; i++) DMLog([NSString stringWithFormat:@"[actmon] %@", rows[i][1]]);
        // The feasibility line: what fraction of processes each source answered for, from inside SpringBoard, as the user it runs as.
        DMLog([NSString stringWithFormat:@"[actmon] ==== readable from SpringBoard: list %lu; proc_pid_rusage %lu/%lu; proc_pidinfo(taskinfo) %lu/%lu; proc_pidpath %lu/%lu ====",
            (unsigned long)total, (unsigned long)rusageOK, (unsigned long)total, (unsigned long)taskinfoOK, (unsigned long)total, (unsigned long)pathOK, (unsigned long)total]);
        // The owner split: mobile-owned processes are what SpringBoard can read without a helper; the root-owned gap is what a read-only helper adds.
        DMLog([NSString stringWithFormat:@"[actmon] ==== by owner: mobile %lu procs, rusage %lu; root %lu procs, rusage %lu (the root gap = what a helper would add) ====",
            (unsigned long)mobileTotal, (unsigned long)mobileRU, (unsigned long)rootTotal, (unsigned long)rootRU]);
    });
}
#endif

// ==== SpotlightBridge (merged from statusbar/SpotlightBridge.h) ====
// SpotlightBridge.h -- included into StatusBar.x just before its %ctor (plain code, no Logos). SpringBoard's half of our sections in Apple's
// Spotlight (1.4.3, S-3 #2 "Actions" and #3 "Windows"); spotlight/MacSpotlight.x is the other half, inside the Spotlight app.
//
// Our menu bar's magnifier opens Apple's own Spotlight (DMOpenSpotlight). Its results are made and drawn by the Spotlight app (com.apple.Spotlight,
// a separate, sandboxed process: SpringBoard only hosts its scene, SPUIRemoteSearchViewController), so what we add is added there, and this side
// only says what there is and does what was picked:
//  - the switches go there as notify state (DM_SPOT_STATE: 1 Actions, 2 Windows, 4 Tweak Settings -- search-143's items, which MacSpotlight moves
//    below Apple's results), the way the App Store gets its Updates tab switch (AppBridge.x): any app may read notify state;
//  - what can be listed goes there as a small file in the jailbreak's own root (DMSpotPath): the app reads the jailbreak's root (it loads our parts
//    from there) but none of SpringBoard's files. Written when the Spotlight app asks (DM_SPOT_REQUEST, as Spotlight comes up), only while
//    Actions or Windows is on, and removed when both go off. It holds names only: our actions, and the open windows' titles, apps and desktops;
//  - a pick comes back as notify state (DM_SPOT_PICK: the list's generation << 32 | the row's place), is taken only while Spotlight is up and
//    only for a list just written, and runs here once Spotlight has gone (DMSpotRunAfterSpotlight).
// Every action is one we already have, so every engine does what it does elsewhere: Desktop N is the Mac Switcher's switch (Stage Manager's too,
// DMMSWSwitchTo), a window comes forward the way opening its app or the Mac Switcher's pick brings it (DMSurfaceWindowForApp, DMSMBringToFront,
// -[DMNativeWindow show]), Show Desktop is Minimize All Windows (every engine) plus Finder's windows and a full-screen app going Home.
// Settings > Status Bar > Spotlight: Actions in Spotlight (spotlightActions), Windows in Spotlight (spotlightWindows), both off unless switched on.

#define DM_SPOT_STATE   "com.besiktasliseba.macstatusbar.spotlight.state"
#define DM_SPOT_REQUEST "com.besiktasliseba.macstatusbar.spotlight.request"
#define DM_SPOT_READY   "com.besiktasliseba.macstatusbar.spotlight.ready"
#define DM_SPOT_PICK    "com.besiktasliseba.macstatusbar.spotlight.pick"
#define DM_SPOT_REPORT  "com.besiktasliseba.macstatusbar.spotlight.report"   // (debug builds of MacSpotlight: what happened there, for our log)
#define DM_SPOT_ESC     "com.besiktasliseba.macstatusbar.spotlight.esc"      // (MacAppBridge in the Spotlight app: Esc was pressed there)

static BOOL gSpotActions = NO, gSpotWindows = NO, gSpotTweaks = NO;
static NSArray<NSDictionary *> *gSpotItems;      // the list last written: each row's file fields plus "run" (a block, kept here only)
static uint64_t gSpotGen = 0;
static CFTimeInterval gSpotWrittenAt = 0;
static CFTimeInterval gSpotAskedAt = 0;   // (the Spotlight app last came up with a switch of ours on: it asks then, whichever switch it is)

#ifndef MSBD_SPOTLIGHT_CACHE_DIR
#define MSBD_SPOTLIGHT_CACHE_DIR "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar"
#endif
static NSString *DMSpotDir(void) { return @MSBD_SPOTLIGHT_CACHE_DIR; }
static NSString *DMSpotPath(void) { return [DMSpotDir() stringByAppendingPathComponent:@"Spotlight.plist"]; }

static void DMSpotPublishState(void) {
    static int token = 0;
    if (!token && notify_register_check(DM_SPOT_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
    uint64_t st = (gSpotActions ? 1 : 0) | (gSpotWindows ? 2 : 0) | (gSpotTweaks ? 4 : 0);
    if (token) notify_set_state(token, st);
    notify_post(DM_SPOT_STATE);
    if (!gSpotActions && !gSpotWindows) {   // (nothing of ours to list: no list is left behind, nor its folder)
        gSpotItems = nil;
        if ([[NSFileManager defaultManager] removeItemAtPath:DMSpotPath() error:nil]) DMLog(@"[spotlight] list removed (Actions and Windows are off)");
        rmdir(DMSpotDir().fileSystemRepresentation);   // (only when empty)
    }
}
static void DMSpotGuardSetNote(BOOL on) {   // (the guard has the three off: Settings says so under them, common/SpotlightGuard.h)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_SPOT_GUARD_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL stored = v != NULL;
    if (v) CFRelease(v);
    if (stored == on) return;
    CFPreferencesSetValue(CFSTR(MSBD_SPOT_GUARD_KEY), on ? kCFBooleanTrue : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// (DMLoadPrefs, on every settings change: the three switches, each off unless switched on)
static void DMSpotReadPrefs(void) {
    BOOL (^pref)(CFStringRef) = ^BOOL(CFStringRef key) {
        CFPropertyListRef v = CFPreferencesCopyValue(key, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);
        if (v) CFRelease(v);
        return on;
    };
    BOOL a = pref(CFSTR("spotlightActions")), w = pref(CFSTR("spotlightWindows")), t = pref(CFSTR("spotlightTweakSettings"));
    if (DMStockBarSwitch()) a = w = t = NO;   // ("Use Stock Status Bar" hides the group: all of it off at once, before the respring the stock bar needs)
    static BOOL told = NO;
    if (told && a == gSpotActions && w == gSpotWindows && t == gSpotTweaks) return;
    told = YES;
    gSpotActions = a; gSpotWindows = w; gSpotTweaks = t;
    if (a || w || t) DMSpotGuardSetNote(NO);   // (switched on again after the guard: it works at once, and Settings has nothing to say any more)
    DMLog([NSString stringWithFormat:@"[spotlight] Actions %@, Windows %@ (Tweak Settings %@)", a ? @"on" : @"off", w ? @"on" : @"off", t ? @"on" : @"off"]);
    DMSpotPublishState();
}

// ---- the actions ----
static UIView *DMSpotHost(void) {   // (where a question or a panel opens: the menu window, as the Apple menu's own)
    if (!MSBDCoreMenuWindow() && !DMCtorSkip("menuwin")) DMCreateMenuWindow();
    return MSBDCoreMenuWindow() ? DMMenuHost() : nil;
}
// Show Desktop: every window out of the way, so the desktop shows -- the windows go down to the Dock as Minimize All Windows does on every engine,
// Finder's windows too, and a full-screen app goes Home. The Dock (or opening an app) brings each one back.
static void DMSpotShowDesktop(void) {
    DM_FEATURE_MARK("spotlight-show-desktop");
    NSUInteger natives = 0;
    DMMinimizeAllWindowsOn(nil);   // (every display, as before: Show Desktop puts every window aside -- Minimize All Windows takes one display's)
    for (DMNativeWindow *w in [MSBDCoreNativeWindows() copy]) if (!w.hidden && w.superview) { [w minimize]; natives++; }
    BOOL fullScreen = DMFrontApp() && DMFullScreenAppInFront();
    if (fullScreen) DMMinimize();
    DMLog([NSString stringWithFormat:@"[spotlight] Show Desktop: windows minimized, %lu Finder windows, full-screen app %@", (unsigned long)natives, fullScreen ? @"sent Home" : @"none"]);
}
// The Downloads folder Finder shows (its sidebar's: iCloud Drive's, where Safari saves), else On My iPad's own; nil when there is neither.
static NSString *DMSpotDownloadsFolder(void) {
    NSMutableArray *candidates = [NSMutableArray arrayWithObject:@"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Downloads"];
    NSString *mine = DMFinderOnMyIPad();
    if (mine) [candidates addObject:[mine stringByAppendingPathComponent:@"Downloads"]];
    for (NSString *p in candidates) { BOOL dir = NO; if ([[NSFileManager defaultManager] fileExistsAtPath:p isDirectory:&dir] && dir) return p; }
    return nil;
}
static void DMSpotOpenFolder(NSString *path) {   // (a Finder window already showing it comes forward; else a new one)
    for (DMNativeWindow *w in [MSBDCoreNativeWindows() reverseObjectEnumerator])
        if ([w isKindOfClass:[DMFinderWindow class]] && [((DMFinderWindow *)w).path isEqualToString:path]) { [w show]; return; }
    DMFinderOpen(path, YES);
}
static void DMSpotForceQuit(NSString *bundle, NSString *name) {   // (asks first; no app named or it has gone: the Force Quit Applications panel)
    UIView *host = DMSpotHost();
    if (!host) return;
    BOOL running = NO;
    for (SBApplication *a in DMUserRunningApps()) if ([[a bundleIdentifier] isEqualToString:bundle]) running = YES;
    if (!bundle.length || !running) { DMShowForceQuitList(host); return; }
    DMShowConfirm(host, [NSString stringWithFormat:@"Force quit %@?", name], [NSString stringWithFormat:@"Anything you have not saved in %@ will be lost.", name],
                  @"Force Quit", YES, ^{ DMForceQuitBundle(bundle); });
}
static NSDictionary *DMSpotRow(NSString *group, NSString *title, NSString *detail, NSString *keys, NSString *symbol, NSString *bundle, dispatch_block_t run) {
    NSMutableDictionary *r = [NSMutableDictionary dictionaryWithDictionary:@{@"g": group, @"t": title ?: @"", @"d": detail ?: @"", @"k": keys ?: @""}];
    if (symbol) r[@"s"] = symbol;
    if (bundle) r[@"b"] = bundle;
    if (run) r[@"run"] = [run copy];
    return r;
}
static NSArray<NSDictionary *> *DMSpotActionRows(void) {
    NSMutableArray *rows = [NSMutableArray array];
    NSMutableDictionary *show = [DMSpotRow(@"a", @"Show Desktop", @"Puts every window aside", @"show desktop hide windows", @"menubar.dock.rectangle", nil, ^{ DMSpotShowDesktop(); }) mutableCopy];
    show[@"clear"] = @YES;
    [rows addObject:show];
    if (DMMSWForMain() && DMMSWMulti()) {   // (the Mac Switcher's desktops, two or more: each by its id, so a desktop removed meanwhile is never mistaken for another -- the iPad's, 1.8.7)
        for (NSUInteger i = 0; i < MSBDCoreMSWDesks().count; i++) {
            NSNumber *did = MSBDCoreMSWDesks()[i];
            BOOL cur = i == MSBDCoreMSWCur();
            NSMutableDictionary *desk = [DMSpotRow(@"a", DMMSWDeskName(i), cur ? @"The current desktop" : @"Mac Switcher", [NSString stringWithFormat:@"desktop %lu space %lu", (unsigned long)i + 1, (unsigned long)i + 1],
                                      @"rectangle.on.rectangle", nil, ^{
                if (!DMMSWForMain()) return;
                NSUInteger at = [MSBDCoreMSWDesks() indexOfObject:did];
                if (at == NSNotFound || at == MSBDCoreMSWCur()) return;
                DMMSWSwitchTo(at, @"Spotlight", nil);
            }) mutableCopy];
            desk[@"clear"] = @YES;
            [rows addObject:desk];
        }
    }
    if (MSBDCoreIsFinderOn()) {
        NSString *dl = DMSpotDownloadsFolder();
        if (dl) [rows addObject:DMSpotRow(@"a", @"Downloads", @"Opens the Downloads folder in Finder", @"downloads download", @"arrow.down.circle", nil, ^{ DMSpotOpenFolder(dl); })];
        [rows addObject:DMSpotRow(@"a", @"New Finder Window", @"Finder", @"new finder window", @"folder", nil, ^{ DMFinderOpen(nil, YES); })];
    }
    [rows addObject:DMSpotRow(@"a", @"Activity Monitor", @"Opens Activity Monitor", @"activity monitor processes cpu memory ram", @"chart.bar.xaxis", nil, ^{ DMActivityMonitorOpen(); })];
    [rows addObject:DMSpotRow(@"a", @"Lock Screen", @"Locks this iPad", @"lock screen", @"lock", nil, ^{ DMLock(); })];
    SBApplication *front = DMForceQuitTargetApp();   // (the app the menu bar names, as the Apple menu's Force Quit row)
    NSString *fb = [front bundleIdentifier], *fn = [front displayName] ?: fb;
    BOOL listed = NO;   // (an app the Force Quit Applications panel lists: no background service, no app hidden with AppHider)
    for (SBApplication *a in DMUserRunningApps()) if (fb.length && [[a bundleIdentifier] isEqualToString:fb]) listed = YES;
    if (listed) {
        NSMutableDictionary *fq = [DMSpotRow(@"a", [NSString stringWithFormat:@"Force Quit %@…", fn], @"Asks before quitting it", @"force quit", @"xmark.octagon", nil, ^{ DMSpotForceQuit(fb, fn); }) mutableCopy];
        fq[@"m"] = @"Force Quit";   // (found by "force quit", not by the app's name: that finds its window)
        [rows addObject:fq];
    }
    else [rows addObject:DMSpotRow(@"a", @"Force Quit Applications…", @"Choose an app to force quit", @"force quit", @"xmark.octagon", nil, ^{ DMSpotForceQuit(nil, nil); })];
    return rows;
}

// ---- the windows: every engine's windows and Finder's, on this desktop and the others, minimized ones too ----
static NSString *DMSpotWhere(NSInteger did, BOOL minimized) {   // ("Desktop 2", "Minimized", "Desktop 2 · Minimized"; "Window" with one desktop)
    NSMutableArray *p = [NSMutableArray array];
    if (DMMSWForMain() && DMMSWMulti()) { NSUInteger i = [MSBDCoreMSWDesks() indexOfObject:@(did)]; [p addObject:DMMSWDeskName(i == NSNotFound ? MSBDCoreMSWCur() : i)]; }
    if (minimized) [p addObject:@"Minimized"];
    return p.count ? [p componentsJoinedByString:@" · "] : @"Window";
}
// (a window of another desktop: that desktop first, then the window -- the Mac Switcher's switch, which every engine has)
static void DMSpotOnDesktopThen(NSInteger did, dispatch_block_t then) {
    NSUInteger at = DMMSWForMain() && DMMSWMulti() ? [MSBDCoreMSWDesks() indexOfObject:@(did)] : NSNotFound;
    if (at == NSNotFound || at == MSBDCoreMSWCur()) { then(); return; }
    DMMSWSwitchTo(at, @"Spotlight", then);
}
static NSArray<NSDictionary *> *DMSpotWindowRows(void) {
    NSMutableArray *rows = [NSMutableArray array], *others = [NSMutableArray array];
    BOOL mainDesks = DMMSWForMain();   // (the iPad's desktops, 1.8.7: while another display's session runs, the windows on screen only)
    NSInteger cur = DMMSWCurId();
    // (an app hidden with AppHider is never named here, as Finder and Force Quit Applications leave it out: its window is simply not listed)
    NSMutableSet *seen = [NSMutableSet setWithSet:DMFinderHiddenApps() ?: [NSSet set]];
    if (DMSMEngine()) {   // Stage Manager: each window by its own key (two windows of one app are two rows, M-2)
        NSMutableArray<NSArray *> *wins = [NSMutableArray array];   // @[key, desktop id, minimized]
        for (NSString *k in DMSMWindowKeys()) [wins addObject:@[k, @(cur), @NO]];
        if (mainDesks && DMMSWMulti()) for (NSNumber *d in MSBDCoreMSWDesks()) if (d.integerValue != cur) for (NSArray *w in DMMSWSMDeskWindows(d.integerValue)) [wins addObject:@[w[3], d, @NO]];
        for (NSString *k in [[DMSMMinimizedSet() allObjects] sortedArrayUsingSelector:@selector(compare:)]) [wins addObject:@[k, DMMSWSMRecordOf(k) ?: @(cur), @YES]];
        for (NSArray *w in wins) {
            NSString *k = w[0], *b = DMSMKeyBundle(k);
            if (!b.length || [seen containsObject:k] || [seen containsObject:b]) continue;   // (b in it: an app hidden with AppHider)
            [seen addObject:k];
            NSInteger did = [w[1] integerValue]; BOOL mini = [w[2] boolValue];
            NSString *name = DMMSWAppName(b);
            [(did == cur ? rows : others) addObject:DMSpotRow(@"w", name, DMSpotWhere(did, mini), name, nil, b, ^{
                if (mini) { DMOpenApp(b); return; }   // (a minimized window: opening its app brings it back, as from the Dock)
                DMSpotOnDesktopThen(did, ^{ DMSMBringToFront(k); });
            })];
        }
    } else if (DMActiveEngine() != DMEngineNone) {   // Aerial, Zetsu, MilkyWay4: one window per app, each engine's own (DMAerialStagesAll)
        for (UIView *st in DMAerialStagesAll()) {
            NSString *b = DMStageBundle(st);
            if (!b.length || [seen containsObject:b] || MSBDCoreStageIsClosing(st)) continue;
            [seen addObject:b];
            BOOL mini = DMStageMinimized(st) || MSBDCoreStageIsHidden(st);
            NSInteger did = (DMMSWMulti() && MSBDCoreMSWWinDesk()[b]) ? MSBDCoreMSWWinDesk()[b].integerValue : cur;
            NSString *name = DMMSWAppName(b);
            // (a row of another desktop names that desktop: its window is shown THERE, as with Stage Manager above -- that desktop first, then the
            //  window. Opening the app is another thing since 1.7.1 -- its window comes here unless Go to the App's Desktop is on, MSWAppDesk.h)
            if (did == cur) [rows addObject:DMSpotRow(@"w", name, DMSpotWhere(did, mini), name, nil, b, ^{ if (!DMSurfaceWindowForApp(b)) DMOpenApp(b); })];
            else [others addObject:DMSpotRow(@"w", name, DMSpotWhere(did, mini), name, nil, b, ^{ DMSpotOnDesktopThen(did, ^{ DMSurfaceWindowForApp(b); }); })];
        }
        if (DMMSWMulti()) for (NSString *b in [[MSBDCoreMSWWinDesk() allKeys] sortedArrayUsingSelector:@selector(compare:)]) {   // (closed by iPadOS while away: it comes back with its desktop)
            if (!DMSMKeyIsApp(b) || [seen containsObject:b] || MSBDCoreMSWWinDesk()[b].integerValue == cur || DMMSWElsewhereIndex(b) == NSNotFound) continue;   // (a Stage Manager window's record: its app has a copy, DMMSWFoldWindowKeys)
            [seen addObject:b];
            NSString *name = DMMSWAppName(b);
            NSInteger did = MSBDCoreMSWWinDesk()[b].integerValue;
            [others addObject:DMSpotRow(@"w", name, DMSpotWhere(did, NO), name, nil, b, ^{ DMSpotOnDesktopThen(did, ^{ DMSurfaceWindowForApp(b); }); })];   // (its desktop opens it again: DMMSWRelaunchClosed)
        }
    }
    // Finder's (native) windows: this desktop's, then the others'
    for (DMNativeWindow *w in [MSBDCoreNativeWindows() copy]) {
        BOOL mini = w.hidden && w.dm_wasMinimized;
        if ((w.hidden && !mini) || !w.title.length) continue;
        __weak DMNativeWindow *ww = w;
        NSString *app = MSBDShownOwnApp(w.appName ?: @"Finder");
        [rows addObject:DMSpotRow(@"w", w.title, [NSString stringWithFormat:@"%@ · %@", app, DMSpotWhere(cur, mini)], [NSString stringWithFormat:@"%@ %@", w.title, app], @"folder", nil, ^{
            DMNativeWindow *x = ww; if (x && [MSBDCoreNativeWindows() containsObject:x]) [x show];
        })];
    }
    for (DMNativeWindow *w in [MSBDCoreMSWAwayNatives() copy]) {
        NSNumber *did = MSBDCoreMSWNativeDeskOf(w);
        if (!w.title.length || ![did isKindOfClass:[NSNumber class]]) continue;
        __weak DMNativeWindow *ww = w;
        NSString *app = MSBDShownOwnApp(w.appName ?: @"Finder");
        NSInteger d = did.integerValue;
        [others addObject:DMSpotRow(@"w", w.title, [NSString stringWithFormat:@"%@ · %@", app, DMSpotWhere(d, NO)], [NSString stringWithFormat:@"%@ %@", w.title, app], @"folder", nil, ^{
            DMSpotOnDesktopThen(d, ^{ DMNativeWindow *x = ww; if (x && [MSBDCoreNativeWindows() containsObject:x]) [x show]; });
        })];
    }
    for (NSUInteger i = 0; i < others.count; i++) { NSMutableDictionary *o = [others[i] mutableCopy]; o[@"clear"] = @YES; others[i] = o; }   // (their desktop switches first)
    [rows addObjectsFromArray:others];
    return rows.count > 60 ? [rows subarrayWithRange:NSMakeRange(0, 60)] : rows;
}

// ---- the list for the Spotlight app ----
// Locked (Spotlight from the Lock Screen or the Cover Sheet): an empty list -- no window names and no actions before the iPad is unlocked.
static BOOL DMSpotLocked(void) {
    id csm = DMSBManager("SBCoverSheetPresentationManager");
    SEL vis = NSSelectorFromString(@"isVisible");
    return DMLockUp(DMSBManager("SBLockScreenManager")) || ([csm respondsToSelector:vis] && ((BOOL (*)(id, SEL))objc_msgSend)(csm, vis));
}
// outside: Spotlight hosted elsewhere than its own window (the Today view, the Lock Screen's): an empty list, so no rows of ours show there.
static void DMSpotWriteList(NSString *why, BOOL outside) {
    if (!gSpotActions && !gSpotWindows) return;
    NSMutableArray *rows = [NSMutableArray array];
    BOOL locked = DMSpotLocked(), none = locked || outside;
    @try {
        if (gSpotActions && !none) [rows addObjectsFromArray:DMSpotActionRows()];
        if (gSpotWindows && !none) [rows addObjectsFromArray:DMSpotWindowRows()];
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[spotlight] list not made: %@", e]); return; }
    if (locked) why = [why stringByAppendingString:@", locked: nothing listed"];
    else if (outside) why = [why stringByAppendingString:@", not in Spotlight's own window (the Today view): nothing listed"];
    gSpotGen = (gSpotGen + 1) & 0x7FFFFFFF;
    if (!gSpotGen) gSpotGen = 1;
    NSMutableArray *file = [NSMutableArray array];
    for (NSDictionary *r in rows) { NSMutableDictionary *f = [r mutableCopy]; [f removeObjectForKey:@"run"]; [f removeObjectForKey:@"clear"]; [file addObject:f]; }
    NSError *e = nil;
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:@{@"gen": @(gSpotGen), @"rows": file, @"outside": @(none)} format:NSPropertyListBinaryFormat_v1_0 options:0 error:&e];
    // (mobile's own, 0600 in a 0700 folder: SpringBoard and the Spotlight app both run as mobile; removed again once Spotlight has read it)
    [[NSFileManager defaultManager] createDirectoryAtPath:DMSpotDir() withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:nil];
    if (!d || ![d writeToFile:DMSpotPath() options:NSDataWritingAtomic error:&e]) { DMLog([NSString stringWithFormat:@"[spotlight] list not written: %@", e.localizedDescription]); return; }
    chmod(DMSpotDir().fileSystemRepresentation, 0700); chmod(DMSpotPath().fileSystemRepresentation, 0600);   // (also a folder an older build made)
    gSpotItems = rows;
    gSpotWrittenAt = CACurrentMediaTime();
    uint64_t written = gSpotGen;   // (the app reads the list the moment it hears it is ready; the names do not stay on disk after that)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (written == gSpotGen && [[NSFileManager defaultManager] removeItemAtPath:DMSpotPath() error:nil]) DMLog(@"[spotlight] list file removed (read by Spotlight)");
    });
    static int ready = 0;
    if (!ready && notify_register_check(DM_SPOT_READY, &ready) != NOTIFY_STATUS_OK) ready = 0;
    if (ready) notify_set_state(ready, gSpotGen);
    notify_post(DM_SPOT_READY);
    NSUInteger windows = 0; for (NSDictionary *r in rows) if ([r[@"g"] isEqualToString:@"w"]) windows++;
    DMLog([NSString stringWithFormat:@"[spotlight] list %llu written (%@): %lu actions, %lu windows", (unsigned long long)gSpotGen, why, (unsigned long)(rows.count - windows), (unsigned long)windows]);
}
static __attribute__((unused)) void DMSpotWrite(NSString *why) { DMSpotWriteList(why, NO); }
// Spotlight is put away first; the action runs as it goes (0.12 s: Spotlight's fade has begun, the way an app Apple's results open comes up), or,
// for a row that changes the whole screen ("clear": a desktop switch, Show Desktop, a window on another desktop), once Spotlight is gone -- the
// switch's slide takes a picture of the screen, and Spotlight must not be in it -- at most 1.5 s.
static void DMSpotRunAfterSpotlight(dispatch_block_t run, BOOL clear, int tries) {
    static CFTimeInterval t0;
    if (tries == 0) {
        t0 = CACurrentMediaTime();
        id sb = [UIApplication sharedApplication];
        SEL s = NSSelectorFromString(@"_toggleSearch");
        if (DMSpotlightShown() && [sb respondsToSelector:s]) ((void (*)(id, SEL))objc_msgSend)(sb, s);
    }
    BOOL wait = clear ? (DMSpotlightShown() && tries < 38) : tries < 3;
    if (wait) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.04 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSpotRunAfterSpotlight(run, clear, tries + 1); });
        return;
    }
    if (DMSpotLocked() || MSBDGuidedAccessActive()) { DMLog(@"[spotlight] locked, or a Guided Access session began, since the pick: nothing run"); return; }   // (up to 1.5 s later, 701)
    DMLog([NSString stringWithFormat:@"[spotlight] the action runs %.0f ms after the pick (Spotlight %@)", (CACurrentMediaTime() - t0) * 1000.0, DMSpotlightShown() ? @"still going" : @"gone"]);
    run();
}
static void DMSpotPicked(uint64_t st) {
    uint64_t gen = st >> 32, row = st & 0xFFFFFFFFull;
    NSDictionary *r = (gen == gSpotGen && row < gSpotItems.count) ? gSpotItems[(NSUInteger)row] : nil;
    // (taken only from Spotlight on the screen, for the list written last and lately: anything else posting this name gets nothing)
    if (!r || !DMSpotlightShown() || DMSpotLocked() || CACurrentMediaTime() - gSpotWrittenAt > 600.0) {
        DMLog([NSString stringWithFormat:@"[spotlight] pick %llu:%llu refused (%@)", gen, row, !r ? @"no such row in the last list" : !DMSpotlightShown() ? @"Spotlight is not up" : DMSpotLocked() ? @"locked" : @"the list is old"]);
        return;
    }
    DM_FEATURE_MARK("spotlight-pick");
    DMLog([NSString stringWithFormat:@"[spotlight] picked %@ row %llu: %@ (%@)", [r[@"g"] isEqualToString:@"w"] ? @"window" : @"action", row, r[@"t"], r[@"d"]]);
    dispatch_block_t run = r[@"run"];
    if (run) DMSpotRunAfterSpotlight(run, [r[@"clear"] boolValue], 0);
}
// ---- the guard: the Spotlight app failed twice with our code in it (common/SpotlightGuard.h) ----
// With any of our three switches on, MacSpotlight's hooks are in that app (Actions and Windows, and the move of Tweak Settings below Apple's
// results, which runs for every search). SpringBoard hears how every app ends (MSBDForceQuit.x SwitcherExitKind). When the Spotlight app crashes or
// no longer answers while Spotlight is on the screen, twice within ten minutes, all three are switched off: Settings shows them off and says why,
// Tweak Settings' rows leave Spotlight too, and the state the app reads goes to 0, so it hooks nothing more. An end for memory, or a kill, never
// counts (up to 1.9.4 it did), and neither does a crash while Spotlight is closing. Switched on again they work at once, and the guard counts anew.
static unsigned long long gSpotIntent = 0;   // (what SpringBoard last told the Spotlight app to be: opening, open, closing, closed)
static double gSpotIntentAt = 0.0, gSpotClosingAt = 0.0;   // (when it was told, and when it was last told to close)
static void (*o_SpotIntent)(id, SEL, unsigned long long);
static void DMSpotIntent(id self, SEL _cmd, unsigned long long intent) {
    gSpotIntent = intent; gSpotIntentAt = CACurrentMediaTime();
    if (MSBDSpotIntentCloses(intent)) gSpotClosingAt = gSpotIntentAt;
#if DEBUG
    DMLog([NSString stringWithFormat:@"[spotlight] intent %llu (%p)", intent, self]);
#endif
    o_SpotIntent(self, _cmd, intent);
}
static void DMSpotEnded(id context, unsigned domain, unsigned long long code) {   // (main thread, for the Spotlight app only)
    static double first = 0.0;
    int front = MSBDSpotEndWasInFront(context);
    BOOL ours = gSpotActions || gSpotWindows || gSpotTweaks, up = front < 0 ? DMSpotlightShown() : front, fault = MSBDSpotEndIsFault(domain, code);
    CFTimeInterval now = CACurrentMediaTime();
    BOOL closing = MSBDSpotClosing(gSpotIntent, gSpotIntentAt, gSpotAskedAt, gSpotClosingAt, now);
    DMLog([NSString stringWithFormat:@"[spotlight] the Spotlight app ended: %@ (%u, 0x%llx), %@%@, %@", fault ? @"a failure" : @"no failure", domain, code, [NSString stringWithFormat:@"%@ (%@)", up ? @"on the screen" : @"not on the screen", front < 0 ? @"by its window" : @"by its exit"], closing ? @", closing" : @"",
           ours ? [NSString stringWithFormat:@"our code in it, it came up %.0f s ago", gSpotAskedAt > 0 ? now - gSpotAskedAt : -1.0] : @"none of our switches on"]);
    if (!ours || !up || !fault || closing || !MSBDSpotGuardFault(&first, now)) return;
    for (NSString *k in @[@"spotlightActions", @"spotlightWindows", @"spotlightTweakSettings"])
        CFPreferencesSetValue((__bridge CFStringRef)k, kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMSpotGuardSetNote(YES);
    gSpotActions = gSpotWindows = gSpotTweaks = NO;
    DMSpotPublishState();
    notify_post("com.besiktasliseba.macstatusbar/prefsChanged");   // (Tweak Settings' donation is taken back: SpotlightFiles.x, Settings)
    notify_post(MSBD_SPOT_GUARD_NOTIFY);   // (an open Status Bar page shows it at once)
    DMLog(@"[spotlight] the Spotlight app failed twice in ten minutes with our code in it: Actions, Windows and Tweak Settings switched off, until one is switched on again");
}
// The Spotlight app asks for the list as it comes up (any switch of ours on). Locked: the empty list at once. Our rows only in Spotlight's own
// window (SpringBoard puts it up first: up to a second for it to show); the Today view and anything else posting the name get the empty list.
static void DMSpotAsked(int tries) {
    if (!gSpotActions && !gSpotWindows && !gSpotTweaks) return;
    if (!tries) gSpotAskedAt = CACurrentMediaTime();
    if (DMSpotLocked()) { DMSpotWriteList(@"Spotlight asked", NO); return; }
    BOOL shown = DMSpotlightShown();
    if (!shown && tries < 10) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMSpotAsked(tries + 1); }); return; }
    DMSpotWriteList(@"Spotlight asked", !shown);
}
static void DMSpotGuardInit(void) {
    Class c = objc_getClass("SPUIRemoteSearchViewController");
    if (!DMMSWHasMethod(c, @"updateIntent:", @"v@:Q") && !DMMSWHasMethod(c, @"updateIntent:", @"v@:q")) { DMLog(@"[spotlight] guard: SpotlightUI's intent call is not as read here: a crash while closing counts too"); return; }
    MSHookMessageEx(c, NSSelectorFromString(@"updateIntent:"), (IMP)DMSpotIntent, (IMP *)&o_SpotIntent);
}
// (%ctor, full runs only: a stock status bar or the switched-off tweak leave the state at 0 -- DMSpotPublishOff -- so Spotlight is untouched)
static void DMSpotInit(void) {
    DMSpotGuardInit();
    static int request = 0, pick = 0;
    if (!request) notify_register_dispatch(DM_SPOT_REQUEST, &request, dispatch_get_main_queue(), ^(int t) { DMSpotAsked(0); });
    if (!pick) notify_register_dispatch(DM_SPOT_PICK, &pick, dispatch_get_main_queue(), ^(int t) { uint64_t st = 0; notify_get_state(t, &st); DMSpotPicked(st); });
    static int esc = 0;   // (Esc in the Spotlight app closes Spotlight, as on a Mac: only while Spotlight is what is up -- the Today View is the same app)
    if (!esc) notify_register_dispatch(DM_SPOT_ESC, &esc, dispatch_get_main_queue(), ^(int t) {
        id sb = [UIApplication sharedApplication]; SEL s = NSSelectorFromString(@"_toggleSearch");
        if (!DMSpotlightShown() || ![sb respondsToSelector:s]) return;
        DM_FEATURE_MARK("esc-closes-spotlight");
        ((void (*)(id, SEL))objc_msgSend)(sb, s);
        DMLog(@"[spotlight] Esc: Spotlight closed");
    });
#if DEBUG
    static int report = 0;   // (MacSpotlight's debug reports: one number each, see MSPReport there)
    if (!report) notify_register_dispatch(DM_SPOT_REPORT, &report, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0; notify_get_state(t, &st);
        DMLog([NSString stringWithFormat:@"[spotlight] Spotlight app reports: kind %llu, value %llu (0x%llx)", st >> 32, st & 0xFFFFFFFFull, st & 0xFFFFFFFFull]);
    });
#endif
}
static void DMSpotPublishOff(void) {   // (a run in which this file does nothing: no switch on for the Spotlight app)
    gSpotActions = gSpotWindows = gSpotTweaks = NO;
    DMSpotPublishState();
}

// ==== SpotlightFiles (merged from statusbar/SpotlightFiles.x; single %ctor in StatusBar.x) ====
// SpotlightFiles.x -- SpringBoard's part of the Spotlight additions of 1.4.3 (the Spotlight group of the Status Bar page; each off unless on).
//  1. "Desktop and Downloads" (spotlightFiles): files in our Finder's Desktop folder (On My iPad/Desktop) and in Downloads (On My iPad/Downloads,
//     iCloud Drive/Downloads) reach Spotlight at once.
//     Root cause: Spotlight's file results are the File Provider's own index (On My iPad: com.apple.FileProvider.LocalStorage), and the File
//     Provider indexes a file when something asks it about the file -- the Files app showing it. A file saved straight into the folder (by our
//     Finder, by Safari, by an app; coordinated write or not) was not in that index until then. So when a file appears or changes there,
//     SpringBoard asks the File Provider about it, as the Files app does (FPItemManager -fetchItemForURL:; SpringBoard has
//     com.apple.fileprovider.fetch-url): on 15.6.1 it was in Spotlight about 6 s later -- Apple's own result in Apple's own Files section, opened
//     by Files. A file removed is dropped from the index by listing its folder through the File Provider. With Files excluded from Search
//     (Settings > Siri & Search > Files) nothing is done: Spotlight shows no files then. That setting is read again whenever Settings changes it
//     (it posts com.apple.spotlightui.prefschanged, 15 and 16), so turning Files back on starts at once.
//     iPadOS 16 (16.7.7, best effort): the lookup takes the file in (an item of com.apple.FileProvider.LocalStorage, listed by a Files-style
//     enumeration), but it did not reach the index within 4.5 minutes with Files allowed in Search, nor after the daemon's indexing scheduler was
//     forced (debug probe "fpindex" below). There the index is brought up to date later, on the system's own schedule.
//  2. "Tweak Settings" (spotlightTweakSettings) while Settings is closed: the rows Settings donates (common/TweakSpotlight.h) brought up to date
//     when a tweak is installed or removed, and once a short while after SpringBoard starts (a tweak installed with a respring); written into
//     Settings' own index (CoreSpotlight's bundle identifier initializer; SpringBoard has com.apple.private.corespotlight.internal).
//  3. MacStatusBar&Dock removed: the root helper's --uninstall posts kMTSRemoveAllNote; every row we donated is deleted (nothing of ours stays in
//     Spotlight after the removal).
static void SFLog(NSString *line) {   // (debug builds only)
#if DEBUG
    if (access("/tmp/macstatusbar-debug", F_OK) != 0) return;
    FILE *f = fopen("/tmp/macstatusbar.log", "a"); if (!f) return;
    NSData *d = [[NSString stringWithFormat:@"[spotfiles] %@\n", line] dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES];   // (never -UTF8String: NULL for a tweak's text without a UTF-8 form)
    if (d.length) fwrite(d.bytes, 1, d.length, f);
    fclose(f);
#else
    (void)line;
#endif
}
#define MTS_LOG(...) SFLog(__VA_ARGS__)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#import "../common/TweakSpotlight.h"
#pragma clang diagnostic pop


static dispatch_queue_t gSFQueue;   // (one at a time: hand-overs to the File Provider, tweak index builds, donations)

// ==== 1. Desktop and Downloads ==================================================================================================================
static NSString *SFOnMyIPad(void) {   // (as Finder.h DMFinderOnMyIPad: the Files app's own storage)
    static NSString *found; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *root = @"/var/mobile/Containers/Shared/AppGroup";
        for (NSString *uuid in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil]) {
            NSString *dir = [root stringByAppendingPathComponent:uuid];
            NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
            if ([meta[@"MCMMetadataIdentifier"] isEqual:@"group.com.apple.FileProvider.LocalStorage"]) { found = [dir stringByAppendingPathComponent:@"File Provider Storage"]; break; }
        }
    });
    return found;
}
static BOOL SFIsDir(NSString *p) { struct stat st; return p && lstat(p.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode); }
static NSArray<NSString *> *SFFolders(void) {
    NSMutableArray *out = [NSMutableArray array];
    NSString *mine = SFOnMyIPad();
    for (NSString *p in @[mine ? [mine stringByAppendingPathComponent:kMSBDFolderDesktop] : @"", mine ? [mine stringByAppendingPathComponent:@"Downloads"] : @"",
                          @"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Downloads"])
        if (p.length && SFIsDir(p)) [out addObject:p];
    return out;
}
static NSArray<NSString *> *SFRoots(void) {   // (where those folders stand)
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *p in @[SFOnMyIPad() ?: @"", @"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs"]) if (p.length && SFIsDir(p)) [out addObject:p];
    return out;
}
// The File Provider's own lookup of an item at a URL (what the Files app asks): nil when this iPadOS does not have it.
static id SFItemManager(void) {
    static id mgr; static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (!objc_getClass("FPItemManager")) dlopen("/System/Library/Frameworks/FileProvider.framework/FileProvider", RTLD_LAZY);
        Class c = objc_getClass("FPItemManager");
        if (c && [c respondsToSelector:@selector(defaultManager)] && [c instancesRespondToSelector:NSSelectorFromString(@"fetchItemForURL:completionHandler:")])
            mgr = ((id (*)(id, SEL))objc_msgSend)(c, @selector(defaultManager));
    });
    return mgr;
}
// On gSFQueue: one file handed to the File Provider, waited for (5 s at most), so a folder full of files never floods fileproviderd.
static BOOL SFHandOver(NSString *path, NSString **detail) {
    id mgr = SFItemManager();
    if (!mgr) { if (detail) *detail = @"no File Provider lookup"; return NO; }
    DM_FEATURE_MARK("spotlight-files");
    __block id found = nil; __block NSError *err = nil;
    dispatch_semaphore_t s = dispatch_semaphore_create(0);
    ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, NSSelectorFromString(@"fetchItemForURL:completionHandler:"), [NSURL fileURLWithPath:path],
        ^(id item, NSError *e) { found = item; err = e; dispatch_semaphore_signal(s); });
    BOOL inTime = dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)) == 0;
    if (detail) {
        NSString *dom = [found respondsToSelector:NSSelectorFromString(@"providerDomainID")] ? [found valueForKey:@"providerDomainID"] : nil;
        *detail = !inTime ? @"no answer" : err ? err.localizedDescription : [NSString stringWithFormat:@"item of %@", dom ?: @"?"];
    }
    return inTime && found && !err;
}
#if DEBUG
// (debug probe only, "fpindex": fileproviderd's indexing scheduler forced to run now. Not used by the feature: on 16.7.7 the assertion was given
// and started ("forced", stopped 15 s later) and the LocalStorage index still did not take the handed-over test file; on 15.6.1 the lookup alone
// is enough. What it does: the Files app makes that scheduler run while it is in front -- +[FPItemCollection addActiveCollection:] asks
// -[FPDaemonConnection forceIndexingInForeground:NO completionHandler:] for an indexing assertion (FPIndexingAssertion, -start / -stop) that
// forces the scheduler while the asking app is in the foreground; with forceForeground YES -start forces it at once
// (-[FPDDomainIndexerSchedulerAssertion start] -> -[FPDSharedScheduler forceRunningWithReason:]; needs com.apple.fileprovider.enumerate, which
// SpringBoard has). Stopped 15 s after the last ask; the daemon also stops it when the assertion goes away (its -dealloc calls -stop). The
// assertion handed back must be started: an earlier probe that only asked for it forced nothing. Next lead for 16: the LocalStorage index may be
// written by the provider's own FPSpotlightIndexer (FileProvider.framework) rather than by fileproviderd's domain indexer.)
static id gSFIndexing;             // (main queue) the started assertion (a proxy of fileproviderd's)
static BOOL gSFIndexingAsked;      // (main queue) asked for, no answer yet
static CFTimeInterval gSFIndexingUntil;
static void SFStopIndexing(void) {
    id a = gSFIndexing;
    gSFIndexing = nil;
    if (a && [a respondsToSelector:@selector(stop)]) ((void (*)(id, SEL))objc_msgSend)(a, @selector(stop));
    if (a) SFLog(@"index now: stopped");
}
static void SFIndexNow(NSString *why) {
    dispatch_async(dispatch_get_main_queue(), ^{
        gSFIndexingUntil = CACurrentMediaTime() + 15.0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (CACurrentMediaTime() >= gSFIndexingUntil) SFStopIndexing();   // (a later change keeps it on)
        });
        if (gSFIndexing || gSFIndexingAsked) return;
        Class conn = objc_getClass("FPDaemonConnection");
        SEL getProxy = NSSelectorFromString(@"sharedConnectionProxy"), force = NSSelectorFromString(@"forceIndexingInForeground:completionHandler:");
        id proxy = conn && [conn respondsToSelector:getProxy] ? ((id (*)(id, SEL))objc_msgSend)(conn, getProxy) : nil;
        if (!proxy) { SFLog(@"index now: no File Provider daemon connection"); return; }
        gSFIndexingAsked = YES;
        ((void (*)(id, SEL, BOOL, id))objc_msgSend)(proxy, force, YES, ^(id assertion, NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{
                gSFIndexingAsked = NO;
                BOOL usable = assertion && !e && [assertion respondsToSelector:@selector(start)] && [assertion respondsToSelector:@selector(stop)];
                if (!usable) { SFLog([NSString stringWithFormat:@"index now (%@): not given (%@)", why, e.localizedDescription ?: NSStringFromClass([assertion class]) ?: @"nothing"]); return; }
                if (CACurrentMediaTime() >= gSFIndexingUntil) return;   // (answered after its time: never started, released here)
                gSFIndexing = assertion;
                ((void (*)(id, SEL))objc_msgSend)(assertion, @selector(start));
                SFLog([NSString stringWithFormat:@"index now (%@): forced", why]);
            });
        });
    });
}
#endif
// A file removed from a folder stays in the File Provider's index until the folder is listed through it again (15.6.1: a deleted test file stayed
// until a Files-style listing of its folder took it out). So after a removal the folder is listed through it, as the Files app lists it (its
// collection observed for 3 s).
static NSMutableArray *gSFCollections;
static void SFRelistFolder(NSString *folder) {
    id mgr = SFItemManager();
    if (!mgr) return;
    ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, NSSelectorFromString(@"fetchItemForURL:completionHandler:"), [NSURL fileURLWithPath:folder], ^(id item, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SEL make = NSSelectorFromString(@"collectionForFolderItem:");
            id col = item && [mgr respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, make, item) : nil;
            if (!col || ![col respondsToSelector:@selector(startObserving)]) return;
            if (!gSFCollections) gSFCollections = [NSMutableArray array];
            [gSFCollections addObject:col];
            ((void (*)(id, SEL))objc_msgSend)(col, @selector(startObserving));
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                if ([col respondsToSelector:@selector(stopObserving)]) ((void (*)(id, SEL))objc_msgSend)(col, @selector(stopObserving));
                [gSFCollections removeObject:col];
                SFLog([NSString stringWithFormat:@"%@ listed through the File Provider (a file was removed)", folder.lastPathComponent]);
            });
        });
    });
}
static BOOL gSFFilesOn;
static NSMutableDictionary<NSString *, NSNumber *> *gSFSeen;   // (gSFQueue) file -> its time last handed over
// On gSFQueue: the folder's files that are new or changed since they were last handed over (all of them on the first look after the switch went
// on or SpringBoard started: files saved there earlier reach Spotlight too). Hidden files (".name") are not looked at.
static void SFScanFolder(NSString *folder, NSString *why) {
    if (!gSFSeen) gSFSeen = [NSMutableDictionary dictionary];
    NSUInteger handed = 0, failed = 0;
    NSMutableSet *present = [NSMutableSet set];
#if DEBUG
    // (device tests: with /tmp/msbd-spotfiles-testonly present only our own test files are handed over -- names starting with the prefix written in
    // it, "msbd-test" at the least -- and the owner's files are left alone; a test file named otherwise there is a control that is not handed over)
    NSString *testOnly = nil;
    if (access("/tmp/msbd-spotfiles-testonly", F_OK) == 0) {
        testOnly = [[NSString stringWithContentsOfFile:@"/tmp/msbd-spotfiles-testonly" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
        if (![testOnly hasPrefix:@"msbd-test"]) testOnly = @"msbd-test";
    }
#endif
    for (NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:folder error:nil] ?: @[]) {
        if ([name hasPrefix:@"."]) continue;
#if DEBUG
        if (testOnly && ![name.lowercaseString hasPrefix:testOnly]) continue;
#endif
        NSString *p = [folder stringByAppendingPathComponent:name];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) != 0) continue;
        NSNumber *t = @((double)st.st_mtimespec.tv_sec + st.st_mtimespec.tv_nsec / 1e9);
        [present addObject:p];
        if ([gSFSeen[p] isEqual:t]) continue;
        NSString *detail = nil;
        if (SFHandOver(p, &detail)) { gSFSeen[p] = t; handed++; } else failed++;
#if DEBUG
        if ([name.lowercaseString containsString:@"msbd"]) SFLog([NSString stringWithFormat:@"handed over %@: %@", name, detail]);   // (only our test files are named)
#endif
    }
    NSUInteger removed = 0;
    for (NSString *p in gSFSeen.allKeys) if ([p.stringByDeletingLastPathComponent isEqualToString:folder] && ![present containsObject:p]) { [gSFSeen removeObjectForKey:p]; removed++; }
    if (handed || failed || removed) SFLog([NSString stringWithFormat:@"%@ (%@): %lu handed to the File Provider, %lu failed, %lu removed", folder.lastPathComponent, why, (unsigned long)handed, (unsigned long)failed, (unsigned long)removed]);
    if (removed) SFRelistFolder(folder);
}
static void SFScanAll(NSString *why) {
    dispatch_async(gSFQueue, ^{ @autoreleasepool { if (gSFFilesOn) for (NSString *f in SFFolders()) SFScanFolder(f, why); } });
}
// A folder watched while the switch is on: a write into it (a file added, removed or renamed) -> `changed`, 0.5 s after the last one. One that is
// deleted or moved away is let go: a new one of its name is another folder.
static NSMutableDictionary<NSString *, dispatch_source_t> *gSFWatches;
static BOOL SFWatch(NSString *folder, void (^changed)(void)) {
    int fd = open(folder.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) return NO;
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_EXTEND | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK | DISPATCH_VNODE_DELETE, dispatch_get_main_queue());
    __block NSUInteger pending = 0;
    __weak dispatch_source_t me = src;
    dispatch_source_set_event_handler(src, ^{
        dispatch_source_t s = me;
        if (s && (dispatch_source_get_data(s) & (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME))) {
            if (gSFWatches[folder] == s) [gSFWatches removeObjectForKey:folder];
            dispatch_source_cancel(s);
        }
        NSUInteger mine = ++pending;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (mine == pending && gSFFilesOn) changed(); });
    });
    dispatch_source_set_cancel_handler(src, ^{ close(fd); });
    gSFWatches[folder] = src;
    dispatch_resume(src);
    return YES;
}
// All of them, and where they stand: a Desktop or Downloads folder made later is watched from then on (up to 1.9.5 only from the next respring). The
// ones watched anew are given back.
static NSArray<NSString *> *SFWatchFolders(BOOL on) {
    if (!gSFWatches) gSFWatches = [NSMutableDictionary dictionary];
    if (!on) { for (dispatch_source_t s in gSFWatches.allValues) dispatch_source_cancel(s); [gSFWatches removeAllObjects]; return @[]; }
    for (NSString *root in SFRoots()) if (!gSFWatches[root]) SFWatch(root, ^{
        for (NSString *folder in SFWatchFolders(YES)) dispatch_async(gSFQueue, ^{ @autoreleasepool { SFScanFolder(folder, @"made"); } });
    });
    NSMutableArray<NSString *> *made = [NSMutableArray array];
    for (NSString *folder in SFFolders()) if (!gSFWatches[folder] && SFWatch(folder, ^{ dispatch_async(gSFQueue, ^{ @autoreleasepool { SFScanFolder(folder, @"changed"); } }); })) [made addObject:folder];
    return made;
}
// Settings > Siri & Search > Files off ("Show Content in Search"): the person chose that Spotlight shows no files, so there is nothing to do (seen on
// the 16.7.7 test iPad: com.apple.DocumentsApp in SBSearchDisabledBundles, and nothing new reached the Files index).
static BOOL SFFilesExcludedFromSearch(void) {
    CFPreferencesAppSynchronize(CFSTR("com.apple.spotlightui"));
    CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("SBSearchDisabledBundles"), CFSTR("com.apple.spotlightui"));
    BOOL off = v && CFGetTypeID(v) == CFArrayGetTypeID() && [(__bridge NSArray *)v containsObject:@"com.apple.DocumentsApp"];
    if (v) CFRelease(v);
    return off;
}
static void SFReadFilesSwitch(NSString *why) {
    BOOL wanted = MTSBarInUse() && MTSBool(CFSTR("spotlightFiles"), kMTSBarDomain, NO), excluded = wanted && SFFilesExcludedFromSearch();   // (MTSBarInUse: TweakSpotlight.h)
    if (excluded) SFLog(@"Desktop and Downloads: Files is excluded from Search (Siri & Search), so nothing is handed over");
    BOOL on = wanted && !excluded && SFItemManager() != nil;
    if (on == gSFFilesOn) return;
    gSFFilesOn = on;
    SFWatchFolders(on);
    SFLog([NSString stringWithFormat:@"Desktop and Downloads %@ (%@), %lu watched", on ? @"on" : @"off", why, (unsigned long)gSFWatches.count]);
    if (on) SFScanAll(why);
    else dispatch_async(gSFQueue, ^{ [gSFSeen removeAllObjects]; });
}

// ==== 2. Tweak Settings while Settings is closed ================================================================================================
static int gSFArmedSeen = -1;   // (gSFQueue) whether Prewarm Apps' row was shown when the rows were last brought up to date (MTSShownRows); -1 not yet
static int gSFTailspinSeen = -1;   // (gSFQueue) ... and Keep Tailspin Off's (1.7.9)
static void SFTweakRefresh(NSString *why) {
    dispatch_async(gSFQueue, ^{
        @autoreleasepool {
            gSFArmedSeen = MSBDPrewarmAppsShown();
            gSFTailspinSeen = MSBDTailspinRowShown();
            if (!MTSSpotlightSwitch()) { MTSSyncSpotlight(nil, NO, why); return; }   // (off, also by the stock bar or the guards: a donation made before goes)
            CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
            NSArray<MTIEntry *> *all = MTSShownRows(MTIBuild(MTSBaseConfig()));   // (not the rows their page leaves out now: TweakSpotlight.h)
            SFLog([NSString stringWithFormat:@"tweak index (%@): %lu rows, %.0f ms", why, (unsigned long)all.count, (CFAbsoluteTimeGetCurrent() - t0) * 1000]);
            MTSSyncSpotlight(all, YES, why);
        }
    });
}
// The prewarm block's record (dasd writes one at each of its starts and says so, common/PrewarmArmed.h): the rows follow it when it changes what
// Prewarm Apps' row does -- a dasd started after this SpringBoard made the rows (the 1.7.7 code review: they followed only when made again). Settings
// donates into the same index, by the same record, when it makes its own (TweakSearch.x): one donation, kept by either. One small read and a stat
// per record; nothing else is done unless the row comes or goes.
static void SFArmedChanged(void) {
    dispatch_async(gSFQueue, ^{
        int now = MSBDPrewarmAppsShown();
        if (gSFArmedSeen < 0 || now == gSFArmedSeen) return;   // (not made yet -- the start's refresh reads it then --, or the row stays as it is)
        SFLog([NSString stringWithFormat:@"the prewarm block's record: Prewarm Apps' row %@", now ? @"comes" : @"goes"]);
        SFTweakRefresh(@"the prewarm block's record changed");
    });
}
// The root helper's Keep Tailspin Off state (common/TailspinGuard.h; it says when it wrote one) the same way: the rows follow when the row comes or
// goes -- its first look after an install comes after this SpringBoard made the rows.
static void SFTailspinChanged(void) {
    dispatch_async(gSFQueue, ^{
        int now = MSBDTailspinRowShown();
        if (gSFTailspinSeen < 0 || now == gSFTailspinSeen) return;
        SFLog([NSString stringWithFormat:@"the root helper's Keep Tailspin Off state: its row %@", now ? @"comes" : @"goes"]);
        SFTweakRefresh(@"Keep Tailspin Off's state changed");
    });
}
static void SFWatchTweaks(void) {   // (PreferenceLoader's folder and the bundles folder: a tweak installed or removed -> 5 s after the last change)
    static NSMutableArray *keep;
    if (keep) return;
    keep = [NSMutableArray array];
    static NSUInteger pending = 0;
    for (NSString *dir in @[kMTSPLDir, kMTSBundleDir]) {
        int fd = open(dir.fileSystemRepresentation, O_EVTONLY);
        if (fd < 0) continue;
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK, dispatch_get_main_queue());
        dispatch_source_set_event_handler(src, ^{
            NSUInteger mine = ++pending;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (mine == pending) SFTweakRefresh(@"a tweak was installed or removed"); });
        });
        dispatch_source_set_cancel_handler(src, ^{ close(fd); });
        dispatch_resume(src);
        [keep addObject:src];
    }
}

#if DEBUG
// ==== debug builds: a probe of Spotlight's index (echo '<command>' > /tmp/msbd-spotfiles-test, with /tmp/macstatusbar-debug present) =============
// Only results whose name or identifier contains "msbd" are printed (our test files, our donated rows); anything else is counted, never shown.
@interface CSSearchQuery (MSBDPrivate)
- (void)setBundleIDs:(NSArray *)ids;
@end
static NSMutableArray *gSFQueries;
static void SFQuery(NSString *bundles, NSString *query) {
    if (!gSFQueries) gSFQueries = [NSMutableArray array];
    CSSearchQuery *q = [[CSSearchQuery alloc] initWithQueryString:query attributes:@[@"displayName", @"title", @"contentType", @"contentURL", @"path"]];
    if (![bundles isEqualToString:@"*"] && [q respondsToSelector:@selector(setBundleIDs:)]) [q setBundleIDs:[bundles componentsSeparatedByString:@","]];
    __block NSUInteger total = 0, shown = 0;
    NSMutableString *lines = [NSMutableString string];
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    q.foundItemsHandler = ^(NSArray<CSSearchableItem *> *items) {
        for (CSSearchableItem *it in items) {
            total++;
            CSSearchableItemAttributeSet *a = it.attributeSet;
            NSString *name = a.displayName ?: a.title ?: @"";
            if (![name.lowercaseString containsString:@"msbd"] && ![it.uniqueIdentifier.lowercaseString containsString:@"msbd"]) continue;
            NSString *b = [it respondsToSelector:NSSelectorFromString(@"bundleID")] ? [it valueForKey:@"bundleID"] : @"?";
            if (++shown <= 20) [lines appendFormat:@"\n   %@ | %@ | bundle %@ | domain %@ | type %@", name, it.uniqueIdentifier, b, it.domainIdentifier ?: @"-", a.contentType ?: @"-"];
        }
    };
    __weak CSSearchQuery *wq = q;
    q.completionHandler = ^(NSError *e) {
        SFLog([NSString stringWithFormat:@"query (%@) [%@]: %lu found, %lu shown, %.0f ms%@%@", bundles, query, (unsigned long)total, (unsigned long)shown, (CFAbsoluteTimeGetCurrent() - t0) * 1000, e ? [@" error " stringByAppendingString:e.localizedDescription] : @"", lines]);
        dispatch_async(dispatch_get_main_queue(), ^{ CSSearchQuery *s = wq; if (s) [gSFQueries removeObject:s]; });
    };
    [gSFQueries addObject:q];
    [q start];
}
static void SFWrite(NSString *path, BOOL coordinated) {   // (a test file, written the way our Finder writes into File Provider storage, or raw)
    NSData *d = [@"MacStatusBar&Dock Spotlight test file\n" dataUsingEncoding:NSUTF8StringEncoding];
    __block BOOL ok = NO; __block NSError *e = nil;
    if (coordinated) {
        NSError *ce = nil;
        [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:[NSURL fileURLWithPath:path] options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *u) { ok = [d writeToURL:u options:NSDataWritingAtomic error:&e]; }];
        if (ce) e = ce;
    } else ok = [d writeToFile:path options:NSDataWritingAtomic error:&e];
    SFLog([NSString stringWithFormat:@"write %@ (%@): %@%@", path.lastPathComponent, coordinated ? @"coordinated" : @"raw", ok ? @"ok" : @"failed", e ? [@" " stringByAppendingString:e.localizedDescription] : @""]);
}
static void SFRemove(NSString *path) {
    __block BOOL ok = NO; __block NSError *e = nil; NSError *ce = nil;
    [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:[NSURL fileURLWithPath:path] options:NSFileCoordinatorWritingForDeleting error:&ce byAccessor:^(NSURL *u) { ok = [[NSFileManager defaultManager] removeItemAtURL:u error:&e]; }];
    SFLog([NSString stringWithFormat:@"remove %@: %@%@", path.lastPathComponent, ok ? @"ok" : @"failed", (e ?: ce) ? [@" " stringByAppendingString:(e ?: ce).localizedDescription] : @""]);
}
static void SFOverride(BOOL add) {   // (can SpringBoard write into Settings' index? a test row, removed again)
    CSSearchableIndex *idx = MTSSpotIndex();
    if (!idx) { SFLog(@"override: no index"); return; }
    if (!add) { [idx deleteSearchableItemsWithIdentifiers:@[@"msbd-tweaksetting:root=MSBD_OVERRIDE_TEST"] completionHandler:^(NSError *e) { SFLog([NSString stringWithFormat:@"override delete: %@", e ? e.localizedDescription : @"ok"]); }]; return; }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CSSearchableItemAttributeSet *a = [[CSSearchableItemAttributeSet alloc] initWithItemContentType:@"com.apple.Preferences.firstParty"];
#pragma clang diagnostic pop
    a.title = a.displayName = a.subject = @"msbd override test";
    CSSearchableItem *it = [[CSSearchableItem alloc] initWithUniqueIdentifier:@"msbd-tweaksetting:root=MSBD_OVERRIDE_TEST" domainIdentifier:kMTIDomain attributeSet:a];
    it.expirationDate = [NSDate dateWithTimeIntervalSinceNow:3600];
    [idx indexSearchableItems:@[it] completionHandler:^(NSError *e) { SFLog([NSString stringWithFormat:@"override index: %@", e ? e.localizedDescription : @"ok"]); }];
}
// The folder enumerated through the File Provider, as the Files app does when it shows a folder (fetch the folder's item, observe its collection
// for a few seconds): only counts are logged.
static void SFEnumerate(NSString *folder) {
    id mgr = SFItemManager();
    if (!mgr) { SFLog(@"fpenum: no File Provider lookup"); return; }
    ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, NSSelectorFromString(@"fetchItemForURL:completionHandler:"), [NSURL fileURLWithPath:folder], ^(id item, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SEL make = NSSelectorFromString(@"collectionForFolderItem:");
            id col = item && [mgr respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, make, item) : nil;
            if (!col) { SFLog([NSString stringWithFormat:@"fpenum %@: no collection (%@)", folder.lastPathComponent, e.localizedDescription ?: @"no item"]); return; }
            if (!gSFCollections) gSFCollections = [NSMutableArray array];
            [gSFCollections addObject:col];
            if ([col respondsToSelector:@selector(startObserving)]) ((void (*)(id, SEL))objc_msgSend)(col, @selector(startObserving));
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                NSArray *items = [col respondsToSelector:@selector(items)] ? ((id (*)(id, SEL))objc_msgSend)(col, @selector(items)) : nil;
                NSUInteger ours = 0; for (id it in items) { NSString *n = [it respondsToSelector:NSSelectorFromString(@"filename")] ? [it valueForKey:@"filename"] : nil; if ([n.lowercaseString containsString:@"msbd"]) ours++; }
                SFLog([NSString stringWithFormat:@"fpenum %@: %lu items, %lu of them msbd test files", folder.lastPathComponent, (unsigned long)items.count, (unsigned long)ours]);
                if ([col respondsToSelector:@selector(stopObserving)]) ((void (*)(id, SEL))objc_msgSend)(col, @selector(stopObserving));
                [gSFCollections removeObject:col];
            });
        });
    });
}
static void SFTestCommand(NSString *cmd) {
    NSArray *w = [cmd componentsSeparatedByString:@" "];
    NSString *op = w.firstObject;
    NSString *rest = w.count > 1 ? [[w subarrayWithRange:NSMakeRange(1, w.count - 1)] componentsJoinedByString:@" "] : @"";
    if ([op isEqualToString:@"q"] && w.count >= 3) SFQuery(w[1], [[w subarrayWithRange:NSMakeRange(2, w.count - 2)] componentsJoinedByString:@" "]);
    else if ([op isEqualToString:@"write"] || [op isEqualToString:@"rawwrite"]) SFWrite(rest, [op isEqualToString:@"write"]);
    else if ([op isEqualToString:@"rm"]) SFRemove(rest);
    else if ([op isEqualToString:@"override"] || [op isEqualToString:@"overridedel"]) SFOverride([op isEqualToString:@"override"]);
    else if ([op isEqualToString:@"fpfetch"]) dispatch_async(gSFQueue, ^{ NSString *d = nil; BOOL ok = SFHandOver(rest, &d); SFLog([NSString stringWithFormat:@"fpfetch %@: %@ (%@)", rest.lastPathComponent, ok ? @"ok" : @"failed", d]); });
    else if ([op isEqualToString:@"scan"]) SFScanAll(@"test");
    else if ([op isEqualToString:@"fpenum"]) SFEnumerate(rest);
    else if ([op isEqualToString:@"fpindex"]) SFIndexNow(@"test");
    else if ([op isEqualToString:@"tweaks"]) SFTweakRefresh(@"test");
    else if ([op isEqualToString:@"removeall"]) notify_post(kMTSRemoveAllNote);
    else if ([op isEqualToString:@"state"]) SFLog([NSString stringWithFormat:@"state: files %d (lookup %@), folders %@, watched %lu, tweak switch %d, donated %@", gSFFilesOn, SFItemManager() ? @"ok" : @"missing",
        [SFFolders() valueForKey:@"lastPathComponent"], (unsigned long)gSFWatches.count, MTSSpotlightSwitch(), MTSStoredString(CFSTR("tweakSpotlightHash")) ?: @"nothing"]);
    else SFLog([NSString stringWithFormat:@"unknown command %@", op]);
}
static void SFTestPoll(void) {
    static time_t last = -1;
    struct stat sb;
    if (access("/tmp/macstatusbar-debug", F_OK) != 0 || stat("/tmp/msbd-spotfiles-test", &sb) != 0) { if (last == -1) last = 0; return; }
    if (sb.st_mtime == last) return;
    BOOL first = last == -1;
    last = sb.st_mtime;
    if (first) return;
    NSString *cmd = [[NSString stringWithContentsOfFile:@"/tmp/msbd-spotfiles-test" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    for (NSString *one in [cmd componentsSeparatedByString:@";"]) {
        NSString *c = [one stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (c.length) SFTestCommand(c);
    }
}
#endif

MSBD_INTERNAL void MSBDSpotlightFilesInit(void) {
    static BOOL sDone = NO;
    if (sDone) return;
    sDone = YES;
#ifndef MSBD_UNIT_TEST
    if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"]) return;
#endif
    gSFQueue = dispatch_queue_create("com.besiktasliseba.msbd.spotlightfiles", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    int t1 = 0, t2 = 0, t3 = 0;
    notify_register_dispatch("com.besiktasliseba.macstatusbar/prefsChanged", &t1, dispatch_get_main_queue(), ^(int t) {
        SFReadFilesSwitch(@"switch");
        dispatch_async(gSFQueue, ^{ if (!MTSSpotlightSwitch()) MTSSyncSpotlight(nil, NO, @"switched off"); });   // (Tweak Settings off while Settings is closed: the
    });                                                                                                          //  stock bar, the Spotlight guard; a no-op without a donation)
    // (Settings > Siri & Search > an app > Show Content in Search: -[AssistantDetailController setWhileSearchingShowContentEnabled:specifier:] writes
    // com.apple.spotlightui SBSearchDisabledBundles and posts this, on 15.6.1 and 16.7.7)
    notify_register_dispatch("com.apple.spotlightui.prefschanged", &t3, dispatch_get_main_queue(), ^(int t) { SFReadFilesSwitch(@"Siri & Search changed"); });
    notify_register_dispatch(kMTSRemoveAllNote, &t2, dispatch_get_main_queue(), ^(int t) {   // (MacStatusBar&Dock is being removed)
        dispatch_async(gSFQueue, ^{ MTSDeleteSpotlight(@"MacStatusBar&Dock removed"); });
    });
    int t4 = 0;
    notify_register_dispatch(kMSBDPrewarmArmedNote, &t4, dispatch_get_main_queue(), ^(int t) { SFArmedChanged(); });   // (dasd wrote a new record)
    int t5 = 0;
    notify_register_dispatch(kMSBDTailspinUpdated, &t5, dispatch_get_main_queue(), ^(int t) { SFTailspinChanged(); });   // (the root helper wrote its state)
    SFWatchTweaks();
    // (a short while after SpringBoard starts, out of the way of the start: the switches, and a tweak installed with this respring)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 25 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        SFReadFilesSwitch(@"SpringBoard started");
        SFTweakRefresh(@"SpringBoard started");
    });
#if DEBUG
    static dispatch_source_t poll;
    poll = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(poll, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC / 2, NSEC_PER_SEC / 10);
    dispatch_source_set_event_handler(poll, ^{ SFTestPoll(); });
    dispatch_resume(poll);
#endif
}
#ifndef MSBD_UNIT_TEST
// SpotlightFiles.x's own %ctor, as published (87, initializer check): its own initializer in __mod_init_func, linked after StatusBar.x, so it runs
// after StatusBar.x's whole %ctor on every path of it (switched off, Use Stock Status Bar, the normal start), as before Wave 1 M14
__attribute__((constructor)) static void MSBDSpotlightFilesCtor(void) { MSBDSpotlightFilesInit(); }
#endif

// ==== M14 Module Entry Points (MSBDSystemUtilities.h) ====
MSBD_INTERNAL void MSBDActivityMonitorOpenOnDisplay(NSString *displayKey) {
    (void)displayKey;
    DMActivityMonitorOpen();
}
MSBD_INTERNAL void MSBDActivityMonitorOpen(void) { MSBDActivityMonitorOpenOnDisplay(nil); }

MSBD_INTERNAL void MSBDAppLibraryGalleryInit(void) { DMALGalleryIconInit(); }
MSBD_INTERNAL void MSBDAppLibraryApplyPref(BOOL on) { DMALApplyPref(on); }
MSBD_INTERNAL BOOL MSBDAppLibraryIsOurs(id icon) { return DMALIsOurs(icon); }
MSBD_INTERNAL id MSBDAppLibraryIvarObj(id obj, const char *name) { return DMALIvarObj(obj, name); }

MSBD_INTERNAL void MSBDActMonCmdTabInstall(void) { DMAMCmdTabInstall(); }
MSBD_INTERNAL BOOL MSBDActMonCmdTabPicked(id controller, id item) { return DMAMCmdTabPicked(controller, item); }
MSBD_INTERNAL void MSBDActMonCmdTabTick(void) { DMAMCmdTabTick(); }
MSBD_INTERNAL void MSBDActMonCmdTabAppsForward(void) { DMAMCmdTabAppsForward(); }

MSBD_INTERNAL void MSBDMemoryMonitorLoadPrefs(void) { DMMemMonLoadPrefs(); }
MSBD_INTERNAL CGFloat MSBDMemoryMonitorLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, UIFont *barFont, CGFloat k) {
    return DMMemMonLayoutIcon(fg, left, midY, barFont, k);
}
MSBD_INTERNAL void MSBDMemoryMonitorNoteAppExit(SBApplication *app, NSString *bid, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit) {
    DMMemMonNoteAppExit(app, bid, domain, code, wasVoluntaryQuit);
}
MSBD_INTERNAL void MSBDMemoryRelaunchTick(void) { DMMemRelaunchTick(); }
MSBD_INTERNAL const void *MSBDMemoryMenuTextKey(void) { return kMemMenuTextKey; }
MSBD_INTERNAL const void *MSBDMemoryMenuIconKey(void) { return kMemMenuIconKey; }
MSBD_INTERNAL const void *MSBDMemoryMenuButtonKey(void) { return kMemMenuButtonKey; }
MSBD_INTERNAL UILabel *MSBDMemoryMenuTextLabelOf(UIView *fg) {
    id lbl = fg ? objc_getAssociatedObject(fg, kMemMenuTextKey) : nil;
    return [lbl isKindOfClass:[UILabel class]] ? (UILabel *)lbl : nil;
}

MSBD_INTERNAL void MSBDSpotlightBridgeInit(void) { DMSpotInit(); }
MSBD_INTERNAL void MSBDSpotlightPublishOff(void) { DMSpotPublishOff(); }
MSBD_INTERNAL void MSBDSpotlightReadPrefs(void) { DMSpotReadPrefs(); }
MSBD_INTERNAL void MSBDSpotlightNoteAppExit(NSString *bid, id context, unsigned domain, unsigned long long code) {   // (the guard of our additions there)
    if ([bid isEqualToString:@"com.apple.Spotlight"]) DMSpotEnded(context, domain, code);
}

#if DEBUG
MSBD_INTERNAL void MSBDActMonDebugTrigger(NSString *cmd) { DMAMDebugTrigger(cmd); }
MSBD_INTERNAL void MSBDActMonProbe(void) { DMActMonProbe(); }
MSBD_INTERNAL void MSBDAppLibraryGalleryDump(void) { DMALGalleryDump(); }
MSBD_INTERNAL void MSBDSpotlightDebugWrite(NSString *why) { DMSpotWrite(why); }
MSBD_INTERNAL void MSBDSpotlightDebugPicked(uint64_t st) { DMSpotPicked(st); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDSpotlightDebugItems(void) { return gSpotItems; }
MSBD_INTERNAL uint64_t MSBDSpotlightDebugGen(void) { return gSpotGen; }
MSBD_INTERNAL CFTimeInterval MSBDSpotlightDebugWrittenAt(void) { return gSpotWrittenAt; }
#endif
