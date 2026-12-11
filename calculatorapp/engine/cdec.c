// cdec.c: decimal floating point for the Calculator (see cdec.h). Plain C99, no global state, no allocation.
#include "cdec.h"
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>

#define WP 46          // working precision of the functions (rounded to CD_FPREC at the end)
#define BUF 272        // digit buffers for exact sums and quotients

static const char *K_PI   = "3.14159265358979323846264338327950288419716939937510582097494459230781641";
static const char *K_E    = "2.71828182845904523536028747135266249775724709369995957496696762772407663";
static const char *K_LN10 = "2.30258509299404568401799145468436420760110148862877297603332790096757261";
static const char *K_LN2  = "0.693147180559945309417232121458176568075500134360255254120680009493393622";
static const char *K_HL2PI = "0.918938533204672741780329736405617639861397473637783412817151540482765696";   // ln(2 pi) / 2
// Stirling series coefficients B(2k) / (2k (2k - 1)), k = 1..20 (mpmath, 70 digits)
static const char *K_STIR[20] = {
    "0.08333333333333333333333333333333333333333333333333333333333333333333333",
    "-0.002777777777777777777777777777777777777777777777777777777777777777777778",
    "0.0007936507936507936507936507936507936507936507936507936507936507936507937",
    "-0.0005952380952380952380952380952380952380952380952380952380952380952380952",
    "0.0008417508417508417508417508417508417508417508417508417508417508417508418",
    "-0.001917526917526917526917526917526917526917526917526917526917526917526918",
    "0.00641025641025641025641025641025641025641025641025641025641025641025641",
    "-0.02955065359477124183006535947712418300653594771241830065359477124183007",
    "0.179644372368830573164938490015889396694350254721771749635526725310007",
    "-1.392432216905901116427432216905901116427432216905901116427432216905901",
    "13.40286404416839199447895100069013112491373360938578329882677708764665",
    "-156.8482846260020173063651324520889738281042628868715825237564367999151",
    "2193.103333333333333333333333333333333333333333333333333333333333333333",
    "-36108.77125372498935717326521924223073648361004682843763303533418475947",
    "691472.2688513130671083952507756734675533340716877980504231894665710016",
    "-15238221.53940741619228336495888678051865907653383934218848829854522454",
    "382900751.3914141414141414141414141414141414141414141414141414141414141",
    "-10882266035.78439108901514916552510537472943487981081966044372059409653",
    "347320283765.0022522522522522522522522522522522522522522522522522522523",
    "-12369602142269.27445425171034927132488108097864195425171034927132488108",
};

// ---------------------------------------------------------------- basics

cdec cd_zero(void) { cdec z; z.nan = 0; z.neg = 0; z.n = 0; z.inexact = 0; z.exp = 0; return z; }
cdec cd_nan(void) { cdec z = cd_zero(); z.nan = 1; return z; }

static void norm(cdec *x) {
    if (x->nan) return;
    int i = 0;
    while (i < x->n && x->d[i] == 0) i++;
    if (i) { memmove(x->d, x->d + i, x->n - i); x->n = (uint8_t)(x->n - i); }
    while (x->n && x->d[x->n - 1] == 0) { x->n--; x->exp++; }
    if (!x->n) { x->exp = 0; x->neg = 0; return; }
    int32_t top = x->exp + x->n - 1;
    if (top > CD_EMAX) { *x = cd_nan(); return; }
    if (top < -CD_EMAX) { *x = cd_zero(); x->inexact = 1; }
}

// Build a value from digits g[0..len) (most significant first) x 10^lowexp, rounded to prec digits.
// sticky: nonzero digits beyond g were dropped. halfup: round half away from zero (display), else half even.
static cdec mk(const uint8_t *g, int len, int32_t lowexp, int neg, int prec, int sticky, int inex, int halfup) {
    cdec r = cd_zero();
    int s = 0;
    while (s < len && g[s] == 0) s++;
    g += s; len -= s;
    if (len <= 0) { r.inexact = (uint8_t)(inex || sticky); return r; }
    if (prec > CD_MAXD) prec = CD_MAXD;
    if (prec < 1) prec = 1;
    int keep = len, up = 0, lost = sticky;
    if (len > prec) {
        keep = prec;
        int rd = g[prec], rest = sticky;
        for (int i = prec + 1; i < len && !rest; i++) if (g[i]) rest = 1;
        lost = rd || rest;
        up = halfup ? rd >= 5 : (rd > 5 || (rd == 5 && (rest || (g[prec - 1] & 1))));
    }
    memcpy(r.d, g, keep);
    r.n = (uint8_t)keep;
    r.exp = lowexp + (len - keep);
    if (up) {
        int i = keep - 1;
        while (i >= 0 && r.d[i] == 9) r.d[i--] = 0;
        if (i >= 0) r.d[i]++;
        else { r.d[0] = 1; r.exp += 1; }
    }
    r.neg = (uint8_t)(neg ? 1 : 0);
    r.inexact = (uint8_t)(inex || lost);
    norm(&r);
    return r;
}

static cdec rnd(const cdec *x, int prec) { if (x->nan) return *x; return mk(x->d, x->n, x->exp, x->neg, prec, 0, x->inexact, 0); }

cdec cd_u64(uint64_t v) {
    uint8_t g[24]; int n = 0;
    uint8_t t[24];
    if (!v) return cd_zero();
    while (v) { t[n++] = (uint8_t)(v % 10); v /= 10; }
    for (int i = 0; i < n; i++) g[i] = t[n - 1 - i];
    return mk(g, n, 0, 0, CD_MAXD, 0, 0, 0);
}
cdec cd_int(int64_t v) {
    uint64_t m = v < 0 ? (uint64_t)0 - (uint64_t)v : (uint64_t)v;
    cdec r = cd_u64(m);
    if (v < 0) r.neg = 1;
    return r;
}

