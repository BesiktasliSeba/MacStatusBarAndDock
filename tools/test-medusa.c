// test-medusa.c -- Mac test of statusbar/MedusaRule.h (264, KT 14 Dec, M2 iPadOS 16.6): what SpringBoard is told when it asks whether an app can
// be resized (-[SBApplication isMedusaCapable]). The Stage Manager engine makes a UIRequiresFullScreen app that can be a window (Settings) resizable,
// so Apple's Stage Manager gives it a normal window and not its compatibility window; an app that only runs full screen keeps SpringBoard's answer;
// MilkyWay4 / Zetsu as before (every app); Aerial and no engine: unchanged. 264c (review 268 F1): only a NO whose one reason is UIRequiresFullScreen
// is turned -- a landscape-only, portrait-only, iPhone-only or launch-image app keeps SpringBoard's (or TrollPad's) NO. Run by test-medusa.sh.
#include <stdio.h>
#include "../statusbar/MedusaRule.h"
static int fails = 0, checks = 0;
static void Int(const char *what, int got, int want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %d, want %d)\n", what, got, want); } }
// UIInterfaceOrientation bits as StatusBar.x DMAppMedusaFlagOnly sets them: 1 portrait, 2 upside down, 3 landscape right, 4 landscape left
enum { P = 1 << 1, PU = 1 << 2, LR = 1 << 3, LL = 1 << 4, ALL = P | PU | LR | LL };
int main(void) {
    enum { N = kMSBDMedusaEngineNone, MW = kMSBDMedusaEngineMilkyWay, AE = kMSBDMedusaEngineAerial, ZE = kMSBDMedusaEngineZetsu };
    // Stage Manager engine (DMActiveEngine says none, DMSMEngine on); canBeWindow = UIRequiresFullScreen is the only reason and not full screen only
    Int("SM engine: Settings (UIRequiresFullScreen the only reason) is resizable", MSBDMedusaAnswer(0, N, 1, 1), 1);
    Int("SM engine: an app with another reason for the NO (or full screen only) keeps SpringBoard's NO", MSBDMedusaAnswer(0, N, 1, 0), 0);
    Int("SM engine: an app SpringBoard already counts as resizable stays so", MSBDMedusaAnswer(1, N, 1, 1), 1);
    Int("SM engine: ... also one we would not turn (SpringBoard's YES is never taken away)", MSBDMedusaAnswer(1, N, 1, 0), 1);
    // no engine of ours (windowing off, Stage Manager off or another engine picked but not on)
    Int("no engine: SpringBoard's NO unchanged", MSBDMedusaAnswer(0, N, 0, 1), 0);
    Int("no engine: SpringBoard's YES unchanged", MSBDMedusaAnswer(1, N, 0, 0), 1);
    // the third-party engines
    Int("MilkyWay4: every app resizable (as before)", MSBDMedusaAnswer(0, MW, 0, 0), 1);
    Int("Zetsu: every app resizable (as before)", MSBDMedusaAnswer(0, ZE, 0, 0), 1);
    Int("Aerial: its own answer (ours unchanged: SpringBoard's)", MSBDMedusaAnswer(0, AE, 0, 1), 0);
    // when the app's Info.plist is read at all
    Int("the app check runs only for SM + NO", MSBDMedusaNeedsAppCheck(0, N, 1), 1);
    Int("  ... not for SpringBoard's YES", MSBDMedusaNeedsAppCheck(1, N, 1), 0);
    Int("  ... not without the SM engine", MSBDMedusaNeedsAppCheck(0, N, 0), 0);
    Int("  ... not for MilkyWay4 / Zetsu (every app anyway)", MSBDMedusaNeedsAppCheck(0, ZE, 1) + MSBDMedusaNeedsAppCheck(0, MW, 1), 0);
    // 264c F1: UIRequiresFullScreen the only reason for SpringBoard's NO (requiresFull, orientations, iPad, launch screen) -- the Info.plists read on the M2
    Int("F1: Settings (UIRequiresFullScreen, all four orientations, UIDeviceFamily 1 2, LaunchImage storyboard): only the flag", MSBDMedusaFlagIsOnlyReason(1, ALL, 1, 1, 0), 1);
    Int("F1: Photo Booth (the flag, all four, UIDeviceFamily 2, LaunchPhoto storyboard): only the flag", MSBDMedusaFlagIsOnlyReason(1, P | LL | LR | PU, 1, 1, 0), 1);
    Int("F1: the iTunes Store (the flag, all four, iPhone + iPad, LaunchScreen): only the flag", MSBDMedusaFlagIsOnlyReason(1, ALL, 1, 1, 0), 1);
    Int("F1: a landscape-only app with the flag (TrollPad's NO on the other iPads): kept", MSBDMedusaFlagIsOnlyReason(1, LL | LR, 1, 1, 0), 0);
    Int("F1: a landscape-only app WITHOUT the flag, status bar shown (DMAppNeedsFullScreen lets it through): kept", MSBDMedusaFlagIsOnlyReason(0, LL | LR, 1, 1, 0), 0);
    Int("F1: a portrait-only app with the flag: kept", MSBDMedusaFlagIsOnlyReason(1, P | PU, 1, 1, 0), 0);
    Int("F1: portrait only, one orientation: kept", MSBDMedusaFlagIsOnlyReason(1, P, 1, 1, 0), 0);
    Int("F1: three orientations (no upside down): kept", MSBDMedusaFlagIsOnlyReason(1, P | LL | LR, 1, 1, 0), 0);
    Int("F1: no orientation key (0): kept", MSBDMedusaFlagIsOnlyReason(1, 0, 1, 1, 0), 0);
    Int("F1: an iPhone-only app (UIDeviceFamily 1): kept", MSBDMedusaFlagIsOnlyReason(1, ALL, 0, 1, 0), 0);
    Int("F1: a launch-image app (no launch storyboard / screen): kept", MSBDMedusaFlagIsOnlyReason(1, ALL, 1, 0, 0), 0);
    Int("F1: no UIRequiresFullScreen (SpringBoard's NO has another reason we cannot see): kept", MSBDMedusaFlagIsOnlyReason(0, ALL, 1, 1, 0), 0);
    Int("F1: a hidden app (SBAppTags hidden: a view service, Setup, the Apple TV remote service) with only the flag: kept", MSBDMedusaFlagIsOnlyReason(1, ALL, 1, 1, 1), 0);
    Int("F1: the unused bit 0 does not count as an orientation", MSBDMedusaFlagIsOnlyReason(1, 1 | P | PU | LR, 1, 1, 0), 0);
    Int("F1 + rule: a landscape-only app on the SM engine keeps NO", MSBDMedusaAnswer(0, N, 1, MSBDMedusaFlagIsOnlyReason(1, LL | LR, 1, 1, 0)), 0);
    Int("F1 + rule: an iPhone-only app on the SM engine keeps NO", MSBDMedusaAnswer(0, N, 1, MSBDMedusaFlagIsOnlyReason(1, ALL, 0, 1, 0)), 0);
    Int("F1 + rule: Settings on the SM engine becomes resizable", MSBDMedusaAnswer(0, N, 1, MSBDMedusaFlagIsOnlyReason(1, ALL, 1, 1, 0)), 1);
    // every combination: the answer is never NO where SpringBoard said YES; outside MilkyWay4 / Zetsu a NO becomes YES only on the SM engine
    // and only when UIRequiresFullScreen is the only reason
    int bad = 0, turned = 0;
    for (int o = 0; o < 2; o++) for (int e = 0; e < 4; e++) for (int s = 0; s < 2; s++)
    for (int rf = 0; rf < 2; rf++) for (int m = 0; m < 32; m++) for (int ip = 0; ip < 2; ip++) for (int ls = 0; ls < 2; ls++) for (int fso = 0; fso < 2; fso++) for (int hd = 0; hd < 2; hd++) {
        int can = MSBDMedusaFlagIsOnlyReason(rf, m, ip, ls, hd) && !fso;
        int a = MSBDMedusaAnswer(o, e, s, can);
        if (o && !a) bad++;
        if (!o && a && e != MW && e != ZE) { if (e == N) turned++; if (!(s && rf && (m & ALL) == ALL && ip && ls && !fso && !hd)) bad++; }
    }
    Int("all 16384 combinations: SpringBoard's YES kept; a NO turned only on the SM engine with the flag as its only reason, not hidden, not full screen only", bad, 0);
    Int("  ... and that case is turned (no other engine, SM engine: the four orientations with the unused bit 0 clear or set = 2)", turned, 2);
    printf("%s  test-medusa: %d/%d\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
