// test-aerialtap.c: common/AerialTap.h, each step in a process of its own as SpringBoard's are (test-aerialtap.sh runs them).
#include "../common/AerialTap.h"
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
static int on(void) { Boolean valid = 0; CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN)); Boolean v = CFPreferencesGetAppBooleanValue(CFSTR("AerialEnabled"), CFSTR(MSBD_AERIAL_TAP_DOMAIN), &valid); return valid ? v != 0 : -1; }
static void set(CFPropertyListRef v) { CFPreferencesSetAppValue(CFSTR("AerialEnabled"), v, CFSTR(MSBD_AERIAL_TAP_DOMAIN)); CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN)); }
int main(int c, char **v) {
    const char *a = c > 1 ? v[1] : "";
    if (!strcmp(a, "on")) set(kCFBooleanTrue);
    else if (!strcmp(a, "off")) set(kCFBooleanFalse);
    else if (!strcmp(a, "none")) { set(NULL); CFPreferencesSetAppValue(CFSTR(MSBD_AERIAL_TAP_MARK), NULL, CFSTR(MSBD_AERIAL_TAP_DOMAIN)); CFPreferencesAppSynchronize(CFSTR(MSBD_AERIAL_TAP_DOMAIN)); }
    else if (!strcmp(a, "tap")) { MSBDAerialTapBegins(); int during = on(); MSBDAerialTapEnds(); printf("during %d after %d\n", during, on()); }
    else if (!strcmp(a, "tapdies")) { MSBDAerialTapBegins(); kill(getpid(), SIGKILL); }
    else if (!strcmp(a, "start")) printf("mended %d on %d\n", MSBDAerialTapMend(), on());
    return 0;
}