static int parse_p(const char *s, cdec *out, int prec) {
    while (*s == ' ') s++;
    int neg = 0;
    if (*s == '+' || *s == '-') { neg = *s == '-'; s++; }
    uint8_t g[BUF]; int len = 0, sawd = 0, frac = 0, dot = 0, sticky = 0;
    long dropped = 0;
    while (*s) {
        if (*s >= '0' && *s <= '9') {
            sawd = 1;
            if (len == 0 && *s == '0') { if (dot) frac++; s++; continue; }
            if (len < BUF - 2) { g[len++] = (uint8_t)(*s - '0'); if (dot) frac++; }
            else { if (*s != '0') sticky = 1; if (!dot) dropped++; }
            s++;
        } else if (*s == '.' && !dot) { dot = 1; s++; }
        else break;
    }
    if (!sawd) return 0;
    long e = 0;
    if (*s == 'e' || *s == 'E') {
        s++;
        int en = 0;
        if (*s == '+' || *s == '-') { en = *s == '-'; s++; }
        if (!(*s >= '0' && *s <= '9')) return 0;
        while (*s >= '0' && *s <= '9') { if (e < 1000000) e = e * 10 + (*s - '0'); s++; }
        if (en) e = -e;
    }
    while (*s == ' ') s++;
    if (*s) return 0;
    long ex = e - frac + dropped;
    if (!len) { *out = cd_zero(); out->neg = (uint8_t)neg; return 1; }
    if (ex + len - 1 > CD_EMAX) { *out = cd_nan(); return 1; }
    if (ex + len - 1 < -CD_EMAX) { *out = cd_zero(); out->inexact = 1; return 1; }
    *out = mk(g, len, (int32_t)ex, neg, prec, sticky, 0, 0);
    return 1;
}
int cd_parse(const char *s, cdec *out) { return parse_p(s, out, CD_PREC); }

static cdec K(const char *s, int prec) { cdec x; parse_p(s, &x, prec); x.inexact = 1; return x; }
static cdec I(int64_t v) { return cd_int(v); }

int cd_isint(const cdec *x) { return !x->nan && (x->n == 0 || x->exp >= 0); }
int cd_sciexp(const cdec *x) { return x->n ? x->exp + x->n - 1 : 0; }

int cd_cmpabs(const cdec *a, const cdec *b) {
    if (!a->n || !b->n) return (a->n != 0) - (b->n != 0);
    int32_t ta = a->exp + a->n, tb = b->exp + b->n;
    if (ta != tb) return ta > tb ? 1 : -1;
    int m = a->n < b->n ? a->n : b->n;
    for (int i = 0; i < m; i++) if (a->d[i] != b->d[i]) return a->d[i] > b->d[i] ? 1 : -1;
    return (a->n > b->n) - (a->n < b->n);
}
int cd_cmp(const cdec *a, const cdec *b) {
    if (a->nan || b->nan) return 0;
    int sa = a->n ? (a->neg ? -1 : 1) : 0, sb = b->n ? (b->neg ? -1 : 1) : 0;
    if (sa != sb) return sa > sb ? 1 : -1;
    if (!sa) return 0;
    int c = cd_cmpabs(a, b);
    return sa > 0 ? c : -c;
}

double cd_to_double(const cdec *x) {
    if (x->nan) return NAN;
    if (!x->n) return 0.0;
    char b[64]; int k = 0;
    if (x->neg) b[k++] = '-';
    b[k++] = '0'; b[k++] = '.';
    int m = x->n < 20 ? x->n : 20;
    for (int i = 0; i < m; i++) b[k++] = (char)('0' + x->d[i]);
    snprintf(b + k, sizeof b - k, "e%d", x->exp + x->n);
    return strtod(b, NULL);
}

static cdec from_double(double v) {
    char b[40]; snprintf(b, sizeof b, "%.17g", v);
    cdec r; if (!parse_p(b, &r, 20)) r = cd_zero();
    return r;
}

cdec cd_trunc(cdec x) {
    if (x.nan || !x.n || x.exp >= 0) return x;
    int keep = x.n + x.exp;
    if (keep <= 0) { int ix = x.inexact; x = cd_zero(); x.inexact = (uint8_t)ix; return x; }
    x.n = (uint8_t)keep; x.exp = 0;
    norm(&x);
    return x;
}
static cdec round_int(cdec x) {   // nearest integer, half away from zero
    if (x.nan || !x.n || x.exp >= 0) return x;
    int keep = x.n + x.exp;
    if (keep < 0) return cd_zero();
    if (keep == 0) { if (x.d[0] >= 5) { cdec r = I(1); r.neg = x.neg; return r; } return cd_zero(); }
    return mk(x.d, x.n, x.exp, x.neg, keep, 0, x.inexact, 1);
}

int cd_to_i64(const cdec *x, int64_t *out) {
    if (x->nan) return 0;
    cdec t = cd_trunc(*x);
    if (!t.n) { *out = 0; return 1; }
    if (t.exp + t.n > 19) return 0;
    uint64_t v = 0;
    for (int i = 0; i < t.n; i++) v = v * 10 + t.d[i];
    for (int i = 0; i < t.exp; i++) v *= 10;
    if (!t.neg && v > (uint64_t)INT64_MAX) return 0;
    if (t.neg && v > (uint64_t)INT64_MAX + 1) return 0;
    *out = t.neg ? (int64_t)(0 - v) : (int64_t)v;
    return 1;
}
uint64_t cd_to_u64_wrap(const cdec *x) {
    if (x->nan) return 0;
    cdec t = cd_trunc(*x);
    uint64_t v = 0;
    for (int i = 0; i < t.n; i++) v = v * 10 + t.d[i];
    for (int i = 0; i < t.exp && i < 70; i++) v *= 10;
    return t.neg ? (uint64_t)0 - v : v;
}
int cd_mod_small(const cdec *x, int m) {
    if (m <= 1 || x->nan) return 0;
    cdec t = cd_trunc(*x);
    long v = 0;
    for (int i = 0; i < t.n; i++) v = (v * 10 + t.d[i]) % m;
    for (int i = 0; i < t.exp && v; i++) v = (v * 10) % m;
    if (t.neg && v) v = m - v;
    return (int)v;
}

cdec cd_neg(cdec x) { if (!x.nan) x.neg ^= 1; return x; }
cdec cd_abs(cdec x) { x.neg = 0; return x; }

// ---------------------------------------------------------------- + - x /

