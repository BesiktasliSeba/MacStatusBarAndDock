// test-escrule.c -- Mac test of Esc Ends Typing in Windows' rule (appbridge/EscRule.h, used by AppBridge.x MABEscEndsTypingNow): the 1.3.3 audit
// M-9 cases keep Esc in the session (terminals, virtual machines, remote desktops read the keys themselves), a text input of the app's own that does
// not read the keys ends its typing again (1.7.1 item 10), UIKit's fields and views as before, and every older rule still holds.
#include <stdio.h>
#include "../appbridge/EscRule.h"
static int fails = 0, checks = 0;
static void Expect(const char *what, int got, int want) { checks++; if (got != want) { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } else printf("PASS  %s\n", what); }
static MSBDEscState Base(void) { MSBDEscState s = {0}; s.typing = 1; s.inWindow = 1; return s; }
int main(void) {
    MSBDEscState s;
    s = Base(); s.uikitText = 1;
    Expect("UIKit's text field in a window (Notes, Messages, Settings' search): Esc ends the typing", MSBDEscEndsTyping(s), 1);
    s = Base(); s.uikitText = 1; s.appReadsKeys = 1;
    Expect("  ... also when the app reads keys elsewhere in the chain (as before 1.7.1: UIKit's own fields always ended it)", MSBDEscEndsTyping(s), 1);
    s = Base(); s.appReadsKeys = 1;
    Expect("M-9: a terminal / virtual machine / remote desktop view of the app's own reading the keys: Esc stays the session's", MSBDEscEndsTyping(s), 0);
    s = Base();
    Expect("item 10: a text input of the app's own that does not read the keys: Esc ends its typing again (1.3.3 to 1.7.0: left alone)", MSBDEscEndsTyping(s), 1);
    s = Base(); s.appEscCommand = 1;
    Expect("  ... unless the app has its own Esc shortcut from it up", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.appEscCommand = 1;
    Expect("the app's own Esc shortcut (cancelling a search): the app's", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.composing = 1;
    Expect("a composition in progress (marked text): the input method's", MSBDEscEndsTyping(s), 0);
    s = Base(); s.webContent = 1;
    Expect("web content: the page's", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.terminalApp = 1;
    Expect("a terminal app: Esc is a key there", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.switchOff = 1;
    Expect("the switch off: nothing", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.inWindow = 0;
    Expect("full screen: the app keeps Esc (the feature is for windows)", MSBDEscEndsTyping(s), 0);
    s = Base(); s.inWindow = 0;
    Expect("full screen, an input of the app's own: the app keeps Esc", MSBDEscEndsTyping(s), 0);
    s = Base(); s.uikitText = 1; s.modifiers = 1;
    Expect("Esc with Cmd, Ctrl or Alt: a shortcut, not ours", MSBDEscEndsTyping(s), 0);
    s = Base(); s.typing = 0;
    Expect("nothing typing: nothing to end", MSBDEscEndsTyping(s), 0);
    // which window is typed in: { scene, key window, its first responder }
    MSBDEscWindow one[] = { { 0, 0, MSBDEscNobody }, { 0, 1, MSBDEscText } };
    Expect("the key window's text input", MSBDEscTypingWindow(one, 2), 1);
    MSBDEscWindow sheet[] = { { 0, 0, MSBDEscText }, { 0, 1, MSBDEscText } };
    Expect("a sheet's name field over a page that keeps its own cursor: the sheet's", MSBDEscTypingWindow(sheet, 2), 1);
    MSBDEscWindow plain[] = { { 0, 0, MSBDEscText }, { 0, 1, MSBDEscOther } };
    Expect("a sheet without a cursor over such a page: nobody types", MSBDEscTypingWindow(plain, 2), -1);
    MSBDEscWindow idle[] = { { 0, 0, MSBDEscText }, { 0, 1, MSBDEscNobody } };
    Expect("a key window where nothing has the keys: the text input elsewhere, as before", MSBDEscTypingWindow(idle, 2), 0);
    MSBDEscWindow nokey[] = { { 0, 0, MSBDEscNobody }, { 0, 0, MSBDEscText }, { 0, 0, MSBDEscText } };
    Expect("no key window: the first text input, as before", MSBDEscTypingWindow(nokey, 3), 1);
    MSBDEscWindow two[] = { { 0, 1, MSBDEscOther }, { 1, 0, MSBDEscText } };
    Expect("another window of the app (its own scene) is typed in: found, as before", MSBDEscTypingWindow(two, 2), 1);
    Expect("no windows: nobody", MSBDEscTypingWindow(two, 0), -1);
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
