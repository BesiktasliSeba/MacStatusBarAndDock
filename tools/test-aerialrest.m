// test-aerialrest.m: when Settings says that Aerial runs on its own for this run (common/AerialRest.h), on a notify state of this run's own.
// Built and run by test-aerialrest.sh.
#import "AerialRest.h"
#include <spawn.h>
#include <sys/wait.h>
extern char **environ;
static int gFail;
#define CHECK(c, t) do { BOOL ok_ = (c); printf("%s  %s\n", ok_ ? "PASS" : "FAIL", t); if (!ok_) gFail++; } while (0)
int main(int argc, char **argv) {
    if (argc > 1) { char c; MSBDAerialRestSay(); (void)!write(1, "x", 1); (void)!read(0, &c, 1); return 0; }   // (SpringBoard: says it, lives on until its input ends)
    @autoreleasepool {
        CHECK(!MSBDAerialRests(@"aerial"), "nothing said by SpringBoard: nothing said");
        // SpringBoard is a process of its own (this program again, with a word): it says it, lives on for a moment, and ends
        int go[2], up[2]; if (pipe(go) || pipe(up)) return 2;
        posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
        posix_spawn_file_actions_adddup2(&fa, go[0], 0); posix_spawn_file_actions_adddup2(&fa, up[1], 1);
        posix_spawn_file_actions_addclose(&fa, go[1]); posix_spawn_file_actions_addclose(&fa, up[0]);
        pid_t sb = 0; char *args[] = { argv[0], "springboard", NULL };
        if (posix_spawn(&sb, argv[0], &fa, NULL, args, environ) != 0) return 2;
        char c; close(go[0]); close(up[1]); (void)!read(up[0], &c, 1);
        CHECK(MSBDAerialRests(@"aerial"), "left out for this run, Aerial picked: Settings says so");
        CHECK(MSBDAerialRests(@"aerial"), "  asked again (the page opened a second time): still");
        CHECK(!MSBDAerialRests(@"zetsu") && !MSBDAerialRests(@"stagemanager") && !MSBDAerialRests(nil) && !MSBDAerialRests(@5), "another engine picked, or none: nothing said");
        close(go[1]); int st = 0; waitpid(sb, &st, 0);
        for (int i = 0; i < 40 && MSBDAerialRests(@"aerial"); i++) usleep(50000);
        CHECK(!MSBDAerialRests(@"aerial"), "that SpringBoard has ended (a respring): nothing said any more");
        CHECK([MSBDAerialRestFooter(@"One.\n\nTwo.") isEqualToString:@MSBD_AERIAL_REST_TEXT "\n\nOne.\n\nTwo."], "said first, the group's own sentences after it");
        CHECK([MSBDAerialRestFooter(nil) isEqualToString:@MSBD_AERIAL_REST_TEXT], "a group without a footer: the line alone");
    }
    return gFail ? 1 : 0;
}