static cdec addp(const cdec *a, const cdec *b, int flip, int prec) {
    if (a->nan || b->nan) return cd_nan();
    int bneg = b->neg ^ flip;
    int inex = a->inexact | b->inexact;
    if (!b->n) { if (!a->n) { cdec z = cd_zero(); z.inexact = (uint8_t)inex; return z; } return mk(a->d, a->n, a->exp, a->neg, prec, 0, inex, 0); }
    if (!a->n) return mk(b->d, b->n, b->exp, bneg, prec, 0, inex, 0);
    int32_t ta = a->exp + a->n, tb = b->exp + b->n;
    int32_t lo = a->exp < b->exp ? a->exp : b->exp, hi = ta > tb ? ta : tb;
    if (hi - lo > BUF - 8) {   // the smaller operand lies far below the other's last digit: it only nudges the rounding
        if (ta >= tb) return mk(a->d, a->n, a->exp, a->neg, prec, 0, 1, 0);
        return mk(b->d, b->n, b->exp, bneg, prec, 0, 1, 0);
    }
    int L = hi - lo + 1;
    uint8_t A[BUF], B[BUF], R[BUF], g[BUF];
    memset(A, 0, L); memset(B, 0, L);
    for (int i = 0; i < a->n; i++) A[a->exp - lo + (a->n - 1 - i)] = a->d[i];
    for (int i = 0; i < b->n; i++) B[b->exp - lo + (b->n - 1 - i)] = b->d[i];
    int rneg;
    if (a->neg == bneg) {
        int c = 0;
        for (int i = 0; i < L; i++) { int s = A[i] + B[i] + c; R[i] = (uint8_t)(s % 10); c = s / 10; }
        rneg = a->neg;
    } else {
        int cmp = 0;
        for (int i = L - 1; i >= 0 && !cmp; i--) cmp = (A[i] > B[i]) - (A[i] < B[i]);
        if (!cmp) { cdec z = cd_zero(); z.inexact = (uint8_t)inex; return z; }
        const uint8_t *X = cmp > 0 ? A : B, *Y = cmp > 0 ? B : A;
        int bw = 0;
        for (int i = 0; i < L; i++) { int s = X[i] - Y[i] - bw; if (s < 0) { s += 10; bw = 1; } else bw = 0; R[i] = (uint8_t)s; }
        rneg = cmp > 0 ? a->neg : bneg;
    }
    for (int i = 0; i < L; i++) g[i] = R[L - 1 - i];
    return mk(g, L, lo, rneg, prec, 0, inex, 0);
}

static cdec mulp(const cdec *a, const cdec *b, int prec) {
    if (a->nan || b->nan) return cd_nan();
    if (!a->n || !b->n) return cd_zero();
    int L = a->n + b->n;
    uint32_t acc[2 * CD_MAXD + 2];
    uint8_t g[2 * CD_MAXD + 2];
    memset(acc, 0, sizeof(uint32_t) * L);
    for (int i = 0; i < a->n; i++) {
        uint32_t ai = a->d[i];
        if (!ai) continue;
        for (int j = 0; j < b->n; j++) acc[i + j + 1] += ai * b->d[j];
    }
    uint32_t c = 0;
    for (int k = L - 1; k >= 0; k--) { uint32_t s = acc[k] + c; g[k] = (uint8_t)(s % 10); c = s / 10; }
    return mk(g, L, a->exp + b->exp, a->neg ^ b->neg, prec, 0, a->inexact | b->inexact, 0);
}

static cdec divp(const cdec *a, const cdec *b, int prec) {
    if (a->nan || b->nan || !b->n) return cd_nan();
    if (!a->n) { cdec z = cd_zero(); z.inexact = a->inexact; return z; }
    int na = a->n, nb = b->n;
    int k = prec + 3 - (na - nb);
    if (k < 0) k = 0;
    int total = na + k;
    uint8_t rem[CD_MAXD + 2], q[BUF];
    memset(rem, 0, nb + 1);
    for (int pos = 0; pos < total; pos++) {
        memmove(rem, rem + 1, nb);
        rem[nb] = pos < na ? a->d[pos] : 0;
        int qd = 0;
        for (;;) {
            int ge = 1;
            if (!rem[0]) for (int i = 0; i < nb; i++) if (rem[i + 1] != b->d[i]) { ge = rem[i + 1] > b->d[i]; break; }
            if (!ge) break;
            int bw = 0;
            for (int i = nb; i >= 1; i--) { int s = rem[i] - b->d[i - 1] - bw; if (s < 0) { s += 10; bw = 1; } else bw = 0; rem[i] = (uint8_t)s; }
            rem[0] = (uint8_t)(rem[0] - bw);
            qd++;
        }
        q[pos] = (uint8_t)qd;
    }
    int sticky = 0;
    for (int i = 0; i <= nb; i++) if (rem[i]) { sticky = 1; break; }
    return mk(q, total, a->exp - k - b->exp, a->neg ^ b->neg, prec, sticky, a->inexact | b->inexact, 0);
}

static cdec addc(cdec a, cdec b, int flip) {
    cdec r = addp(&a, &b, flip, CD_PREC);
    if (!r.nan && r.n && a.n && b.n && (a.inexact || b.inexact)) {
        int32_t ta = a.exp + a.n, tb = b.exp + b.n, top = ta > tb ? ta : tb;
        if (top - (r.exp + r.n) > 31) { r = cd_zero(); r.inexact = 1; }   // only rounding noise is left
    }
    return r;
}
cdec cd_add(cdec a, cdec b) { return addc(a, b, 0); }
cdec cd_sub(cdec a, cdec b) { return addc(a, b, 1); }
cdec cd_mul(cdec a, cdec b) { return mulp(&a, &b, CD_PREC); }
cdec cd_div(cdec a, cdec b) { return divp(&a, &b, CD_PREC); }
cdec cd_round_digits(cdec x, int digits) { if (x.nan) return x; return mk(x.d, x.n, x.exp, x.neg, digits, 0, x.inexact, 1); }

// exact results keep CD_PREC digits, inexact ones CD_FPREC
static cdec fin(cdec r) { if (r.nan) return r; return rnd(&r, r.inexact ? CD_FPREC : CD_PREC); }

// ---------------------------------------------------------------- exp, ln, powers, roots

static cdec exp_p(cdec x, int p) {
    if (x.nan) return x;
    if (!x.n) return I(1);
    cdec lim = I(23030);
    if (cd_cmpabs(&x, &lim) > 0) { if (x.neg) { cdec z = cd_zero(); z.inexact = 1; return z; } return cd_nan(); }
    cdec ln10 = K(K_LN10, CD_MAXD);
    cdec m = round_int(divp(&x, &ln10, 24));
    int64_t mi = 0;
    cd_to_i64(&m, &mi);
    cdec t = mulp(&m, &ln10, CD_MAXD);
    cdec r = addp(&x, &t, 1, p + 8);                  // |r| <= ln(10) / 2
    cdec inv256; parse_p("0.00390625", &inv256, 10);
    cdec q = mulp(&r, &inv256, CD_MAXD);              // r / 2^8, exact
    cdec sum = I(1), term = I(1);
    for (int k = 1; k < 300; k++) {
        term = mulp(&term, &q, p + 6);
        cdec kk = I(k);
        term = divp(&term, &kk, p + 6);
        if (!term.n) break;
        sum = addp(&sum, &term, 0, p + 6);
        if (term.exp + term.n < -(p + 6)) break;
    }
    for (int i = 0; i < 8; i++) sum = mulp(&sum, &sum, p + 6);
    if (sum.nan || !sum.n) return sum;
    return mk(sum.d, sum.n, sum.exp + (int32_t)mi, 0, p, 0, 1, 0);
}

static cdec log1p_p(cdec u, int p);

