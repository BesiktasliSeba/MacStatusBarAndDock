// MSBDDebugTriggers.h -- Internal module interface for M15 MSBDDebugTriggers.x (Wave 1, #if DEBUG only; 0 bytes in FINALPACKAGE=1).
#pragma once

#import "MSBDCoreInternal.h"
#import <QuartzCore/QuartzCore.h>

#ifndef MSBD_DMTOUCHPHASE_DEFINED
#define MSBD_DMTOUCHPHASE_DEFINED 1
typedef enum { DMTouchDown, DMTouchMove, DMTouchUp, DMTouchWarm } DMTouchPhase;
#endif

#ifndef MSBD_HIDCLIENTREF2_DEFINED
#define MSBD_HIDCLIENTREF2_DEFINED 1
typedef void *HIDClientRef2;
#endif

#ifndef MSBD_DMPERFSLOT_DEFINED
#define MSBD_DMPERFSLOT_DEFINED 1
typedef struct { const char *name; double sum, max; int n; } DMPerfSlot;
#endif

#if DEBUG
MSBD_INTERNAL void MSBDDebugTriggersInitInCtor(void);
MSBD_INTERNAL void MSBDDebugInitSceneAndKillHooks(void);
MSBD_INTERNAL void MSBDDebugCheckTrigger(void);
MSBD_INTERNAL void MSBDDebugPollWhileOff(void);
MSBD_INTERNAL void MSBDDebugUpdateFlashRecorder(void);
MSBD_INTERNAL void MSBDDebugSnapshot(void);
MSBD_INTERNAL void MSBDDebugWatchState(void);

MSBD_INTERNAL BOOL DMWatching(void);
MSBD_INTERNAL void DMWatchLog(NSString *what, id view, double value);

MSBD_INTERNAL BOOL DMPerfOn(void);
MSBD_INTERNAL DMPerfSlot *DMPerfSlotFor(const char *name);
MSBD_INTERNAL void DMPerfReport(void);
#define DM_PERF(label, stmt) do { if (!DMPerfOn()) { stmt; break; } CFTimeInterval _pb = CACurrentMediaTime(); stmt; \
    double _pms = (CACurrentMediaTime() - _pb) * 1000.0; DMPerfSlot *_ps = DMPerfSlotFor(label); if (_ps) { _ps->sum += _pms; _ps->n++; if (_pms > _ps->max) _ps->max = _pms; } } while (0)

MSBD_INTERNAL CFTimeInterval MSBDDebugIdleQuietUntil(void);
MSBD_INTERNAL CFTimeInterval MSBDDebugDotsTraceUntil(void);
MSBD_INTERNAL void MSBDDebugArmNextStageTrace(CALayer *layer);

MSBD_INTERNAL void DMSpanSample(BOOL start, NSString *what);
MSBD_INTERNAL void DMSMDebugWindows(void);
MSBD_INTERNAL void DMLockCycleStep(int tries);
MSBD_INTERNAL BOOL DMCtxTraceOn(void);
MSBD_INTERNAL NSString *DMCtxTraceName(id e);
MSBD_INTERNAL NSString *DMSWStack(void);
MSBD_INTERNAL NSString *DMSWDescribe(id o);
MSBD_INTERNAL NSString *DMHIDTouchDesc(UIEvent *event);

MSBD_INTERNAL uint64_t DMTrackpadSenderID(void);
MSBD_INTERNAL void DMPadTouchN(uint64_t sender, const CGPoint *pts, int count, DMTouchPhase phase);
MSBD_INTERNAL void DMSysTouchReady(void (^go)(void));

#define DMCheckTrigger() MSBDDebugCheckTrigger()
#define DMTriggerPollWhileOff() MSBDDebugPollWhileOff()
#else
static inline void MSBDDebugTriggersInitInCtor(void) {}
static inline void MSBDDebugInitSceneAndKillHooks(void) {}
static inline void MSBDDebugCheckTrigger(void) {}
static inline void MSBDDebugPollWhileOff(void) {}
static inline void MSBDDebugUpdateFlashRecorder(void) {}
static inline void MSBDDebugSnapshot(void) {}
static inline void MSBDDebugWatchState(void) {}

static inline BOOL DMWatching(void) { return NO; }
static inline void DMWatchLog(NSString *what, id view, double value) { (void)what; (void)view; (void)value; }

static inline BOOL DMPerfOn(void) { return NO; }
static inline DMPerfSlot *DMPerfSlotFor(const char *name) { (void)name; return NULL; }
static inline void DMPerfReport(void) {}
#define DM_PERF(label, stmt) do { stmt; } while (0)

static inline CFTimeInterval MSBDDebugIdleQuietUntil(void) { return 0; }
static inline CFTimeInterval MSBDDebugDotsTraceUntil(void) { return 0; }
static inline void MSBDDebugArmNextStageTrace(CALayer *layer) { (void)layer; }
static inline void DMSMDebugWindows(void) {}
#endif
