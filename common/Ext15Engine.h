// Extend to External Display, iPadOS 15: the window engine word. The TV desktop (statusbar/Ext15Desktop.m) runs only with the Aerial engine; SpringBoard
// says which engine is active in the notify state below each time it looks at the switch (XAutoDesktop), and Settings reads it to show the
// switch disabled with a line saying why (MSBRootListController.m). The word is only what Settings shows: SpringBoard decides from the engine
// itself, so a wrong word written by another process can change a greyed switch, never what runs.
#ifndef MSBD_EXT15_ENGINE_H
#define MSBD_EXT15_ENGINE_H
#define MSBD_EXT15_ENGINE_WORD "com.besiktasliseba.ext15.engine"
// engineState (MSBDWindowCore.x MSBExt15EngineState): 1 = Aerial is the active engine, 0 = another engine or windowing off, 2 = not decided yet.
// The word: 1 = Aerial, 2 = not Aerial, 0 = not known (never said, or not decided yet).
static inline unsigned long long MSBDExt15EngineWord(int engineState) { return engineState == 1 ? 1ULL : (engineState == 0 ? 2ULL : 0ULL); }
// Settings: the switch is disabled only when SpringBoard said "not Aerial"; not known = enabled (SpringBoard still decides when it is switched on).
static inline int MSBDExt15SwitchDisabled(unsigned long long word) { return word == 2ULL; }
#endif