static cdec ln_p(cdec x, int p) {
    if (x.nan || x.neg || !x.n) return cd_nan();
    cdec one = I(1);
    if (cd_cmp(&x, &one) == 0) return cd_zero();
    cdec u = addp(&x, &one, 1, CD_MAXD);
    cdec small; parse_p("0.01", &small, 4);
    if (cd_cmpabs(&u, &small) < 0) return log1p_p(u, p);
    int s = cd_sciexp(&x);
    cdec c = x; c.exp -= s;                            // c in [1, 10)
    cdec y = from_double(log(cd_to_double(&c)));
    cdec two = I(2);
    for (int it = 0; it < 2; it++) {                   // Halley: y += 2 (c - e^y) / (c + e^y)
        cdec ey = exp_p(y, p + 4);
        cdec num = addp(&c, &ey, 1, p + 4), den = addp(&c, &ey, 0, p + 4);
        cdec dd = divp(&num, &den, p + 4);
        dd = mulp(&dd, &two, p + 4);
        y = addp(&y, &dd, 0, p + 4);
    }
    if (s) {
        cdec sc = I(s), ln10 = K(K_LN10, CD_MAXD);
        cdec t = mulp(&sc, &ln10, CD_MAXD);
        y = addp(&y, &t, 0, p + 4);
    }
    y = rnd(&y, p);
    y.inexact = 1;
    return y;
}

static cdec log1p_p(cdec u, int p) {   // ln(1 + u)
    if (u.nan) return u;
    if (!u.n) return cd_zero();
    cdec half; parse_p("0.5", &half, 2);
    if (cd_cmpabs(&u, &half) >= 0) { cdec one = I(1); cdec x = addp(&one, &u, 0, CD_MAXD); return ln_p(x, p); }
    cdec two = I(2);
    cdec den = addp(&two, &u, 0, p + 4);
    cdec z = divp(&u, &den, p + 4);                    // ln(1+u) = 2 atanh(u / (2 + u))
    cdec z2 = mulp(&z, &z, p + 4);
    cdec sum = z, term = z;
    for (int k = 3; k < 4000; k += 2) {
        term = mulp(&term, &z2, p + 4);
        cdec kk = I(k);
        cdec t = divp(&term, &kk, p + 4);
        if (!t.n) break;
        sum = addp(&sum, &t, 0, p + 4);
        if (t.exp + t.n < sum.exp + sum.n - (p + 4)) break;
    }
    sum = mulp(&sum, &two, p);
    sum.inexact = 1;
    return sum;
}

static cdec sqrt_p(cdec x, int p) {
    if (x.nan) return x;
    if (!x.n) return cd_zero();
    if (x.neg) return cd_nan();
    int s = cd_sciexp(&x);
    int h = s >= 0 ? s / 2 : -((-s + 1) / 2);
    cdec c = x; c.exp -= 2 * h;                        // c in [1, 100)
    cdec y = from_double(sqrt(cd_to_double(&c)));
    cdec half; parse_p("0.5", &half, 2);
    for (int i = 0; i < 4; i++) {
        cdec q = divp(&c, &y, p + 4);
        y = addp(&y, &q, 0, p + 4);
        y = mulp(&y, &half, p + 4);
    }
    y.exp += h;
    y = rnd(&y, p);
    y.inexact = 1;
    return y;
}

static cdec cbrt_p(cdec x, int p) {
    if (x.nan) return x;
    if (!x.n) return cd_zero();
    int neg = x.neg; x.neg = 0;
    int s = cd_sciexp(&x);
    int h = s >= 0 ? s / 3 : -((-s + 2) / 3);
    cdec c = x; c.exp -= 3 * h;                        // c in [1, 1000)
    cdec y = from_double(cbrt(cd_to_double(&c)));
    cdec three = I(3), two = I(2);
    for (int i = 0; i < 4; i++) {                      // y = (2y + c / y^2) / 3
        cdec y2 = mulp(&y, &y, p + 4);
        cdec q = divp(&c, &y2, p + 4);
        cdec t = mulp(&y, &two, p + 4);
        t = addp(&t, &q, 0, p + 4);
        y = divp(&t, &three, p + 4);
    }
    y.exp += h;
    y = rnd(&y, p);
    y.inexact = 1;
    y.neg = (uint8_t)neg;
    return y;
}

static cdec powint_p(cdec x, int64_t n, int p) {
    cdec one = I(1);
    if (n == 0) return one;
    uint64_t e = n < 0 ? (uint64_t)0 - (uint64_t)n : (uint64_t)n;
    cdec b = n < 0 ? divp(&one, &x, p) : x;
    cdec r = one;
    while (e) {
        if (e & 1) { r = mulp(&r, &b, p); if (r.nan || !r.n) return r; }
        e >>= 1;
        if (e) { b = mulp(&b, &b, p); if (b.nan) return b; }
    }
    return r;
}

// x^y, rounded to p digits (exact integer powers stay exact when they fit in CD_MAXD digits)
static cdec pow_p(cdec x, cdec y, int p) {
    if (x.nan || y.nan) return cd_nan();
    if (!y.n) return I(1);
    if (!x.n) { if (y.neg) return cd_nan(); return cd_zero(); }
    if (cd_isint(&y)) {
        int64_t n;
        if (cd_to_i64(&y, &n) && n >= -(1 << 20) && n <= (1 << 20)) return powint_p(x, n, CD_MAXD);
        int odd = y.exp == 0 && (y.d[y.n - 1] & 1);
        cdec ax = cd_abs(x);
        cdec l = ln_p(ax, p + 8);
        cdec t = mulp(&l, &y, p + 8);
        cdec r = exp_p(t, p);
        if (x.neg && odd && !r.nan) r.neg = 1;
        return r;
    }
    if (x.neg) return cd_nan();
    cdec l = ln_p(x, p + 8);
    cdec t = mulp(&l, &y, p + 8);
    return exp_p(t, p);
}

cdec cd_pi(void) { return K(K_PI, CD_FPREC); }
cdec cd_e(void) { return K(K_E, CD_FPREC); }
cdec cd_exp(cdec x) { return fin(exp_p(x, WP)); }
cdec cd_ln(cdec x) { return fin(ln_p(x, WP)); }

static int exact_eq(cdec a, const cdec *b) { a.inexact = 0; cdec bb = *b; bb.inexact = 0; return cd_cmp(&a, &bb) == 0 && a.neg == bb.neg; }

