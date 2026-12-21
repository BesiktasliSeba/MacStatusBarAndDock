// FrontWindowKeys.h -- when the window in front is asked SpringBoard's keyboard focus (MSBDWindowState.x DMFrontWindowTakesKeys: the gate's pass
// when an app comes to the front, the front-window follow, the desktop giving its keys back), plain Foundation so the Mac test
// (tools/test-frontwindowkeys.m) runs this very code.
//  - 385 (KT, 15.6.1, Aerial, hardware keyboard; pinned on 17.5.1 with the same build): typing in a text app's window, a click in the window of an
//    app with no text field (our Calculator: its keys are key commands, it never asks the keyboard arbiter) brought that window to the front, and
//    the gate (KeyboardBehind.h) then kept the text app's scene from the keyboard. SpringBoard's focus went to nothing -- "external scene with
//    focus (null), deferring target scene com.apple.springboard", still so 3 s later -- as the click's own focus request had met the prevent-focus
//    assertion the Calculator's scene had a moment before, while it was behind. Nothing asked again, so the hardware keys went to the Home Screen
//    behind the windows: the arrows moved its focus ring over the Dock's icons, Return opened the icon in focus (KT: iCleaner), the digits were lost.
//    A Dock icon bringing the window forward did the same.
//  - So the window in front asks for the focus, as a click in it would, when the keys sit with an app that is kept behind, or with SpringBoard
//    itself while nothing of SpringBoard's own wants them (Spotlight, our menus and dialogs, the Mac Switcher, the App Switcher, Cover Sheet, Control
//    Center, the desktop's selection or typing, the screen off or locked). Only with a hardware keyboard: the on-screen keyboard is left as iPadOS
//    has it (an app's keyboard comes with a tap in its own field).
#ifndef MSBD_FRONT_WINDOW_KEYS_H
#define MSBD_FRONT_WINDOW_KEYS_H
#import <Foundation/Foundation.h>

// active: the active app (the menu bar's, its window in front; nil: none, or a window of our own such as Finder); readable: SpringBoard's focus
// could be read; holder: the app whose scene has the focus (nil or empty: SpringBoard itself); behind: the apps kept from the keyboard (the gate's
// list); hardwareKeyboard: one is attached; springBoardKeeps: something of SpringBoard's own has the keys now. YES: ask the focus for active's window.
static inline BOOL MSBDFrontWindowAsksKeys(NSString *active, BOOL readable, NSString *holder, NSSet<NSString *> *behind, BOOL hardwareKeyboard, BOOL springBoardKeeps) {
    if (!hardwareKeyboard || !readable || !active.length) return NO;
    if (holder.length) return ![holder isEqualToString:active] && [behind containsObject:holder];
    return !springBoardKeeps;
}

#endif
