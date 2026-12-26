// EnginesApply.h -- Settings asks the root helper to let the picked window engine load, and only it (Choicy's lists, iCleaner Pro's names), and hears when that is
// done (694). The helper runs at most once in 2 s, so a second switch turned right after the first is worked at up to 2 s later, and a respring in between came
// up with what the first one had asked for. The word of the end is when that run began, by a clock every process reads the same: a run that began after the
// question has seen the choice. Any program could write the word: nothing hangs on it but how long Respring Now waits.
#pragma once
#include <notify.h>
#include <stdint.h>
#include <time.h>
#ifndef MSBD_ENGINES_APPLY   // (the Mac test has names of its own)
#define MSBD_ENGINES_APPLY "com.besiktasliseba.msb.engines.apply"
#define MSBD_ENGINES_DONE "com.besiktasliseba.msb.engines.done"
#endif
static inline uint64_t MSBDEnginesNow(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1000000ULL; }   // (ms; goes on while the iPad sleeps, no one can set it)
static inline int *MSBDEnginesToken(void) { static int t = NOTIFY_TOKEN_INVALID; if (t == NOTIFY_TOKEN_INVALID && notify_register_check(MSBD_ENGINES_DONE, &t) != NOTIFY_STATUS_OK) t = NOTIFY_TOKEN_INVALID; return &t; }
static inline void MSBDEnginesSayDone(uint64_t began) { int t = *MSBDEnginesToken(); if (t != NOTIFY_TOKEN_INVALID) { notify_set_state(t, began); notify_post(MSBD_ENGINES_DONE); } }   // (the helper; it keeps the token, so the word lives as long as it)
static inline int MSBDEnginesDoneSince(uint64_t asked) { uint64_t st = 0; int t = *MSBDEnginesToken(); return t != NOTIFY_TOKEN_INVALID && notify_get_state(t, &st) == NOTIFY_STATUS_OK && st >= asked; }