// If r rounds to an integer m and base^m is exactly x, return m as an exact value.
static cdec snap_log(cdec r, const cdec *x, const cdec *base) {
    if (r.nan) return r;
    cdec f = fin(r);
    cdec m = round_int(f);
    cdec diff = addp(&f, &m, 1, CD_MAXD);
    if (diff.n && diff.exp + diff.n > -(CD_FPREC - 4)) return f;
    int64_t mi;
    if (!cd_to_i64(&m, &mi) || mi < -40000 || mi > 40000) return f;
    cdec b = *base; b.inexact = 0;
    cdec pw = powint_p(b, mi, CD_MAXD);
    if (!pw.nan && !pw.inexact && exact_eq(pw, x)) { m.inexact = 0; return m; }
    return f;
}

cdec cd_log10(cdec x) {
    if (x.nan || x.neg || !x.n) return cd_nan();
    if (x.n == 1 && x.d[0] == 1) return I(x.exp);
    cdec ln10 = K(K_LN10, CD_MAXD);
    cdec l = ln_p(x, WP + 4);
    return fin(divp(&l, &ln10, WP));
}
cdec cd_log2(cdec x) {
    if (x.nan || x.neg || !x.n) return cd_nan();
    cdec ln2 = K(K_LN2, CD_MAXD);
    cdec l = ln_p(x, WP + 4);
    cdec two = I(2);
    return snap_log(divp(&l, &ln2, WP), &x, &two);
}
cdec cd_logb(cdec x, cdec b) {
    if (x.nan || b.nan || x.neg || !x.n || b.neg || !b.n) return cd_nan();
    cdec one = I(1);
    if (cd_cmp(&b, &one) == 0) return cd_nan();
    cdec lx = ln_p(x, WP + 4), lb = ln_p(b, WP + 4);
    return snap_log(divp(&lx, &lb, WP), &x, &b);
}
cdec cd_pow(cdec x, cdec y) { return fin(pow_p(x, y, WP)); }
cdec cd_pow10(cdec x) {
    if (x.nan) return x;
    if (cd_isint(&x)) {
        int64_t n;
        if (!cd_to_i64(&x, &n) || n > CD_EMAX) return x.neg ? cd_zero() : cd_nan();
        if (n < -CD_EMAX) { cdec z = cd_zero(); z.inexact = 1; return z; }
        cdec r = I(1); r.exp = (int32_t)n; return r;
    }
    return fin(pow_p(I(10), x, WP));
}

cdec cd_sqrt(cdec x) {
    if (x.nan || (x.neg && x.n)) return cd_nan();
    cdec r = fin(sqrt_p(x, WP));
    cdec e = r; e.inexact = 0;
    cdec sq = mulp(&e, &e, CD_MAXD);
    if (!sq.inexact && exact_eq(sq, &x)) r.inexact = 0;
    return r;
}
cdec cd_cbrt(cdec x) {
    if (x.nan) return x;
    cdec r = fin(cbrt_p(x, WP));
    cdec e = r; e.inexact = 0;
    cdec c = mulp(&e, &e, CD_MAXD); c = mulp(&c, &e, CD_MAXD);
    if (!c.inexact && exact_eq(c, &x)) r.inexact = 0;
    return r;
}
cdec cd_root(cdec x, cdec n) {
    if (x.nan || n.nan || !n.n) return cd_nan();
    int64_t k = 0;
    int isint = cd_isint(&n) && cd_to_i64(&n, &k);
    if (isint && k == 2) return cd_sqrt(x);
    if (isint && k == 3) return cd_cbrt(x);
    int neg = 0;
    if (x.neg && x.n) {
        if (!isint || !(k & 1)) return cd_nan();
        neg = 1; x.neg = 0;
    }
    if (!x.n) { if (n.neg) return cd_nan(); return cd_zero(); }
    cdec l = ln_p(x, WP + 6);
    cdec t = divp(&l, &n, WP + 6);
    cdec r = fin(exp_p(t, WP));
    if (isint && k >= -64 && k <= 64 && !r.nan) {
        cdec e = r; e.inexact = 0;
        cdec pw = powint_p(e, k, CD_MAXD);
        if (!pw.nan && !pw.inexact && exact_eq(pw, &x)) r.inexact = 0;
    }
    if (neg) r.neg = 1;
    return r;
}

// ---------------------------------------------------------------- trigonometry

static void sincos_p(cdec r, int p, cdec *s, cdec *c) {   // |r| <= pi/4 (a little more is fine)
    cdec x2 = mulp(&r, &r, p + 4);
    cdec term = r, sum = r;
    for (int k = 1; k < 200 && term.n; k++) {
        cdec dd = I((int64_t)(2 * k) * (2 * k + 1));
        term = mulp(&term, &x2, p + 4);
        term = divp(&term, &dd, p + 4);
        term.neg ^= 1;
        if (!term.n) break;
        sum = addp(&sum, &term, 0, p + 4);
        if (term.exp + term.n < sum.exp + sum.n - (p + 4)) break;
    }
    *s = rnd(&sum, p); s->inexact = 1;
    term = I(1); sum = I(1);
    for (int k = 1; k < 200; k++) {
        cdec dd = I((int64_t)(2 * k - 1) * (2 * k));
        term = mulp(&term, &x2, p + 4);
        term = divp(&term, &dd, p + 4);
        term.neg ^= 1;
        if (!term.n) break;
        sum = addp(&sum, &term, 0, p + 4);
        if (term.exp + term.n < sum.exp + sum.n - (p + 4)) break;
    }
    *c = rnd(&sum, p); c->inexact = 1;
}

static int eq_int(const cdec *x, int64_t v) { cdec t = I(v); return cd_cmp(x, &t) == 0; }
static int eq_str(const cdec *x, const char *v) { cdec t; parse_p(v, &t, CD_PREC); return cd_cmp(x, &t) == 0; }
static cdec S(const char *v) { cdec t; parse_p(v, &t, CD_PREC); return t; }

