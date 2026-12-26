// PointerHost.h -- which SpringBoard hides the pointer (692). Plain C: tools/test-pointerhost.sh.
// "The pointer is hidden" (Hide in Virtual Mac; iPadOS 15: it is on the TV desktop) is a word of SpringBoard's in notifyd, read by our part in pointeruid.
// pointeruid goes on when SpringBoard ends, and so does the word. Ended for good for us -- a crash into Safe Mode, the crash guard, the part switched off --
// nobody took it back, and the pointer stayed away until a restart, its clicks still landing. So SpringBoard says its pid, and pointeruid takes the words
// back when that process ends.
#ifndef MSBD_POINTER_HOST_H
#define MSBD_POINTER_HOST_H
#include <notify.h>
#include <stdint.h>
#include <unistd.h>
#ifndef MSBD_MP_HOST   // (the test's own name)
#define MSBD_MP_HOST "com.besiktasliseba.macpointer.host"
#endif
static inline void MSBDPointerHostSay(void) {   // (SpringBoard, before it says that the pointer is hidden; once)
    static int token = 0;
    if (token) return;
    if (notify_register_check(MSBD_MP_HOST, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    notify_set_state(token, (uint64_t)getpid());
}
#endif
