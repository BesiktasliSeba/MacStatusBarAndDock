// Extend to External Display, iPadOS 15: the window engine word. The TV desktop (statusbar/Ext15Desktop.m) runs only with Aerial or Zetsu; SpringBoard
// says which engine is active in the notify state below each time it looks at the switch (XAutoDesktop), and Settings reads it to show the
// switch disabled with a line saying why (MSBRootListController.m). The word is only what Settings shows: SpringBoard decides from the engine
// itself, so a wrong word written by another process can change a greyed switch, never what runs.
#ifndef MSBD_EXT15_ENGINE_H
#define MSBD_EXT15_ENGINE_H
#define MSBD_EXT15_ENGINE_WORD "com.besiktasliseba.ext15.engine"
// engineState (MSBDWindowCore.x MSBExt15EngineState): 1 = Aerial or Zetsu is the active engine, 0 = another engine or windowing off, 2 = not decided yet.
// The word: 1 = Aerial or Zetsu, 2 = neither, 0 = not known (never said, or not decided yet).
static inline unsigned long long MSBDExt15EngineWord(int engineState) { return engineState == 1 ? 1ULL : (engineState == 0 ? 2ULL : 0ULL); }
// Settings: the switch is disabled only when SpringBoard said "neither"; not known = enabled (SpringBoard still decides when it is switched on).
static inline int MSBDExt15SwitchDisabled(unsigned long long word) { return word == 2ULL; }

// Settings > Displays > Advanced: the display's own resolution; Refresh Rate and High Dynamic Range (a rate is asked for by its number). SpringBoard sets it and asks on the iPad whether to keep it (Ext15Desktop.m), so Settings
// only asks: the notify state below, what is asked for in its low byte and the time above it. A word older than 10 seconds, or from the future, asks for
// nothing (one left behind by a Settings that quit is never answered later). When a choice was kept or went back, SpringBoard posts the second name.
#define MSBD_EXT15_RES_ASK     "com.besiktasliseba.ext15.resolution.ask"
#define MSBD_EXT15_RES_CHANGED "com.besiktasliseba.ext15.resolution.changed"
enum { kMSBDExt15ResFull = 1, kMSBDExt15Res1080 = 2, kMSBDExt15HDROff = 3, kMSBDExt15HDROn = 4, kMSBDExt15Turn0 = 5, kMSBDExt15Turn270 = 8 };   // (Turn0 to Turn270: Rotation, common/TVRotation.h; a release build does nothing for it)
static inline int MSBDExt15RateOK(int hz) { return hz >= 20 && hz <= 240; }
static inline unsigned long long MSBDExt15AskWord(int what, unsigned long long now) { return now << 8 | (unsigned long long)(what & 0xff); }
static inline int MSBDExt15AskRead(unsigned long long word, unsigned long long now) {   // 0: nothing asked
    unsigned long long at = word >> 8; int what = (int)(word & 0xff);
    return at && at <= now + 1 && now <= at + 10 && ((what >= kMSBDExt15ResFull && what <= kMSBDExt15Turn270) || MSBDExt15RateOK(what)) ? what : 0;
}
#endif