static cdec trig(cdec x, int deg, int which) {   // which: 0 sin, 1 cos, 2 tan
    if (x.nan) return x;
    cdec big = S("1e40");
    if (cd_cmpabs(&x, &big) >= 0) return cd_nan();
    cdec pi = K(K_PI, CD_MAXD);
    int flush = 1;
    if (deg) {
        cdec c360 = I(360);
        cdec q = cd_trunc(divp(&x, &c360, CD_MAXD));
        cdec t = mulp(&q, &c360, CD_MAXD);
        cdec r = addp(&x, &t, 1, CD_MAXD);
        if (r.neg && r.n) r = addp(&r, &c360, 0, CD_MAXD);
        if (cd_cmp(&r, &c360) >= 0) r = addp(&r, &c360, 1, CD_MAXD);
        int64_t ri;
        if (cd_isint(&r) && cd_to_i64(&r, &ri)) {
            const char *v = NULL;
            if (which == 0) switch (ri) { case 0: case 180: v = "0"; break; case 90: v = "1"; break; case 270: v = "-1"; break;
                                          case 30: case 150: v = "0.5"; break; case 210: case 330: v = "-0.5"; break; }
            if (which == 1) switch (ri) { case 90: case 270: v = "0"; break; case 0: v = "1"; break; case 180: v = "-1"; break;
                                          case 60: case 300: v = "0.5"; break; case 120: case 240: v = "-0.5"; break; }
            if (which == 2) switch (ri) { case 0: case 180: v = "0"; break; case 90: case 270: return cd_nan();
                                          case 45: case 225: v = "1"; break; case 135: case 315: v = "-1"; break; }
            if (v) return S(v);
        }
        cdec c180 = I(180);
        cdec rr = mulp(&r, &pi, CD_MAXD);
        x = divp(&rr, &c180, WP + 8);
        flush = 0;
    }
    cdec half = S("0.5");
    cdec hp = mulp(&pi, &half, CD_MAXD);
    cdec k = round_int(divp(&x, &hp, CD_MAXD));
    int q = cd_mod_small(&k, 4);
    cdec t = mulp(&k, &hp, CD_MAXD);
    cdec r = addp(&x, &t, 1, CD_MAXD);
    cdec s, c;
    if (flush && (!r.n || (r.exp + r.n) < (x.exp + x.n) - 30)) { s = cd_zero(); c = I(1); }   // x is a multiple of pi/2 to its precision
    else sincos_p(r, WP, &s, &c);
    cdec ns = cd_neg(s), nc = cd_neg(c);
    if (!ns.n) ns.neg = 0;
    if (!nc.n) nc.neg = 0;
    cdec sx = q == 0 ? s : q == 1 ? c : q == 2 ? ns : nc;
    cdec cx = q == 0 ? c : q == 1 ? ns : q == 2 ? nc : s;
    if (which == 0) return fin(sx);
    if (which == 1) return fin(cx);
    if (!cx.n) return cd_nan();
    return fin(divp(&sx, &cx, WP));
}
cdec cd_sin(cdec x, int deg) { return trig(x, deg, 0); }
cdec cd_cos(cdec x, int deg) { return trig(x, deg, 1); }
cdec cd_tan(cdec x, int deg) { return trig(x, deg, 2); }

static cdec atan_small(cdec x, int p) {   // |x| <= 1
    cdec one = I(1);
    for (int i = 0; i < 3; i++) {          // x = x / (1 + sqrt(1 + x^2)): halves the angle
        cdec x2 = mulp(&x, &x, p + 4);
        cdec t = addp(&one, &x2, 0, p + 4);
        t = sqrt_p(t, p + 4);
        t = addp(&one, &t, 0, p + 4);
        x = divp(&x, &t, p + 4);
    }
    cdec x2 = mulp(&x, &x, p + 4);
    cdec term = x, sum = x;
    for (int k = 3; k < 2000; k += 2) {
        term = mulp(&term, &x2, p + 4);
        term.neg ^= 1;
        cdec kk = I(k);
        cdec t = divp(&term, &kk, p + 4);
        if (!t.n) break;
        sum = addp(&sum, &t, 0, p + 4);
        if (t.exp + t.n < sum.exp + sum.n - (p + 4)) break;
    }
    cdec eight = I(8);
    sum = mulp(&sum, &eight, p);
    sum.inexact = 1;
    return sum;
}
static cdec atan_p(cdec x, int p) {
    if (x.nan) return x;
    if (!x.n) return cd_zero();
    cdec one = I(1);
    if (cd_cmpabs(&x, &one) > 0) {
        cdec inv = divp(&one, &x, p + 4);
        cdec a = atan_small(inv, p + 2);
        cdec pi = K(K_PI, CD_MAXD), half = S("0.5");
        cdec hp = mulp(&pi, &half, CD_MAXD);
        if (x.neg) hp.neg = 1;
        return addp(&hp, &a, 1, p);
    }
    return atan_small(x, p);
}
static cdec todeg(cdec r) {
    cdec pi = K(K_PI, CD_MAXD), c180 = I(180);
    cdec t = mulp(&r, &c180, WP + 4);
    return divp(&t, &pi, WP);
}
cdec cd_atan(cdec x, int deg) {
    if (x.nan) return x;
    if (deg) {
        if (!x.n) return cd_zero();
        if (eq_int(&x, 1)) return I(45);
        if (eq_int(&x, -1)) return I(-45);
    }
    cdec r = atan_p(x, WP);
    return fin(deg ? todeg(r) : r);
}
cdec cd_asin(cdec x, int deg) {
    if (x.nan) return x;
    cdec one = I(1);
    int c = cd_cmpabs(&x, &one);
    if (c > 0) return cd_nan();
    if (!x.n) return cd_zero();
    if (deg) {
        if (eq_str(&x, "0.5")) return I(30);
        if (eq_str(&x, "-0.5")) return I(-30);
    }
    cdec r;
    if (c == 0) { cdec pi = K(K_PI, CD_MAXD), half = S("0.5"); r = mulp(&pi, &half, WP); if (x.neg) r.neg = 1; if (deg) return I(x.neg ? -90 : 90); }
    else {
        cdec a = addp(&one, &x, 1, CD_MAXD), b = addp(&one, &x, 0, CD_MAXD);
        cdec t = mulp(&a, &b, WP + 4);
        t = sqrt_p(t, WP + 4);
        t = divp(&x, &t, WP + 4);
        r = atan_p(t, WP);
    }
    return fin(deg ? todeg(r) : r);
}
cdec cd_acos(cdec x, int deg) {
    if (x.nan) return x;
    cdec one = I(1);
    if (cd_cmpabs(&x, &one) > 0) return cd_nan();
    if (eq_int(&x, 1)) return cd_zero();
    if (deg) {
        if (!x.n) return I(90);
        if (eq_int(&x, -1)) return I(180);
        if (eq_str(&x, "0.5")) return I(60);
        if (eq_str(&x, "-0.5")) return I(120);
    }
    cdec pi = K(K_PI, CD_MAXD), half = S("0.5");
    cdec hp = mulp(&pi, &half, CD_MAXD);
    cdec r;
    if (eq_int(&x, -1)) r = rnd(&pi, WP);
    else if (!x.n) r = rnd(&hp, WP);
    else {
        cdec a = addp(&one, &x, 1, CD_MAXD), b = addp(&one, &x, 0, CD_MAXD);
        cdec t = mulp(&a, &b, WP + 4);
        t = sqrt_p(t, WP + 4);
        t = divp(&x, &t, WP + 4);
        cdec as = atan_p(t, WP + 4);
        r = addp(&hp, &as, 1, WP);
    }
    return fin(deg ? todeg(r) : r);
}

// ---------------------------------------------------------------- hyperbolic

