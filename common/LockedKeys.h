// LockedKeys.h -- a hardware keyboard's keys while the Lock Screen or the Cover Sheet shows (1.9.5.2), plain C so the Mac test
// (tools/test-lockedkeys.sh) runs this very code.
// Finder's windows, TextEdit, Activity Monitor and the desktop live in SpringBoard, and so does the Lock Screen: a key pressed there came to
// SpringBoard as well, and the window that had been active behind it took it -- Command-Delete moved the selected files to the Trash, Command-W closed
// the window, Return began a rename, letters went into the text being typed. An app behind the Lock Screen gets no key. So while the Lock Screen or the
// Cover Sheet (Notification Center too) shows, or the screen is off, ours take none either and hold nothing of the keyboard; when the screen is back,
// the window that was active has the keys again, and its text field the typing.
#ifndef MSBD_LOCKED_KEYS_H
#define MSBD_LOCKED_KEYS_H

// Nothing of ours takes a key now. coverShown: also an unlocked Cover Sheet; iPadOS reports no lock at all on an iPad without a passcode.
static inline int MSBDKeysLockedNow(int screenOff, int uiLocked, int coverShown) { return screenOff || uiLocked || coverShown; }

typedef enum {
    kMSBDLockKeysNothing = 0,
    kMSBDLockKeysGive,     // the focus, the typing and the shortcuts' catcher given back, remembered as held
    kMSBDLockKeysTake,     // the screen is back: taken again by the window that is still active
    kMSBDLockKeysWait,     // ... but another app came to the front meanwhile: looked at again next time (the front-app watcher decides first)
    kMSBDLockKeysForget,   // ... but no window of ours is active any more
} MSBDLockKeysStep;
// One look. held: given back for a lock before; active: a window of ours is the active one; holding: it has something of the keyboard (also one that
// took it behind the lock: a sheet's field); otherApp: the app in front is another one than when the window became active.
static inline MSBDLockKeysStep MSBDLockKeysStepFor(int locked, int held, int active, int holding, int otherApp) {
    if (locked) return active && (!held || holding) ? kMSBDLockKeysGive : kMSBDLockKeysNothing;
    if (!held) return kMSBDLockKeysNothing;
    if (!active) return kMSBDLockKeysForget;
    return otherApp ? kMSBDLockKeysWait : kMSBDLockKeysTake;
}

#endif
