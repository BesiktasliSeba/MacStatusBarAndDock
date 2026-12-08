// test-audiotitle.c -- Mac test of common/AudioTitle.h (1.7.8): when the menu bar's Audio title shows, from the system audio controller's answer.
// The A12Z's muted Spotify preview (1 Nov): one session listed, the "audio is playing somewhere" flag 0 -- no title. Run by test-audiotitle.sh.
// 1.8.9.7: how often the question is asked (MSBDAudioNextRead) and when the play-state notification is no longer trusted (MSBDAudioStartMissed).
#include <stdio.h>
#include "../common/AudioTitle.h"
static int fails = 0, checks = 0;
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
static void Dbl(const char *what, double got, double want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %g, want %g)\n", what, got, want); } }
int main(void) {
    Int("a listed session the flag calls silent (a muted preview: Spotify's home feed, A12Z 18.5) -> no title", MSBDAudioTitlePlaying(0, 1), 0);
    Int("the flag says sound, one session listed (Spotify playing) -> the title", MSBDAudioTitlePlaying(1, 1), 1);
    Int("the flag says sound, no session the list matches to an app (a daemon, web audio not listed) -> the title", MSBDAudioTitlePlaying(1, 0), 1);
    Int("the flag says sound, no list at all -> the title", MSBDAudioTitlePlaying(1, -1), 1);
    Int("silence: the flag 0, nothing listed -> no title", MSBDAudioTitlePlaying(0, 0), 0);
    Int("silence: the flag 0, no list -> no title", MSBDAudioTitlePlaying(0, -1), 0);
    Int("no flag from the controller, a session listed -> the list decides: the title (as before 1.7.8)", MSBDAudioTitlePlaying(-1, 2), 1);
    Int("no flag, nothing listed -> no title", MSBDAudioTitlePlaying(-1, 0), 0);
    Int("no flag, no list -> no title", MSBDAudioTitlePlaying(-1, -1), 0);
    Int("a flag that is not 0 or 1 counts as no answer (the list decides)", MSBDAudioTitlePlaying(7, 0), 0);
    // 1.8.9.7: the question's pace. Quiet = the notification trusted, the flag 0, nothing listed, no title, no menu.
    Dbl("all quiet, the notification trusted -> a safety read every 15 s", MSBDAudioNextRead(1, 0, 0, 0, 0), 15.0);
    Dbl("no notification on this iPadOS (or no longer trusted) -> once a second, as before", MSBDAudioNextRead(0, 0, 0, 0, 0), 1.0);
    Dbl("the flag says sound -> once a second", MSBDAudioNextRead(1, 1, 0, 0, 0), 1.0);
    Dbl("no flag (-1) -> once a second", MSBDAudioNextRead(1, -1, 0, 0, 0), 1.0);
    Dbl("a session listed the flag calls silent (a muted preview) -> once a second (the menu names it)", MSBDAudioNextRead(1, 0, 1, 0, 0), 1.0);
    Dbl("no list yet (-1: before the first answer) -> once a second", MSBDAudioNextRead(1, 0, -1, 0, 0), 1.0);
    Dbl("the Audio title still up (its 3 s grace) -> once a second", MSBDAudioNextRead(1, 0, 0, 1, 0), 1.0);
    Dbl("a menu open -> once a second (the Audio menu's rows)", MSBDAudioNextRead(1, 0, 0, 0, 1), 1.0);
    Dbl("before the first answer (-1, -1) -> once a second", MSBDAudioNextRead(1, -1, -1, 0, 0), 1.0);
    {   // exhaustive: 15 s only in the one quiet state, and never slower than the safety read
        int slow = 0, bad = 0;
        for (int e = 0; e <= 1; e++) for (int f = -1; f <= 1; f++) for (long l = -1; l <= 2; l++) for (int sh = 0; sh <= 1; sh++) for (int m = 0; m <= 1; m++) {
            double v = MSBDAudioNextRead(e, f, l, sh, m);
            if (v > 1.0) { slow++; if (!(e == 1 && f == 0 && l == 0 && sh == 0 && m == 0)) bad++; }
            if (v > kMSBDAudioSafetyRead || v < 1.0) bad++;
        }
        Int("of 96 states only the one quiet state reads slower than once a second", slow == 1 && bad == 0, 1);
    }
    Int("a quiet-pace read finds the flag 1 with no notification since -> a missed start (back to once a second)", MSBDAudioStartMissed(1, 1, 0, 0), 1);
    Int("... or a session listed with no notification -> a missed start", MSBDAudioStartMissed(1, 0, 1, 0), 1);
    Int("a start with its notification -> not missed", MSBDAudioStartMissed(1, 1, 1, 1), 0);
    Int("a once-a-second read (not the quiet pace) finds a start -> not counted (the notification was not relied on)", MSBDAudioStartMissed(0, 1, 1, 0), 0);
    Int("a quiet-pace read finds silence -> not missed", MSBDAudioStartMissed(1, 0, 0, 0), 0);
    Int("a quiet-pace read finds no flag and no list -> not missed", MSBDAudioStartMissed(1, -1, -1, 0), 0);
    printf("%s: %d/%d\n", fails ? "test-audiotitle FAILED" : "test-audiotitle: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