static cdec sinh_series(cdec x, int p) {   // |x| < 1
    cdec x2 = mulp(&x, &x, p + 4);
    cdec term = x, sum = x;
    for (int k = 1; k < 200; k++) {
        cdec dd = I((int64_t)(2 * k) * (2 * k + 1));
        term = mulp(&term, &x2, p + 4);
        term = divp(&term, &dd, p + 4);
        if (!term.n) break;
        sum = addp(&sum, &term, 0, p + 4);
        if (term.exp + term.n < sum.exp + sum.n - (p + 4)) break;
    }
    sum = rnd(&sum, p); sum.inexact = 1;
    return sum;
}
cdec cd_sinh(cdec x) {
    if (x.nan || !x.n) return x;
    cdec one = I(1);
    if (cd_cmpabs(&x, &one) < 0) return fin(sinh_series(x, WP));
    cdec ax = cd_abs(x);
    cdec e = exp_p(ax, WP + 4);
    if (e.nan) return e;
    cdec inv = divp(&one, &e, WP + 4);
    cdec t = addp(&e, &inv, 1, WP + 4);
    cdec half = S("0.5");
    t = mulp(&t, &half, WP);
    t.neg = x.neg;
    return fin(t);
}
cdec cd_cosh(cdec x) {
    if (x.nan) return x;
    if (!x.n) return I(1);
    cdec one = I(1), ax = cd_abs(x);
    cdec e = exp_p(ax, WP + 4);
    if (e.nan) return e;
    cdec inv = divp(&one, &e, WP + 4);
    cdec t = addp(&e, &inv, 0, WP + 4);
    cdec half = S("0.5");
    return fin(mulp(&t, &half, WP));
}
cdec cd_tanh(cdec x) {
    if (x.nan || !x.n) return x;
    cdec one = I(1), lim = I(40);
    if (cd_cmpabs(&x, &lim) > 0) { cdec r = one; r.neg = x.neg; r.inexact = 1; return r; }
    cdec r;
    if (cd_cmpabs(&x, &one) < 0) {
        cdec s = sinh_series(x, WP + 4);
        cdec s2 = mulp(&s, &s, WP + 4);
        cdec c = addp(&one, &s2, 0, WP + 4);
        c = sqrt_p(c, WP + 4);
        r = divp(&s, &c, WP);
    } else {
        cdec ax = cd_abs(x), two = I(2);
        cdec t = mulp(&ax, &two, CD_MAXD);
        cdec e = exp_p(t, WP + 4);
        cdec a = addp(&e, &one, 1, WP + 4), b = addp(&e, &one, 0, WP + 4);
        r = divp(&a, &b, WP);
        r.neg = x.neg;
    }
    return fin(r);
}
cdec cd_asinh(cdec x) {
    if (x.nan || !x.n) return x;
    cdec ax = cd_abs(x), one = I(1), huge = S("1e17");
    cdec r;
    if (cd_cmpabs(&ax, &huge) > 0) {           // ln(2x)
        cdec two = I(2);
        cdec t = mulp(&ax, &two, CD_MAXD);
        r = ln_p(t, WP);
    } else {                                    // log1p(a + a^2 / (1 + sqrt(1 + a^2)))
        cdec a2 = mulp(&ax, &ax, WP + 6);
        cdec t = addp(&one, &a2, 0, WP + 6);
        t = sqrt_p(t, WP + 6);
        t = addp(&one, &t, 0, WP + 6);
        t = divp(&a2, &t, WP + 6);
        t = addp(&ax, &t, 0, WP + 6);
        r = log1p_p(t, WP);
    }
    r.neg = x.neg;
    return fin(r);
}
cdec cd_acosh(cdec x) {
    if (x.nan) return x;
    cdec one = I(1);
    if (x.neg || cd_cmp(&x, &one) < 0) return cd_nan();
    if (cd_cmp(&x, &one) == 0) return cd_zero();
    cdec huge = S("1e17");
    cdec r;
    if (cd_cmpabs(&x, &huge) > 0) {
        cdec two = I(2);
        cdec t = mulp(&x, &two, CD_MAXD);
        r = ln_p(t, WP);
    } else {                                    // log1p(t + sqrt(t (2 + t))), t = x - 1
        cdec t = addp(&x, &one, 1, CD_MAXD);
        cdec two = I(2);
        cdec u = addp(&two, &t, 0, WP + 6);
        u = mulp(&t, &u, WP + 6);
        u = sqrt_p(u, WP + 6);
        u = addp(&t, &u, 0, WP + 6);
        r = log1p_p(u, WP);
    }
    return fin(r);
}
cdec cd_atanh(cdec x) {
    if (x.nan || !x.n) return x;
    cdec one = I(1);
    if (cd_cmpabs(&x, &one) >= 0) return cd_nan();
    cdec two = I(2), half = S("0.5");
    cdec num = mulp(&x, &two, CD_MAXD);
    cdec den = addp(&one, &x, 1, CD_MAXD);
    cdec u = divp(&num, &den, WP + 6);          // 0.5 log1p(2x / (1 - x))
    cdec r = log1p_p(u, WP + 2);
    return fin(mulp(&r, &half, WP));
}

// ---------------------------------------------------------------- factorial and gamma

static cdec lngamma_big(cdec z, int p) {   // z >= 40: Stirling with 20 terms (error < 1e-51)
    cdec lz = ln_p(z, p + 4), half = S("0.5"), one = I(1);
    cdec zh = addp(&z, &half, 1, p + 6);
    cdec r = mulp(&zh, &lz, p + 6);
    r = addp(&r, &z, 1, p + 6);
    cdec hl = K(K_HL2PI, CD_MAXD);
    r = addp(&r, &hl, 0, p + 6);
    cdec zi = divp(&one, &z, p + 6);
    cdec zi2 = mulp(&zi, &zi, p + 6);
    cdec pw = zi;
    for (int k = 0; k < 20; k++) {
        cdec ck = K(K_STIR[k], p + 6);
        cdec t = mulp(&ck, &pw, p + 6);
        r = addp(&r, &t, 0, p + 6);
        pw = mulp(&pw, &zi2, p + 6);
    }
    return r;
}
static cdec gamma_p(cdec z, int p) {   // z not 0, -1, -2, ...
    cdec one = I(1), c40 = I(40);
    cdec prod = one, zz = z;
    while (cd_cmp(&zz, &c40) < 0) {
        prod = mulp(&prod, &zz, p + 8);
        zz = addp(&zz, &one, 0, CD_MAXD);
    }
    cdec lg = lngamma_big(zz, p + 6);
    cdec g = exp_p(lg, p + 4);
    if (g.nan) return g;
    return divp(&g, &prod, p);
}
cdec cd_fact(cdec x) {
    if (x.nan) return x;
    cdec one = I(1);
    if (cd_isint(&x)) {
        if (x.neg && x.n) return cd_nan();
        int64_t n;
        if (!cd_to_i64(&x, &n) || n > 3248) return cd_nan();
        cdec r = one;
        for (int64_t i = 2; i <= n; i++) { cdec ii = I(i); r = mulp(&r, &ii, CD_MAXD); }
        return fin(r);
    }
    cdec z = addp(&x, &one, 0, CD_MAXD);
    cdec hi = I(3300), lo = I(-3300);
    if (cd_cmp(&z, &hi) > 0) return cd_nan();
    if (cd_cmp(&z, &lo) < 0) { cdec r = cd_zero(); r.inexact = 1; return r; }
    return fin(gamma_p(z, WP));
}

