// test-displayturn.c -- Mac test of statusbar/DisplayTurn.h (1.7.7 items 2 and 3, the code review's tests): a window's scene frame turned into the
// display's space for its app and back (iPadOS 15, Aerial, landscape scenes), and the turn a still of the display needs on each panel and
// interface orientation -- both against iOS's fixed coordinate space (the display's point under a screen point, ToFixed below). Displays as on the
// iPads: the M1 (834 x 1194 points; its panel drawn landscape, interface orientation 3 up), the iPad 2 (768 x 1024; panel drawn portrait), the 17.5
// (1024 x 1366). Frames seen on the M1: Settings' and Maps' windows (1 Nov), a Bottom Half window (8fa2b25), the S1 double turn. Run by
// test-displayturn.sh.
// 1.8.9.4: the two forms a window engine's frame comes in (DisplayTurn.h "the terms a window engine's frame comes in"): the frames of a
// device's own log for windows opened over the Home Screen and over a full-screen app (iPadOS 15.6.1, 1 Dec 2026), then every window, display and landscape side with
// the engine's two forms built from first principles (UIKit's conversion to a key window in the interface's or in the display's space, then
// the engine's turn of the size). AsBuilt is the frame the app gets; built against a header from before 1.8.9.4 (no MSBD_WINDOW_FRAME_TERMS)
// it is the old path, and the rows of the windows opened over a full-screen app fail with the log's own numbers.
// The engine's first frame comes in two sizes as well: the window's app area (an app that starts), or the whole window at the engine's opening
// scale (an app that already runs: 97 % of the window, the same log); both are in every sweep, up to a window as wide as the screen.
#include <stdio.h>
#include <math.h>
#include "../statusbar/DisplayTurn.h"
static int fails = 0, checks = 0;
static int near(double a, double b) { return fabs(a - b) < 0.01; }
static int sameRect(CGRect a, CGRect b) { return near(a.origin.x, b.origin.x) && near(a.origin.y, b.origin.y) && near(a.size.width, b.size.width) && near(a.size.height, b.size.height); }
static void Check(const char *what, int ok) { checks++; if (ok) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s\n", what); } }
static void Frame(const char *what, CGRect got, CGRect want) {
    checks++;
    if (sameRect(got, want)) printf("PASS  %s\n", what);
    else { fails++; printf("FAIL  %s (got {%.2f, %.2f, %.2f, %.2f}, want {%.2f, %.2f, %.2f, %.2f})\n", what, got.origin.x, got.origin.y, got.size.width, got.size.height, want.origin.x, want.origin.y, want.size.width, want.size.height); }
}
// iOS's fixed coordinate space: the display's point (portrait, w x h) under the screen point s of a screen in interface orientation o, and back.
static CGPoint ToFixed(CGPoint s, long o, double w, double h) {
    if (o == 2) return CGPointMake(w - s.x, h - s.y);
    if (o == 3) return CGPointMake(w - s.y, s.x);
    if (o == 4) return CGPointMake(s.y, h - s.x);
    return s;
}
static CGPoint FromFixed(CGPoint p, long o, double w, double h) {
    if (o == 2) return CGPointMake(w - p.x, h - p.y);
    if (o == 3) return CGPointMake(p.y, w - p.x);
    if (o == 4) return CGPointMake(h - p.y, p.x);
    return p;
}
static const struct { const char *name; double w, h; } kDisplays[3] = { { "M1", 834, 1194 }, { "iPad 2", 768, 1024 }, { "17.5", 1024, 1366 } };
// The frame a window's app gets for a frame the engine sent (f; o: the scene's orientation; window: the window's own size on the screen), as
// StatusBar.x's scene hooks do it: put in the screen's terms where it comes in when it is in the display's, turned for the app once at the end.
#ifdef MSBD_WINDOW_FRAME_TERMS
static CGRect AsBuilt(CGRect f, long o, double w, double h, CGSize window) {
    if (MSBDWindowFrameInDisplayTerms(f, o, window)) f = MSBDWindowFrameFromDisplayTerms(f, o, w, h);
    return MSBDFrameForApp(f, o, w, h);
}
#else   // (a header from before 1.8.9.4: every frame turned as it came)
static CGRect AsBuilt(CGRect f, long o, double w, double h, CGSize window) { (void)window; return MSBDFrameForApp(f, o, w, h); }
#endif

int main(void) {
    char what[256];
    // ---- a window's frame for its app: the frames seen on the M1 (landscape 3) ----
    Frame("M1, Bottom Half: {{0, 422}, {339.8, 1194}} on the screen is {{72.2, 0}, {339.8, 1194}} in the display's space (8fa2b25)",
          MSBDFrameForApp(CGRectMake(0, 422, 339.8, 1194), 3, 834, 1194), CGRectMake(72.2, 0, 339.8, 1194));
    Frame("M1, Settings' window {{131, 66}, {643, 931}} is {{125, 131}, {643, 931}} (the log, 1 Nov)", MSBDFrameForApp(CGRectMake(131, 66, 643, 931), 3, 834, 1194), CGRectMake(125, 131, 643, 931));
    Frame("M1, Maps' window {{181, 110}, {643, 931}} is {{81, 181}, {643, 931}}", MSBDFrameForApp(CGRectMake(181, 110, 643, 931), 3, 834, 1194), CGRectMake(81, 181, 643, 931));
    Frame("  ... and back on the screen", MSBDFrameOnScreen(CGRectMake(81, 181, 643, 931), 3, 834, 1194), CGRectMake(181, 110, 643, 931));
    CGRect moved = CGRectMake(191, 110, 643, 931), once = MSBDFrameForApp(moved, 3, 834, 1194), twice = MSBDFrameForApp(once, 3, 834, 1194);
    Frame("the S1 frame: {{191, 110}, {643, 931}} turned once is {{81, 191}}", once, CGRectMake(81, 191, 643, 931));
    Frame("  ... turned twice {{0, 81}} -- what Maps' scene got through the pass-on in 1.7.7's v177 (w - x - W, w - y - W)", twice, CGRectMake(0, 81, 643, 931));
    Check("  ... which is not the frame turned once (the pass-on's check sees it is not as sent: S1's loop)", !sameRect(once, twice));
    Frame("landscape 4 (the M1 turned round): {{181, 110}, {643, 931}} is {{110, 82}, {643, 931}}", MSBDFrameForApp(CGRectMake(181, 110, 643, 931), 4, 834, 1194), CGRectMake(110, 82, 643, 931));
    Frame("portrait (1) and upside down (2): as it is (not turned: landscape scenes only)", MSBDFrameForApp(CGRectMake(5, 6, 300, 400), 2, 834, 1194), CGRectMake(5, 6, 300, 400));

    // ---- for every display and orientation: back on the screen is the inverse, and a landscape window's corners are iOS's fixed space's ----
    for (int k = 0; k < 3; k++) {
        double w = kDisplays[k].w, h = kDisplays[k].h;
        for (long o = 1; o <= 4; o++) {
            int inverse = 1, corners = 1, n = 0;
            for (double x = -40; x <= h; x += 97) for (double y = -30; y <= h; y += 89) for (double fw = 60; fw <= 900; fw += 211) for (double fh = 80; fh <= 1200; fh += 263) {
                CGRect f = CGRectMake(x, y, fw, fh); n++;
                if (!sameRect(MSBDFrameOnScreen(MSBDFrameForApp(f, o, w, h), o, w, h), f) || !sameRect(MSBDFrameForApp(MSBDFrameOnScreen(f, o, w, h), o, w, h), f)) inverse = 0;
                if (o == 3 || o == 4) {   // (the window on the screen: the frame's size turned back; its corners in the display's space span the frame for the app)
                    CGRect s = CGRectMake(x, y, fh, fw), d = MSBDFrameForApp(f, o, w, h);
                    double minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
                    CGPoint c[4] = { s.origin, CGPointMake(CGRectGetMaxX(s), s.origin.y), CGPointMake(s.origin.x, CGRectGetMaxY(s)), CGPointMake(CGRectGetMaxX(s), CGRectGetMaxY(s)) };
                    for (int i = 0; i < 4; i++) { CGPoint p = ToFixed(c[i], o, w, h); minX = fmin(minX, p.x); minY = fmin(minY, p.y); maxX = fmax(maxX, p.x); maxY = fmax(maxY, p.y); }
                    if (!sameRect(CGRectMake(minX, minY, maxX - minX, maxY - minY), d)) corners = 0;
                }
            }
            snprintf(what, sizeof what, "%s, orientation %ld: back on the screen undoes the turn, both ways (%d frames)", kDisplays[k].name, o, n);
            Check(what, inverse);
            if (o == 3 || o == 4) { snprintf(what, sizeof what, "%s, orientation %ld: the window's corners on the screen are the frame for the app in iOS's fixed space", kDisplays[k].name, o); Check(what, corners); }
        }
    }

    // ---- the still: the picture turned onto the screen, for a panel drawn portrait (the iPad 2) and one drawn landscape, 3 up (the M1) ----
    struct { const char *name; double w, h, nativeW, nativeH; int landscapePanel; } panels[3] = {
        { "iPad 2 (panel portrait)", 768, 1024, 768, 1024, 0 }, { "M1 (panel landscape, 3 up)", 834, 1194, 1194, 834, 1 }, { "17.5 (panel portrait)", 1024, 1366, 1024, 1366, 0 } };
    for (int k = 0; k < 3; k++) {
        double w = panels[k].w, h = panels[k].h, nw = panels[k].nativeW, nh = panels[k].nativeH;
        for (long o = 1; o <= 4; o++) {
            double a = MSBDStillAngle(o, nw, nh);
            int quarter = MSBDStillQuarter(a);
            double sw = (o == 3 || o == 4) ? h : w, sh = (o == 3 || o == 4) ? w : h;   // (the screen's bounds in that orientation)
            double shownW = quarter ? nh : nw, shownH = quarter ? nw : nh;
            snprintf(what, sizeof what, "%s, orientation %ld: the picture, %s, has the screen's shape (%.0f x %.0f)", panels[k].name, o, quarter ? "turned a quarter" : "not a quarter turn", sw, sh);
            Check(what, near(shownW, sw) && near(shownH, sh));
            int lands = 1;   // every pixel where the display has it: the image's point (in iOS's fixed space as the panel draws it) on the screen's point of it
            for (double px = 0; px <= nw; px += nw / 4) for (double py = 0; py <= nh; py += nh / 4) {
                CGPoint fixed = panels[k].landscapePanel ? ToFixed(CGPointMake(px, py), 3, w, h) : CGPointMake(px, py);
                CGPoint want = FromFixed(fixed, o, w, h);
                double dx = px - nw / 2, dy = py - nh / 2;   // (UIKit's rotation about the picture's middle, set in the screen's middle)
                CGPoint got = CGPointMake(sw / 2 + dx * cos(a) - dy * sin(a), sh / 2 + dx * sin(a) + dy * cos(a));
                if (!near(got.x, want.x) || !near(got.y, want.y)) lands = 0;
            }
            snprintf(what, sizeof what, "%s, orientation %ld: turned %.0f degrees, every point of the picture lands on the screen's point of it", panels[k].name, o, a * 180 / M_PI);
            Check(what, lands);
        }
    }
    Check("the quarter-turn rule: a quarter either way is one, none and a half turn either way are not", MSBDStillQuarter(M_PI_2) && MSBDStillQuarter(-M_PI_2) && !MSBDStillQuarter(0) && !MSBDStillQuarter(M_PI) && !MSBDStillQuarter(-M_PI));
    Check("  ... and the M1 in its keyboard's landscape (3) needs no turn at all (its panel is drawn that way up)", near(MSBDStillAngle(3, 1194, 834), 0) && !MSBDStillQuarter(MSBDStillAngle(3, 1194, 834)));
    // ---- 1.8.9.4: the engine's frame over the Home Screen and over a full-screen app (the device's log: landscape 3, display 834 x 1194) ----
    {
        CGSize win = CGSizeMake(943, 668);   // (the window on the screen: Aerial's stage {{125, 42}, {943, 668}}, its app area 931 x 643)
        CGRect home = CGRectMake(125, 42, 643, 931), over = CGRectMake(149, 125, 931, 643), laid = CGRectMake(131, 66, 643, 931);
        Frame("over the Home Screen: the engine's {{125, 42}, {643, 931}} reaches the app as {{149, 125}, {643, 931}} (as before)", AsBuilt(home, 3, 834, 1194, win), CGRectMake(149, 125, 643, 931));
        Frame("the engine's layout pass, either way: {{131, 66}, {643, 931}} reaches the app as {{125, 131}, {643, 931}} (as before)", AsBuilt(laid, 3, 834, 1194, win), CGRectMake(125, 131, 643, 931));
        CGRect got = AsBuilt(over, 3, 834, 1194, win);
        Frame("over a full-screen app (Photos, Music, 05:22): the engine's {{149, 125}, {931, 643}} reaches the app as {{149, 125}, {643, 931}}, not {{-222, 149}, {931, 643}}", got, CGRectMake(149, 125, 643, 931));
        Check("  ... so the app's interface stays 931 x 643, the window's (a landscape scene's interface is its frame's size turned)", near(got.size.height, 931) && near(got.size.width, 643));
        Check("  ... and both forms of the same window reach the app as one frame", sameRect(got, AsBuilt(home, 3, 834, 1194, win)));
        Frame("over a full-screen app, the window placed at {{175, 86}} (Safari, 05:26): {{105, 175}, {931, 643}} reaches the app as {{105, 175}, {643, 931}}, not {{-272, 105}, {931, 643}}",
              AsBuilt(CGRectMake(105, 175, 931, 643), 3, 834, 1194, win), CGRectMake(105, 175, 643, 931));
        Frame("a taller window over the Home Screen (943 x 676, 1 Dec 19:19): {{125, 42}, {651, 931}} reaches the app as {{141, 125}, {651, 931}}", AsBuilt(CGRectMake(125, 42, 651, 931), 3, 834, 1194, CGSizeMake(943, 676)), CGRectMake(141, 125, 651, 931));
#ifdef MSBD_WINDOW_FRAME_TERMS
        Check("the form is read from the frame and the window: over a full-screen app in the display's terms, over the Home Screen and from the layout pass not",
              MSBDWindowFrameInDisplayTerms(over, 3, win) && !MSBDWindowFrameInDisplayTerms(home, 3, win) && !MSBDWindowFrameInDisplayTerms(laid, 3, win));
        Frame("  ... and in the screen's terms it is the Home Screen's form: {{125, 42}, {643, 931}}", MSBDWindowFrameFromDisplayTerms(over, 3, 834, 1194), home);
        Check("  ... which is not taken for the display's terms again (put there once)", !MSBDWindowFrameInDisplayTerms(MSBDWindowFrameFromDisplayTerms(over, 3, 834, 1194), 3, win));
        Check("a portrait scene (1, 2) has one form: never the display's terms", !MSBDWindowFrameInDisplayTerms(over, 1, win) && !MSBDWindowFrameInDisplayTerms(over, 2, win) && !MSBDWindowFrameInDisplayTerms(CGRectMake(40, 60, 643, 931), 1, CGSizeMake(655, 956)));
        Check("a frame that is not this window's size either way (a window being resized, a trimmed one, a minimized one) keeps its form",
              !MSBDWindowFrameInDisplayTerms(over, 3, CGSizeMake(700, 500)) && !MSBDWindowFrameInDisplayTerms(over, 3, CGSizeMake(1100, 700)) && !MSBDWindowFrameInDisplayTerms(over, 3, CGSizeMake(72, 72))
              && !MSBDWindowFrameInDisplayTerms(over, 3, CGSizeMake(1100, 660)) && !MSBDWindowFrameInDisplayTerms(over, 3, CGSizeMake(943, 760)));   // (wider only, taller only)
        Check("a window too near a square to tell (680 x 668) keeps its form: its shape is the same both ways",
              !MSBDWindowFrameInDisplayTerms(CGRectMake(149, 125, 668, 643), 3, CGSizeMake(680, 668)) && !MSBDWindowFrameInDisplayTerms(CGRectMake(125, 42, 643, 668), 3, CGSizeMake(680, 668)));
#endif
        // (an app that already runs, opened over a full-screen app, 21:29: the engine's first frame is the whole window at its opening scale, 97 %)
        CGRect warm = CGRectMake(134.02, 139.145, 914.71, 647.96);
        Frame("over a full-screen app, an app that already runs (Music, 21:29): the engine's {{134.02, 139.145}, {914.71, 647.96}} reaches the app as {{134.02, 139.145}, {647.96, 914.71}}",
              AsBuilt(warm, 3, 834, 1194, win), CGRectMake(134.02, 139.145, 647.96, 914.71));
        // (the same on the largest display, 1024 x 1366, with a window nearly as wide as the screen: 97 % of 1340 x 900 at its middle, the window at {{13, 62}})
        CGSize wide = CGSizeMake(1340, 900);
        CGRect wideWarm = CGRectMake(1024 - (62 + 13.5) - 873, 13 + 20.1, 1299.8, 873);   // (the display's terms: x = w - y - height, y = x; the size as on the screen)
        CGRect wideGot = AsBuilt(wideWarm, 3, 1024, 1366, wide);
        Frame("  ... a 1340 x 900 window on a 1024 x 1366 display: {{75.5, 33.1}, {1299.8, 873}} reaches the app as {{75.5, 33.1}, {873, 1299.8}}", wideGot, CGRectMake(75.5, 33.1, 873, 1299.8));
        Check("  ... so that app's interface stays 1299.8 x 873, the window's shape", near(wideGot.size.height, 1299.8) && near(wideGot.size.width, 873));
    }
    // ---- every display, landscape side and window: the engine's two forms from first principles reach the app as iOS's own frame of that window ----
    {
        static const double chrome[3][2] = { { 12, 25 }, { 12, 33 }, { 0, 24 } };   // (Aerial 5's two builds and 3.0: what the app area is smaller than the window)
        for (int k = 0; k < 3; k++) {
            double w = kDisplays[k].w, h = kDisplays[k].h;
            for (long o = 3; o <= 4; o++) {
                int same = 1, shape = 1, n = 0, told = 1, square = 1, nsq = 0;
                for (double x = 0; x <= 300; x += 75) for (double y = 24; y <= 200; y += 44) for (double W = 300; W <= h; W += 53) for (double H = 260; H <= 760; H += 47) for (int c = 0; c < 4; c++) {
                    // (c 0-2: the app area on the screen, at the window's corner as the engine's first frame has it; c 3: the whole window at the
                    // engine's opening scale, 97 %, about its middle: an app that already runs)
                    double cw = c < 3 ? W - chrome[c][0] : W * 0.97, ch = c < 3 ? H - chrome[c][1] : H * 0.97;
                    CGRect onScreen = c < 3 ? CGRectMake(x, y, cw, ch) : CGRectMake(x + (W - cw) / 2, y + (H - ch) / 2, cw, ch);
                    CGRect screenForm = CGRectMake(onScreen.origin.x, onScreen.origin.y, ch, cw);   // (key window in the interface's space: the rect as it is, its size turned by the engine)
                    double minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
                    CGPoint p4[4] = { onScreen.origin, CGPointMake(CGRectGetMaxX(onScreen), onScreen.origin.y), CGPointMake(onScreen.origin.x, CGRectGetMaxY(onScreen)), CGPointMake(CGRectGetMaxX(onScreen), CGRectGetMaxY(onScreen)) };
                    for (int i = 0; i < 4; i++) { CGPoint p = ToFixed(p4[i], o, w, h); minX = fmin(minX, p.x); minY = fmin(minY, p.y); maxX = fmax(maxX, p.x); maxY = fmax(maxY, p.y); }
                    CGRect fixed = CGRectMake(minX, minY, maxX - minX, maxY - minY);   // (iOS's own frame of that window: what UIKit's conversion to a key window in the display's space gives)
                    CGRect displayForm = CGRectMake(fixed.origin.x, fixed.origin.y, fixed.size.height, fixed.size.width);   // (... its size turned back by the engine)
                    CGSize win = CGSizeMake(W, H);
                    if (fabs(W - H) <= 40.0 + (c < 3 ? fabs(chrome[c][0] - chrome[c][1]) : 0.03 * fmax(W, H))) {   // (too near a square to tell: no form may be taken for the other with a changed shape)
                        nsq++;
                        CGRect a = AsBuilt(screenForm, o, w, h, win);
                        if (!sameRect(a, fixed)) square = 0;
                        continue;
                    }
                    n++;
                    CGRect a = AsBuilt(screenForm, o, w, h, win), b = AsBuilt(displayForm, o, w, h, win);
                    if (!sameRect(a, fixed) || !sameRect(b, fixed)) same = 0;
                    if (!near(b.size.height, cw) || !near(b.size.width, ch)) shape = 0;
#ifdef MSBD_WINDOW_FRAME_TERMS
                    if (!MSBDWindowFrameInDisplayTerms(displayForm, o, win) || MSBDWindowFrameInDisplayTerms(screenForm, o, win) || !sameRect(MSBDWindowFrameFromDisplayTerms(displayForm, o, w, h), screenForm)) told = 0;
#endif
                }
                snprintf(what, sizeof what, "%s, orientation %ld: the engine's frame made against a key window in the interface's space or in the display's reaches the app as iOS's own frame of the window (%d windows)", kDisplays[k].name, o, n);
                Check(what, same && n > 1000);
                snprintf(what, sizeof what, "%s, orientation %ld: ... the app's interface is the window's app area either way", kDisplays[k].name, o);
                Check(what, shape);
                snprintf(what, sizeof what, "%s, orientation %ld: ... each form told from the other, and the display's put in the screen's terms is the other form", kDisplays[k].name, o);
                Check(what, told);
                snprintf(what, sizeof what, "%s, orientation %ld: a near-square window's screen form is left as it is (%d windows)", kDisplays[k].name, o, nsq);
                Check(what, square && nsq > 50);
            }
        }
    }
    printf("%s: %d of %d checks pass\n", fails ? "test-displayturn FAILED" : "test-displayturn", checks - fails, checks);
    return fails ? 1 : 0;
}