cdec cd_rand(uint64_t r) {
    uint64_t v = r % 10000000000000000ULL;
    cdec x = cd_u64(v);
    if (x.n) x.exp -= 16;
    x.inexact = 1;
    norm(&x);
    return x;
}

// ---------------------------------------------------------------- text

static int put(char *out, int outsz, int k, const char *s) {
    while (*s) { if (k < outsz - 1) out[k] = *s; k++; s++; }
    return k;
}
static int putc1(char *out, int outsz, int k, char c) { if (k < outsz - 1) out[k] = c; return k + 1; }

static int emit_fixed(const cdec *y, const char *group, const char *dec, char *out, int outsz) {
    int k = 0, s = y->exp + y->n - 1;
    if (y->neg) k = putc1(out, outsz, k, '-');
    if (s >= 0) {
        for (int i = 0; i <= s; i++) {
            if (i > 0 && group && *group && (s - i + 1) % 3 == 0) k = put(out, outsz, k, group);
            k = putc1(out, outsz, k, (char)('0' + (i < y->n ? y->d[i] : 0)));
        }
        if (y->n > s + 1) {
            k = put(out, outsz, k, dec);
            for (int i = s + 1; i < y->n; i++) k = putc1(out, outsz, k, (char)('0' + y->d[i]));
        }
    } else {
        k = putc1(out, outsz, k, '0');
        k = put(out, outsz, k, dec);
        for (int i = 0; i < -s - 1; i++) k = putc1(out, outsz, k, '0');
        for (int i = 0; i < y->n; i++) k = putc1(out, outsz, k, (char)('0' + y->d[i]));
    }
    out[k < outsz ? k : outsz - 1] = 0;
    return k;
}
static int emit_exp(const cdec *y, const char *dec, char *out, int outsz) {
    int k = 0, s = y->exp + y->n - 1;
    if (y->neg) k = putc1(out, outsz, k, '-');
    k = putc1(out, outsz, k, (char)('0' + y->d[0]));
    if (y->n > 1) {
        k = put(out, outsz, k, dec);
        for (int i = 1; i < y->n; i++) k = putc1(out, outsz, k, (char)('0' + y->d[i]));
    }
    char es[16]; snprintf(es, sizeof es, "e%d", s);
    k = put(out, outsz, k, es);
    out[k < outsz ? k : outsz - 1] = 0;
    return k;
}

static int u8len(const char *s) { int n = 0; for (; *s; s++) if ((*s & 0xC0) != 0x80) n++; return n; }

int cd_format(const cdec *x, int maxsig, int maxchars, const char *group, const char *dec, char *out, int outsz) {
    if (!dec || !*dec) dec = ".";
    if (x->nan) { snprintf(out, outsz, "Not a number"); return (int)strlen(out); }
    if (!x->n) { snprintf(out, outsz, x->neg ? "-0" : "0"); return (int)strlen(out); }
    if (maxsig < 1) maxsig = 1;
    if (maxsig > CD_PREC) maxsig = CD_PREC;
    if (maxchars < 3) maxchars = 3;
    int gl = group ? u8len(group) : 0, dl = u8len(dec), neg = x->neg ? 1 : 0;
    cdec y = mk(x->d, x->n, x->exp, x->neg, maxsig, 0, 0, 1);
    for (int tries = 0; tries < 4 && !y.nan; tries++) {
        int nd = y.n, s = y.exp + y.n - 1;
        if (s >= 0) {
            int intd = s + 1;
            if (intd > maxsig) break;
            int iw = neg + intd + (gl ? (intd - 1) / 3 * gl : 0);
            if (iw > maxchars) break;
            int fd = nd - intd; if (fd < 0) fd = 0;
            int w = iw + (fd ? dl + fd : 0);
            if (w <= maxchars) return emit_fixed(&y, group, dec, out, outsz);
            int allow = maxchars - iw - dl; if (allow < 0) allow = 0;
            y = mk(x->d, x->n, x->exp, x->neg, intd + allow, 0, 0, 1);
            if (y.exp + y.n - 1 == s) return emit_fixed(&y, group, dec, out, outsz);
        } else {
            int z = -s - 1;                                // leading zeros after the point use digit places, as on a calculator display
            int avail = maxchars - neg - 1 - dl - z;
            if (avail > maxsig - z) avail = maxsig - z;
            if (avail >= nd) return emit_fixed(&y, group, dec, out, outsz);
            if (avail < 4 || z > 3) break;   // (0.00014286 stays fixed; 2.384626e-16 is clearer than 0.0000000000000002384)
            y = mk(x->d, x->n, x->exp, x->neg, avail, 0, 0, 1);
            if (y.exp + y.n - 1 == s) return emit_fixed(&y, group, dec, out, outsz);
        }
    }
    y = mk(x->d, x->n, x->exp, x->neg, maxsig, 0, 0, 1);
    for (int tries = 0; tries < 4 && !y.nan; tries++) {
        int nd = y.n, s = y.exp + y.n - 1;
        char es[16]; snprintf(es, sizeof es, "e%d", s);
        int w = neg + 1 + (nd > 1 ? dl + nd - 1 : 0) + (int)strlen(es);
        if (w <= maxchars || nd == 1) return emit_exp(&y, dec, out, outsz);
        int m = nd - (w - maxchars);
        if (m < 1) m = 1;
        y = mk(x->d, x->n, x->exp, x->neg, m, 0, 0, 1);
    }
    if (y.nan) { snprintf(out, outsz, "Not a number"); return (int)strlen(out); }
    return emit_exp(&y, dec, out, outsz);
}

void cd_tostr(const cdec *x, char *out, int outsz) {
    if (x->nan) { snprintf(out, outsz, "nan"); return; }
    if (!x->n) { snprintf(out, outsz, x->neg ? "-0" : "0"); return; }
    emit_exp(x, ".", out, outsz);
}
