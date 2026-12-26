// calc.c: the calculator brain (see calc.h). No allocation after calc_new, no global state.
#include "calc.h"
#include <string.h>
#include <stdio.h>
#include <stdlib.h>

#define CT 256        // expression text of one value
#define NSTACK 48
#define NTAPE 100
#define MAXTYPED 16   // digits typed in Basic / Scientific
#define ATOM 99       // text precedence of numbers, functions and parenthesised groups

typedef struct { cdec d; uint64_t u; } cval;
typedef struct { cval v; char t[CT]; int tp; } item;
typedef struct { char e[CT]; char r[72]; cval v; int mode; } tapeent;

struct calc {
    int mode, base, rad, showgroup;
    char group[8], dec[8];
    item vals[NSTACK]; int nv;
    int ops[NSTACK]; int nops;           // binary operators and CK_LP markers
    int has_cur, entering;               // a current operand exists / it is being typed
    char entry[96];
    item cur;                            // the current operand when it was computed (not typed)
    int last_op;                         // the last key was a binary operator
    int just_eq, show_last;              // the last key was "=" / the expression line shows the finished expression
    int rep_op, rep_ok; item rep;        // repeated "=": operator and right operand
    int error;
    cval mem; int memset;
    char lastexpr[CT];
    tapeent tape[NTAPE]; int ntape, tape0;
    int rpn, lift;                       // RPN (vals[] is its stack, X the current operand) / the next new number pushes X first
};

// ---------------------------------------------------------------- helpers

static int isprog(const calc *c) { return c->mode == CM_PROG; }
static void scpy(char *d, const char *s, int n) { if (n <= 0) return; strncpy(d, s, n - 1); d[n - 1] = 0; }
static void scat(char *d, const char *s, int n) { int l = (int)strlen(d); if (l < n - 1) scpy(d + l, s, n - l); }

static void fmt_prog(const calc *c, uint64_t u, char *out, int outsz) {
    char t[80]; int k = 0;
    if (c->base == 10) { snprintf(out, outsz, "%llu", (unsigned long long)u); return; }
    int bits = c->base == 16 ? 4 : c->base == 8 ? 3 : 1;
    uint64_t mask = (uint64_t)c->base - 1;
    if (!u) { scpy(out, "0", outsz); return; }
    while (u) { int dgt = (int)(u & mask); t[k++] = (char)(dgt < 10 ? '0' + dgt : 'A' + dgt - 10); u >>= bits; }
    int o = 0;
    for (int i = k - 1; i >= 0; i--) {
        if (o < outsz - 2) out[o++] = t[i];
        if (c->base == 2 && i > 0 && i % 4 == 0 && o < outsz - 2) out[o++] = ' ';
    }
    out[o] = 0;
}
static void fmtv(const calc *c, cval v, int maxchars, char *out, int outsz) {
    if (isprog(c)) { fmt_prog(c, v.u, out, outsz); return; }
    cd_format(&v.d, 16, maxchars, c->showgroup ? c->group : "", c->dec, out, outsz);
}
static cval zero_v(void) { cval v; v.d = cd_zero(); v.u = 0; return v; }
static item mkitem(const calc *c, cval v) {
    item it; it.v = v; it.tp = ATOM;
    fmtv(c, v, 24, it.t, CT);
    return it;
}

// typed text with grouping (Basic / Scientific) or nibble spacing (binary)
static void entry_text(const calc *c, const char *e, char *out, int outsz) {
    if (isprog(c)) {
        if (c->base != 2) { scpy(out, e, outsz); return; }
        int n = (int)strlen(e), o = 0;
        for (int i = 0; i < n; i++) { if (o < outsz - 2) out[o++] = e[i]; if (i < n - 1 && (n - 1 - i) % 4 == 0 && o < outsz - 2) out[o++] = ' '; }
        out[o] = 0;
        return;
    }
    int o = 0;
    const char *p = e;
    if (*p == '-') { if (o < outsz - 1) out[o++] = '-'; p++; }
    int intd = 0;
    while (p[intd] >= '0' && p[intd] <= '9') intd++;
    for (int i = 0; i < intd; i++) {
        if (i > 0 && c->showgroup && (intd - i) % 3 == 0) for (const char *g = c->group; *g; g++) if (o < outsz - 1) out[o++] = *g;
        if (o < outsz - 1) out[o++] = p[i];
    }
    p += intd;
    for (; *p; p++) {
        if (*p == '.') { for (const char *g = c->dec; *g; g++) if (o < outsz - 1) out[o++] = *g; }
        else if (o < outsz - 1) out[o++] = *p;
    }
    out[o] = 0;
}

static int parse_entry(const calc *c, const char *e, cval *v) {
    *v = zero_v();
    if (isprog(c)) {
        uint64_t u = 0;
        for (const char *p = e; *p; p++) {
            int dgt = *p >= '0' && *p <= '9' ? *p - '0' : *p >= 'A' && *p <= 'F' ? *p - 'A' + 10 : -1;
            if (dgt < 0 || dgt >= c->base) return 0;
            u = u * (uint64_t)c->base + (uint64_t)dgt;
        }
        v->u = u;
        return 1;
    }
    char t[96]; scpy(t, e, sizeof t);
    int n = (int)strlen(t);
    while (n && (t[n - 1] == 'e' || t[n - 1] == '-')) { if (t[n - 1] == '-' && n == 1) break; t[--n] = 0; }
    if (!n || !strcmp(t, "-")) { v->d = cd_zero(); if (e[0] == '-') v->d.neg = 1; return 1; }
    return cd_parse(t, &v->d);
}
static int prog_fits(const calc *c, const char *e) {   // the typed digits fit in 64 bits
    uint64_t u = 0;
    for (const char *p = e; *p; p++) {
        int dgt = *p >= '0' && *p <= '9' ? *p - '0' : *p - 'A' + 10;
        if (u > (UINT64_MAX - (uint64_t)dgt) / (uint64_t)c->base) return 0;
        u = u * (uint64_t)c->base + (uint64_t)dgt;
    }
    return 1;
}

// the current operand (typed or computed) as an item
static item cur_item(const calc *c) {
    if (c->entering) {
        item it; cval v;
        parse_entry(c, c->entry, &v);
        it.v = v; it.tp = ATOM;
        entry_text(c, c->entry, it.t, CT);
        return it;
    }
    return c->cur;
}
// what the display shows, as an item
static item shown_item(const calc *c) {
    if (c->has_cur) return cur_item(c);
    if (c->nv) return c->vals[c->nv - 1];
    return mkitem(c, zero_v());
}
static int v_isnan(const calc *c, cval v) { return !isprog(c) && cd_isnan(&v.d); }

static void set_cur(calc *c, item it) {
    c->cur = it; c->has_cur = 1; c->entering = 0; c->last_op = 0;
    if (v_isnan(c, it.v)) c->error = 1;
}

static void clear_all(calc *c) {
    c->nv = c->nops = 0; c->has_cur = c->entering = 0; c->entry[0] = 0;
    c->last_op = c->just_eq = c->show_last = 0; c->rep_op = c->rep_ok = 0; c->error = 0; c->lastexpr[0] = 0;
}

// ---------------------------------------------------------------- operators

static int prec_of(int op) {
    switch (op) {
        case CK_OR: case CK_NOR: return 1;
        case CK_XOR: return 2;
        case CK_AND: return 3;
        case CK_SHLY: case CK_SHRY: return 4;
        case CK_ADD: case CK_SUB: return 5;
        case CK_MUL: case CK_DIV: return 6;
        case CK_POW: case CK_YPOWX: case CK_YROOT: case CK_LOGY: return 7;
    }
    return 0;
}
static int right_assoc(int op) { return prec_of(op) == 7; }
static const char *sym(int op) {
    switch (op) {
        case CK_ADD: return "+"; case CK_SUB: return "\xE2\x88\x92"; case CK_MUL: return "\xC3\x97"; case CK_DIV: return "\xC3\xB7";
        case CK_POW: return "^"; case CK_YPOWX: return " y^x "; case CK_YROOT: return " root "; case CK_LOGY: return " log base ";
        case CK_AND: return " AND "; case CK_OR: return " OR "; case CK_NOR: return " NOR "; case CK_XOR: return " XOR ";
        case CK_SHLY: return "<<"; case CK_SHRY: return ">>";
    }
    return "?";
}

static cval apply(calc *c, int op, cval a, cval b) {
    cval r = zero_v();
    if (isprog(c)) {
        uint64_t x = a.u, y = b.u;
        switch (op) {
            case CK_ADD: r.u = x + y; break;
            case CK_SUB: r.u = x - y; break;
            case CK_MUL: r.u = x * y; break;
            case CK_DIV: if (!y) c->error = 1; else r.u = x / y; break;
            case CK_AND: r.u = x & y; break;
            case CK_OR: r.u = x | y; break;
            case CK_NOR: r.u = ~(x | y); break;
            case CK_XOR: r.u = x ^ y; break;
            case CK_SHLY: r.u = y >= 64 ? 0 : x << y; break;
            case CK_SHRY: r.u = y >= 64 ? 0 : x >> y; break;
            default: break;
        }
        return r;
    }
    switch (op) {
        case CK_ADD: r.d = cd_add(a.d, b.d); break;
        case CK_SUB: r.d = cd_sub(a.d, b.d); break;
        case CK_MUL: r.d = cd_mul(a.d, b.d); break;
        case CK_DIV: r.d = cd_div(a.d, b.d); break;
        case CK_POW: r.d = cd_pow(a.d, b.d); break;
        case CK_YPOWX: r.d = cd_pow(b.d, a.d); break;
        case CK_YROOT: r.d = cd_root(a.d, b.d); break;
        case CK_LOGY: r.d = cd_logb(a.d, b.d); break;
        default: r.d = cd_nan(); break;
    }
    if (cd_isnan(&r.d)) c->error = 1;
    return r;
}

// text of an operand inside a bigger expression
static void wrapped(const item *x, int need, char *out, int n) {
    if (x->tp < need || (need >= 7 && x->t[0] == '-')) { scpy(out, "(", n); scat(out, x->t, n); scat(out, ")", n); }
    else scpy(out, x->t, n);
}
static int plain_number(const char *t) {
    if (!*t) return 0;
    for (const char *p = t; *p; p++) if (!(*p >= '0' && *p <= '9')) return 0;
    return 1;
}
static void script_digits(const char *t, int sup, char *out, int n) {   // 12 -> superscript / subscript digits
    static const char *SUP[10] = { "\xE2\x81\xB0", "\xC2\xB9", "\xC2\xB2", "\xC2\xB3", "\xE2\x81\xB4", "\xE2\x81\xB5", "\xE2\x81\xB6", "\xE2\x81\xB7", "\xE2\x81\xB8", "\xE2\x81\xB9" };
    static const char *SUB[10] = { "\xE2\x82\x80", "\xE2\x82\x81", "\xE2\x82\x82", "\xE2\x82\x83", "\xE2\x82\x84", "\xE2\x82\x85", "\xE2\x82\x86", "\xE2\x82\x87", "\xE2\x82\x88", "\xE2\x82\x89" };
    out[0] = 0;
    for (const char *p = t; *p; p++) scat(out, (sup ? SUP : SUB)[*p - '0'], n);
}
static void combine(const item *a, int op, const item *b, item *r) {
    char A[CT], B[CT], s[16];
    int p = prec_of(op);
    if (op == CK_YPOWX) {          // y^x with x typed first: b ^ a
        wrapped(b, 8, A, CT); wrapped(a, 7, B, CT);
        scpy(r->t, A, CT); scat(r->t, "^", CT); scat(r->t, B, CT); r->tp = 7;
        return;
    }
    if (op == CK_YROOT) {          // the b-th root of a
        wrapped(a, ATOM, A, CT);
        if (plain_number(b->t) && strlen(b->t) <= 3) { script_digits(b->t, 1, r->t, CT); scat(r->t, "\xE2\x88\x9A", CT); scat(r->t, A, CT); }
        else { scpy(r->t, "root(", CT); scat(r->t, a->t, CT); scat(r->t, "; ", CT); scat(r->t, b->t, CT); scat(r->t, ")", CT); }
        r->tp = ATOM;
        return;
    }
    if (op == CK_LOGY) {           // log base b of a
        if (plain_number(b->t) && strlen(b->t) <= 4) { scpy(r->t, "log", CT); script_digits(b->t, 0, s, sizeof s); scat(r->t, s, CT); }
        else { scpy(r->t, "log[", CT); scat(r->t, b->t, CT); scat(r->t, "]", CT); }
        scat(r->t, "(", CT); scat(r->t, a->t, CT); scat(r->t, ")", CT);
        r->tp = ATOM;
        return;
    }
    wrapped(a, right_assoc(op) ? p + 1 : p, A, CT);
    wrapped(b, right_assoc(op) ? p : p + 1, B, CT);
    scpy(r->t, A, CT); scat(r->t, sym(op), CT); scat(r->t, B, CT);
    r->tp = p;
}

static void reduce1(calc *c) {
    int op = c->ops[--c->nops];
    item b = c->vals[--c->nv], a = c->vals[--c->nv];
    item r;
    r.v = apply(c, op, a.v, b.v);
    combine(&a, op, &b, &r);
    c->vals[c->nv++] = r;
}
static void push_val(calc *c, item it) { if (c->nv < NSTACK) c->vals[c->nv++] = it; }

static void binop(calc *c, int op) {
    if (c->error) return;
    int arith = op >= CK_ADD && op <= CK_DIV, progop = op >= CK_AND && op <= CK_SHRY, sciop = op >= CK_POW && op <= CK_LOGY;
    if (!arith && !(progop && isprog(c)) && !(sciop && c->mode == CM_SCI)) return;
    c->rep_ok = 0; c->show_last = 0;
    if (c->last_op && c->nops && c->ops[c->nops - 1] != CK_LP) {
        c->nops--;                                       // a second operator replaces the first
    } else {
        item operand = shown_item(c);
        if (c->nv >= NSTACK - 1 || c->nops >= NSTACK - 1) return;
        push_val(c, operand);
    }
    int p = prec_of(op);
    while (c->nops && c->ops[c->nops - 1] != CK_LP) {
        int q = prec_of(c->ops[c->nops - 1]);
        if (q > p || (q == p && !right_assoc(op))) { reduce1(c); if (c->error) return; }
        else break;
    }
    c->ops[c->nops++] = op;
    c->last_op = 1; c->has_cur = 0; c->entering = 0; c->just_eq = 0;
}

static void tape_add(calc *c, const char *e, cval v) {
    int i;
    if (c->ntape < NTAPE) i = (c->tape0 + c->ntape++) % NTAPE;
    else { i = c->tape0; c->tape0 = (c->tape0 + 1) % NTAPE; }
    scpy(c->tape[i].e, e, CT);
    fmtv(c, v, 30, c->tape[i].r, sizeof c->tape[i].r);
    c->tape[i].v = v;
    c->tape[i].mode = isprog(c) ? CM_PROG : CM_SCI;
}

static void finish_result(calc *c, item res, const char *exprtext, int addtape) {
    scpy(c->lastexpr, exprtext, CT);
    item shown = mkitem(c, res.v);
    set_cur(c, shown);
    c->just_eq = 1; c->show_last = 1;
    if (!c->error && addtape) tape_add(c, exprtext, res.v);
}

static void equals(calc *c) {
    if (c->error) return;
    if (!c->nv && !c->nops) {
        if (c->rep_ok && c->rep_op) {                    // repeat the last operation (also on a newly typed number)
            item a = shown_item(c), r;
            r.v = apply(c, c->rep_op, a.v, c->rep.v);
            combine(&a, c->rep_op, &c->rep, &r);
            finish_result(c, r, r.t, 1);
            return;
        }
        if (c->has_cur) { item a = cur_item(c); c->cur = a; c->entering = 0; }
        c->just_eq = 1;
        return;
    }
    item operand = shown_item(c);
    push_val(c, operand);
    c->rep_op = 0;
    if (c->nops && c->ops[c->nops - 1] != CK_LP) { c->rep_op = c->ops[c->nops - 1]; c->rep = operand; }
    while (c->nops && !c->error) {
        if (c->ops[c->nops - 1] == CK_LP) {
            c->nops--;
            item *t = &c->vals[c->nv - 1];
            char b[CT]; scpy(b, "(", CT); scat(b, t->t, CT); scat(b, ")", CT);
            scpy(t->t, b, CT); t->tp = ATOM;
        } else reduce1(c);
    }
    item res = c->vals[0];
    c->nv = 0; c->nops = 0;
    c->has_cur = 0;
    finish_result(c, res, res.t, 1);
    c->rep_ok = c->rep_op != 0;
}

// ---------------------------------------------------------------- functions of the shown value

static uint64_t flipbytes(uint64_t x, int unit) {   // reverse the order of the bytes (unit 8) or 16-bit words (unit 16)
    int width = x <= 0xFFFF ? 16 : x <= 0xFFFFFFFFULL ? 32 : 64;
    if (unit == 16 && width < 32) width = 32;
    uint64_t r = 0;
    int n = width / unit;
    uint64_t m = unit == 8 ? 0xFF : 0xFFFF;
    for (int i = 0; i < n; i++) r |= ((x >> (i * unit)) & m) << ((n - 1 - i) * unit);
    return r;
}

static void unary(calc *c, int k) {
    if (c->error) return;
    int prog = isprog(c);
    if (prog != (k >= CK_SHL1 && k <= CK_WORDFLIP)) return;
    if (c->mode == CM_BASIC) return;
    item x = shown_item(c), r;
    r.tp = ATOM;
    char A[CT];
    if (prog) {
        uint64_t u = x.v.u, v = 0;
        const char *fn = NULL;
        switch (k) {
            case CK_SHL1: v = u << 1; break;
            case CK_SHR1: v = u >> 1; break;
            case CK_ROL: v = (u << 1) | (u >> 63); fn = "RoL"; break;
            case CK_ROR: v = (u >> 1) | (u << 63); fn = "RoR"; break;
            case CK_2S: v = (uint64_t)0 - u; fn = "2's"; break;
            case CK_1S: v = ~u; fn = "1's"; break;
            case CK_BYTEFLIP: v = flipbytes(u, 8); fn = "ByteFlip"; break;
            case CK_WORDFLIP: v = flipbytes(u, 16); fn = "WordFlip"; break;
        }
        r.v = zero_v(); r.v.u = v;
        if (fn) { scpy(r.t, fn, CT); scat(r.t, "(", CT); scat(r.t, x.t, CT); scat(r.t, ")", CT); }
        else { wrapped(&x, 5, A, CT); scpy(r.t, A, CT); scat(r.t, k == CK_SHL1 ? "<<1" : ">>1", CT); r.tp = 4; }
    } else {
        cdec d = x.v.d, v;
        const char *fn = NULL, *post = NULL, *pre = NULL;
        int deg = !c->rad;
        switch (k) {
            case CK_SQ: v = cd_mul(d, d); post = "\xC2\xB2"; break;
            case CK_CUBE: v = cd_mul(cd_mul(d, d), d); post = "\xC2\xB3"; break;
            case CK_EXP: v = cd_exp(d); pre = "e^"; break;
            case CK_10X: v = cd_pow10(d); pre = "10^"; break;
            case CK_2X: v = cd_pow(cd_int(2), d); pre = "2^"; break;
            case CK_INV: v = cd_div(cd_int(1), d); pre = "1/"; break;
            case CK_SQRT: v = cd_sqrt(d); pre = "\xE2\x88\x9A"; break;
            case CK_CBRT: v = cd_cbrt(d); pre = "\xC2\xB3\xE2\x88\x9A"; break;
            case CK_LN: v = cd_ln(d); fn = "ln"; break;
            case CK_LOG10: v = cd_log10(d); fn = "log"; break;
            case CK_LOG2: v = cd_log2(d); fn = "log\xE2\x82\x82"; break;
            case CK_FACT: v = cd_fact(d); post = "!"; break;
            case CK_SIN: v = cd_sin(d, deg); fn = "sin"; break;
            case CK_COS: v = cd_cos(d, deg); fn = "cos"; break;
            case CK_TAN: v = cd_tan(d, deg); fn = "tan"; break;
            case CK_ASIN: v = cd_asin(d, deg); fn = "sin\xE2\x81\xBB\xC2\xB9"; break;
            case CK_ACOS: v = cd_acos(d, deg); fn = "cos\xE2\x81\xBB\xC2\xB9"; break;
            case CK_ATAN: v = cd_atan(d, deg); fn = "tan\xE2\x81\xBB\xC2\xB9"; break;
            case CK_SINH: v = cd_sinh(d); fn = "sinh"; break;
            case CK_COSH: v = cd_cosh(d); fn = "cosh"; break;
            case CK_TANH: v = cd_tanh(d); fn = "tanh"; break;
            case CK_ASINH: v = cd_asinh(d); fn = "sinh\xE2\x81\xBB\xC2\xB9"; break;
            case CK_ACOSH: v = cd_acosh(d); fn = "cosh\xE2\x81\xBB\xC2\xB9"; break;
            case CK_ATANH: v = cd_atanh(d); fn = "tanh\xE2\x81\xBB\xC2\xB9"; break;
            default: return;
        }
        r.v = zero_v(); r.v.d = v;
        if (fn) { scpy(r.t, fn, CT); scat(r.t, "(", CT); scat(r.t, x.t, CT); scat(r.t, ")", CT); }
        else if (post) { wrapped(&x, ATOM, A, CT); scpy(r.t, A, CT); scat(r.t, post, CT); r.tp = 8; }
        else { wrapped(&x, ATOM, A, CT); scpy(r.t, pre, CT); scat(r.t, A, CT); r.tp = k == CK_INV ? 6 : k == CK_SQRT || k == CK_CBRT ? ATOM : 7; }
    }
    if (c->just_eq) { c->nv = c->nops = 0; }
    set_cur(c, r);
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}

static void constant(calc *c, int k) {
    if (c->error) clear_all(c);
    if (isprog(c) || c->mode == CM_BASIC) { if (k != CK_MR) return; }
    item it;
    cval v = zero_v();
    if (k == CK_PI) { v.d = cd_pi(); it = mkitem(c, v); scpy(it.t, "\xCF\x80", CT); }
    else if (k == CK_E) { v.d = cd_e(); it = mkitem(c, v); scpy(it.t, "e", CT); }
    else if (k == CK_RAND) { uint64_t r; arc4random_buf(&r, sizeof r); v.d = cd_rand(r); it = mkitem(c, v); }
    else { v = c->memset ? c->mem : zero_v(); it = mkitem(c, v); }
    if (c->just_eq) { c->nv = c->nops = 0; }
    set_cur(c, it);
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}

static void percent(calc *c) {
    if (c->error || isprog(c)) return;
    item x = shown_item(c), r;
    cdec hundred = cd_int(100);
    int top = c->nops ? c->ops[c->nops - 1] : 0;
    r.v = zero_v();
    if ((top == CK_ADD || top == CK_SUB) && c->nv) r.v.d = cd_div(cd_mul(c->vals[c->nv - 1].v.d, x.v.d), hundred);
    else r.v.d = cd_div(x.v.d, hundred);
    char A[CT]; wrapped(&x, ATOM, A, CT);
    scpy(r.t, A, CT); scat(r.t, "%", CT); r.tp = 8;
    if (c->just_eq) { c->nv = c->nops = 0; }
    set_cur(c, r);
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}

// ---------------------------------------------------------------- typing

static void rpn_push(calc *c, item it);
static item rpn_x(const calc *c);
static void start_entry(calc *c, const char *init) {
    if (c->rpn && c->lift && c->has_cur) rpn_push(c, rpn_x(c));   // (RPN: a new number after a result lifts the stack)
    c->lift = 0;
    if (c->just_eq) { c->nv = c->nops = 0; }
    else c->rep_ok = 0;
    c->entering = 1; c->has_cur = 1; c->last_op = 0; c->just_eq = 0; c->show_last = 0;
    scpy(c->entry, init, sizeof c->entry);
}
static int mantissa_digits(const char *e) { int n = 0; for (; *e && *e != 'e'; e++) if (*e >= '0' && *e <= '9') n++; return n; }

static void type_digits(calc *c, const char *ds) {
    if (c->error) clear_all(c);
    for (const char *p = ds; *p; p++) {
        int dgt = *p >= '0' && *p <= '9' ? *p - '0' : *p - 'A' + 10;
        if (isprog(c) ? dgt >= c->base : dgt > 9) return;
    }
    if (!c->entering) start_entry(c, isprog(c) ? "0" : "0");
    for (const char *p = ds; *p; p++) {
        char *e = c->entry;
        int n = (int)strlen(e);
        if (isprog(c)) {
            char t[96];
            if (!strcmp(e, "0")) { t[0] = *p; t[1] = 0; } else { scpy(t, e, sizeof t); t[n] = *p; t[n + 1] = 0; }
            if (strlen(t) > 64 || !prog_fits(c, t)) return;
            scpy(e, t, sizeof c->entry);
            continue;
        }
        char *ep = strchr(e, 'e');
        if (ep) {                                         // exponent digits
            char *x = ep + 1; if (*x == '-') x++;
            if (!strcmp(x, "0")) { *x = *p; continue; }
            if (strlen(x) >= 4) return;
            if (n < (int)sizeof c->entry - 2) { e[n] = *p; e[n + 1] = 0; }
            continue;
        }
        if (!strcmp(e, "0") || !strcmp(e, "-0")) { e[n - 1] = *p; continue; }
        if (mantissa_digits(e) >= MAXTYPED) return;
        if (n < (int)sizeof c->entry - 2) { e[n] = *p; e[n + 1] = 0; }
    }
}
static void type_dot(calc *c) {
    if (isprog(c)) return;
    if (c->error) clear_all(c);
    if (!c->entering) { start_entry(c, "0."); return; }
    if (strchr(c->entry, '.') || strchr(c->entry, 'e')) return;
    scat(c->entry, ".", sizeof c->entry);
}
static void type_ee(calc *c) {
    if (isprog(c) || c->mode == CM_BASIC) return;
    if (c->error) clear_all(c);
    if (!c->entering) { start_entry(c, "1e"); return; }
    if (strchr(c->entry, 'e')) return;
    scat(c->entry, "e", sizeof c->entry);
}
static void negate(calc *c) {
    if (c->error || isprog(c)) return;
    if (c->entering) {
        char *e = c->entry, t[96];
        char *ep = strchr(e, 'e');
        if (ep) {
            if (ep[1] == '-') memmove(ep + 1, ep + 2, strlen(ep + 2) + 1);
            else { scpy(t, ep + 1, sizeof t); ep[1] = '-'; scpy(ep + 2, t, (int)(sizeof c->entry - (ep + 2 - e))); }
        } else if (e[0] == '-') memmove(e, e + 1, strlen(e));
        else { scpy(t, e, sizeof t); e[0] = '-'; scpy(e + 1, t, sizeof c->entry - 1); }
        return;
    }
    if (!c->has_cur && c->last_op) { start_entry(c, "-0"); return; }
    if (!c->has_cur && !c->nv) { start_entry(c, "-0"); return; }
    item x = shown_item(c), r;
    r.v = x.v; r.v.d = cd_neg(x.v.d); r.tp = ATOM;
    if (x.t[0] == '-') scpy(r.t, x.t + 1, CT);
    else { char A[CT]; wrapped(&x, ATOM, A, CT); scpy(r.t, "-", CT); scat(r.t, A, CT); }
    if (c->just_eq) { c->nv = c->nops = 0; }
    int rep = c->rep_ok;
    set_cur(c, r);
    c->just_eq = 0; c->show_last = 0; c->rep_ok = rep;
}
static void backspace(calc *c) {
    if (c->error || !c->entering) return;
    char *e = c->entry;
    int n = (int)strlen(e);
    if (n) e[--n] = 0;
    if (!n || !strcmp(e, "-")) scpy(e, "0", sizeof c->entry);
}
static void clear_entry(calc *c) {
    if (c->error) { clear_all(c); return; }
    c->entering = 1; c->has_cur = 1; c->last_op = 0; c->show_last = 0;
    scpy(c->entry, "0", sizeof c->entry);
}

static void lparen(calc *c) {
    if (c->error || c->mode != CM_SCI) return;
    if (c->nops >= NSTACK - 2 || c->nv >= NSTACK - 2) return;
    if (c->just_eq) { c->has_cur = 0; c->nv = c->nops = 0; }
    else if (c->entering && (!strcmp(c->entry, "0") || !strcmp(c->entry, "-0"))) { c->has_cur = 0; c->entering = 0; }
    if (c->has_cur) binop(c, CK_MUL);                    // 2(3+4) = 2 x (3+4)
    c->ops[c->nops++] = CK_LP;
    c->last_op = 0; c->has_cur = 0; c->entering = 0; c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}
static void rparen(calc *c) {
    if (c->error || c->mode != CM_SCI) return;
    int open = 0;
    for (int i = 0; i < c->nops; i++) if (c->ops[i] == CK_LP) open++;
    if (!open) return;
    item operand = shown_item(c);
    push_val(c, operand);
    while (c->nops && c->ops[c->nops - 1] != CK_LP && !c->error) reduce1(c);
    if (c->error) return;
    c->nops--;
    item r = c->vals[--c->nv];
    char b[CT]; scpy(b, "(", CT); scat(b, r.t, CT); scat(b, ")", CT);
    scpy(r.t, b, CT); r.tp = ATOM;
    set_cur(c, r);
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}

static void memory(calc *c, int k) {
    if (c->mode != CM_SCI) return;
    if (k == CK_MC) { c->memset = 0; c->mem = zero_v(); return; }
    if (k == CK_MR) { constant(c, CK_MR); return; }
    if (c->error) return;
    item x = shown_item(c);
    if (!c->memset) { c->mem = zero_v(); c->memset = 1; }
    c->mem.d = k == CK_MPLUS ? cd_add(c->mem.d, x.v.d) : cd_sub(c->mem.d, x.v.d);
    if (cd_isnan(&c->mem.d)) c->mem.d = cd_zero();
    if (c->entering) { c->cur = x; c->entering = 0; }   // the next digit starts a new number
}

// ---------------------------------------------------------------- public

// ---------------------------------------------------------------- RPN (1.8.9.9, F43)
// vals[] is the stack (vals[nv - 1] = Y), X the current operand (always there: 0 after a clear). After Enter X is also on the stack and the next
// number typed replaces X; after a result (an operator, a function, a constant, a recall) the next number typed lifts X onto the stack first.
// An operator on an empty stack takes Y = 0. Stack depth: NSTACK; a push past it drops the oldest number.
static item rpn_x(const calc *c) { return c->has_cur ? cur_item(c) : mkitem(c, zero_v()); }
static void rpn_push(calc *c, item it) {
    if (c->nv >= NSTACK) { memmove(c->vals, c->vals + 1, sizeof(item) * (NSTACK - 1)); c->nv = NSTACK - 1; }
    c->vals[c->nv++] = it;
}
static item rpn_pop(calc *c) { return c->nv ? c->vals[--c->nv] : mkitem(c, zero_v()); }
static void rpn_setx(calc *c, item it) {
    set_cur(c, it);
    c->lift = 1; c->just_eq = 0; c->show_last = 0; c->rep_ok = 0; c->nops = 0;
}
static void rpn_enter(calc *c) {
    if (c->error) return;
    item x = mkitem(c, rpn_x(c).v);
    rpn_push(c, x);
    c->cur = x; c->has_cur = 1; c->entering = 0; c->last_op = 0;
    c->lift = 0; c->just_eq = 0; c->show_last = 0;
}
static void rpn_binop(calc *c, int op) {
    if (c->error) return;
    int arith = op >= CK_ADD && op <= CK_DIV, sciop = op >= CK_POW && op <= CK_LOGY;
    if (!arith && !(sciop && c->mode == CM_SCI)) return;
    item x = rpn_x(c), y = rpn_pop(c), r;
    r.v = apply(c, op, y.v, x.v);
    combine(&y, op, &x, &r);
    char t[CT]; scpy(t, r.t, CT);
    rpn_setx(c, mkitem(c, r.v));
    if (!c->error) tape_add(c, t, r.v);
}
static void rpn_percent(calc *c) {   // X percent of Y (Y stays)
    if (c->error) return;
    item x = rpn_x(c);
    cdec y = c->nv ? c->vals[c->nv - 1].v.d : cd_zero();
    cval v = zero_v(); v.d = cd_div(cd_mul(y, x.v.d), cd_int(100));
    rpn_setx(c, mkitem(c, v));
}
static void rpn_stackop(calc *c, int k) {
    if (c->error) return;
    item x = mkitem(c, rpn_x(c).v);
    if (k == CK_SWAP) { item y = rpn_pop(c); rpn_push(c, x); rpn_setx(c, y); }
    else if (k == CK_DROP) { item y = rpn_pop(c); rpn_setx(c, y); c->lift = 0; }
    else if (k == CK_ROLLDN) {   // X to the bottom of the stack, Y down into X
        if (!c->nv) return;
        item y = c->vals[c->nv - 1];
        memmove(c->vals + 1, c->vals, sizeof(item) * (c->nv - 1));
        c->vals[0] = x;
        rpn_setx(c, y);
    } else if (k == CK_ROLLUP) {   // the bottom of the stack into X, X up onto the stack
        if (!c->nv) return;
        item b = c->vals[0];
        memmove(c->vals, c->vals + 1, sizeof(item) * (c->nv - 1));
        c->vals[c->nv - 1] = x;
        rpn_setx(c, b);
    }
}
void calc_set_rpn(calc *c, int on) {
    on = on ? 1 : 0;
    if (on == c->rpn || (on && isprog(c))) return;
    cval v = c->error ? zero_v() : shown_item(c).v;
    clear_all(c);
    c->rpn = on;
    set_cur(c, mkitem(c, v));
    c->lift = 1;
    if (!on) c->just_eq = 1;
}
int calc_rpn(const calc *c) { return c->rpn; }
int calc_stack_count(const calc *c) { return c->rpn ? c->nv : 0; }
void calc_stack_entry(const calc *c, int i, char *out, int outsz, int maxchars) {
    out[0] = 0;
    if (!c->rpn || i < 0 || i >= c->nv) return;
    fmtv(c, c->vals[c->nv - 1 - i].v, maxchars, out, outsz);
}

calc *calc_new(void) {
    calc *c = calloc(1, sizeof *c);
    if (!c) return NULL;
    c->mode = CM_BASIC; c->base = 10;
    scpy(c->group, ",", sizeof c->group); scpy(c->dec, ".", sizeof c->dec); c->showgroup = 1;
    c->mem = zero_v();
    clear_all(c);
    return c;
}
void calc_free(calc *c) { free(c); }
void calc_set_format(calc *c, const char *group, const char *dec, int show_group) {
    scpy(c->group, group ? group : "", sizeof c->group);
    scpy(c->dec, dec && *dec ? dec : ".", sizeof c->dec);
    c->showgroup = show_group;
    if (c->has_cur && !c->entering) c->cur = mkitem(c, c->cur.v);
}
int calc_mode(const calc *c) { return c->mode; }
int calc_base(const calc *c) { return c->base; }

void calc_set_mode(calc *c, int m) {
    if (m == c->mode || m < CM_BASIC || m > CM_PROG) return;
    if (m == CM_PROG && c->rpn) calc_set_rpn(c, 0);   // (RPN: Basic and Scientific only)
    int wasprog = isprog(c), toprog = m == CM_PROG;
    if (wasprog != toprog) {
        cval v = c->error ? zero_v() : shown_item(c).v;
        cval w = zero_v();
        if (toprog) w.u = cd_to_u64_wrap(&v.d); else w.d = cd_u64(v.u);
        clear_all(c);
        c->mode = m;
        set_cur(c, mkitem(c, w));
        c->just_eq = 1;
        return;
    }
    if (m == CM_BASIC) {   // Basic has no parentheses or powers: finish the open expression first
        int fancy = 0;
        for (int i = 0; i < c->nops; i++) if (c->ops[i] == CK_LP || c->ops[i] > CK_DIV) fancy = 1;
        if (fancy) equals(c);
    }
    c->mode = m;
}
void calc_set_base(calc *c, int base) {
    if (base != 2 && base != 8 && base != 10 && base != 16) return;
    if (c->entering) { item x = cur_item(c); c->cur = x; c->entering = 0; }
    // numbers shown in the old base are shown again in the new one (function texts like RoL(5) stay)
    char old[CT];
    int curnum = 0, numv[NSTACK];
    if (c->has_cur) { fmtv(c, c->cur.v, 24, old, CT); curnum = !strcmp(old, c->cur.t); }
    for (int i = 0; i < c->nv; i++) { fmtv(c, c->vals[i].v, 24, old, CT); numv[i] = !strcmp(old, c->vals[i].t); }
    c->base = base;
    if (c->has_cur && curnum) c->cur = mkitem(c, c->cur.v);
    for (int i = 0; i < c->nv; i++) if (numv[i]) c->vals[i] = mkitem(c, c->vals[i].v);
}

void calc_key(calc *c, int k) {
    if (k >= CK_0 && k <= CK_F) { char s[2] = { (char)(k < 10 ? '0' + k : 'A' + k - 10), 0 }; type_digits(c, s); return; }
    if (c->rpn) {   // (1.8.9.9, F43: RPN; the typing keys above and below work as in the other modes)
        switch (k) {
            case CK_EQ: rpn_enter(c); return;
            case CK_PCT: rpn_percent(c); return;
            case CK_LP: rpn_stackop(c, CK_SWAP); return;     // (Scientific's parenthesis keys are x<->y and R-down in RPN, as on the Mac)
            case CK_RP: rpn_stackop(c, CK_ROLLDN); return;
            case CK_BACK: if (!c->entering) { rpn_stackop(c, CK_DROP); return; } break;   // (Delete with nothing typed drops X)
            case CK_SWAP: case CK_ROLLDN: case CK_ROLLUP: case CK_DROP: rpn_stackop(c, k); return;
            case CK_AC:
                if (calc_ac_shows_c(c)) clear_entry(c);
                else { clear_all(c); set_cur(c, mkitem(c, zero_v())); c->lift = 0; }
                return;
            case CK_PI: case CK_E: case CK_RAND: case CK_MR:   // (Scientific's keys: a new number, so the stack lifts first)
                if (c->mode != CM_SCI) return;
                if (c->error) { clear_all(c); set_cur(c, mkitem(c, zero_v())); }
                if (c->lift && c->has_cur) rpn_push(c, rpn_x(c));
                if (k == CK_MR) memory(c, k); else constant(c, k);
                c->lift = 1;
                return;
        }
        if (k >= CK_ADD && k <= CK_SHRY) { rpn_binop(c, k); return; }
        if (k >= CK_SQ && k <= CK_ATANH) { unary(c, k); c->lift = 1; return; }
    }
    if (k >= CK_SWAP && k <= CK_DROP) return;
    switch (k) {
        case CK_00: type_digits(c, "00"); return;
        case CK_FF: if (isprog(c) && c->base == 16) type_digits(c, "FF"); return;
        case CK_DOT: type_dot(c); return;
        case CK_EE: type_ee(c); return;
        case CK_EQ: equals(c); return;
        case CK_PCT: percent(c); return;
        case CK_NEG: negate(c); return;
        case CK_AC: if (calc_ac_shows_c(c)) clear_entry(c); else clear_all(c); return;
        case CK_CLEAR: clear_entry(c); return;
        case CK_BACK: backspace(c); return;
        case CK_LP: lparen(c); return;
        case CK_RP: rparen(c); return;
        case CK_RAD: c->rad = !c->rad; return;
        case CK_MC: case CK_MPLUS: case CK_MMINUS: case CK_MR: memory(c, k); return;
        case CK_PI: case CK_E: case CK_RAND: constant(c, k); return;
    }
    if (k >= CK_ADD && k <= CK_SHRY) { binop(c, k); return; }
    if ((k >= CK_SQ && k <= CK_ATANH) || (k >= CK_SHL1 && k <= CK_WORDFLIP)) { unary(c, k); return; }
}

int calc_key_enabled(const calc *c, int k) {
    if (k >= CK_SWAP && k <= CK_DROP) return c->rpn;
    if (c->rpn && (k == CK_LP || k == CK_RP)) return 1;   // (x<->y and R-down there)
    if (k >= CK_0 && k <= CK_F) return isprog(c) ? k < c->base : k <= CK_9;
    if (k == CK_FF) return isprog(c) && c->base == 16;
    if (k == CK_DOT || k == CK_NEG || k == CK_PCT) return !isprog(c);
    if (k == CK_RP) return calc_open_parens(c) > 0;
    return 1;
}

void calc_display(const calc *c, char *out, int outsz, int maxchars) {
    if (c->error) { scpy(out, "Not a number", outsz); return; }
    if (c->entering) { entry_text(c, c->entry, out, outsz); return; }
    item x = shown_item(c);
    fmtv(c, x.v, maxchars, out, outsz);
}
void calc_expression(const calc *c, char *out, int outsz) {
    out[0] = 0;
    if (c->rpn) {   // (RPN: the numbers above X, Y last: "Z   Y")
        int from = c->nv > 3 ? c->nv - 3 : 0;
        for (int i = from; i < c->nv; i++) { char v[72]; fmtv(c, c->vals[i].v, 24, v, sizeof v); if (out[0]) scat(out, "   ", outsz); scat(out, v, outsz); }
        return;
    }
    if (c->show_last) { scpy(out, c->lastexpr, outsz); return; }
    if (!c->nv && !c->nops) {
        if (c->has_cur && !c->entering) {
            char plain[CT]; fmtv(c, c->cur.v, 24, plain, CT);
            if (strcmp(plain, c->cur.t)) scpy(out, c->cur.t, outsz);
        }
        return;
    }
    int vi = 0;
    for (int i = 0; i < c->nops; i++) {
        if (c->ops[i] == CK_LP) { scat(out, "(", outsz); continue; }
        if (vi < c->nv) scat(out, c->vals[vi++].t, outsz);
        scat(out, sym(c->ops[i]), outsz);
    }
    while (vi < c->nv) scat(out, c->vals[vi++].t, outsz);
    if (c->has_cur) { item x = cur_item(c); scat(out, x.t, outsz); }
}
cdec calc_value(const calc *c) { if (c->error) return cd_nan(); return shown_item(c).v.d; }
uint64_t calc_prog_value(const calc *c) { return shown_item(c).v.u; }
void calc_toggle_bit(calc *c, int bit) {
    if (!isprog(c) || bit < 0 || bit > 63) return;
    if (c->error) clear_all(c);
    item x = shown_item(c);
    cval v = x.v; v.u ^= (uint64_t)1 << bit;
    if (c->just_eq) { c->nv = c->nops = 0; }
    set_cur(c, mkitem(c, v));
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}

int calc_ac_shows_c(const calc *c) {
    if (c->error) return 0;
    if (c->rpn) return c->entering && strcmp(c->entry, "0") && strcmp(c->entry, "-0");
    if (c->entering) return strcmp(c->entry, "0") && strcmp(c->entry, "-0");
    return c->has_cur && !c->just_eq && (c->nv || c->nops);
}
int calc_pending_op(const calc *c) { if (c->rpn) return 0; return c->last_op && c->nops && c->ops[c->nops - 1] != CK_LP ? c->ops[c->nops - 1] : 0; }
int calc_has_memory(const calc *c) { return c->memset && !cd_iszero(&c->mem.d); }
int calc_is_rad(const calc *c) { return c->rad; }
int calc_is_error(const calc *c) { return c->error; }
int calc_open_parens(const calc *c) { int n = 0; for (int i = 0; i < c->nops; i++) if (c->ops[i] == CK_LP) n++; return n; }

int calc_tape_count(const calc *c) { return c->ntape; }
void calc_tape_entry(const calc *c, int i, char *e, int esz, char *r, int rsz) {
    if (i < 0 || i >= c->ntape) { if (esz) e[0] = 0; if (rsz) r[0] = 0; return; }
    const tapeent *t = &c->tape[(c->tape0 + i) % NTAPE];
    scpy(e, t->e, esz); scpy(r, t->r, rsz);
}
void calc_tape_clear(calc *c) { c->ntape = 0; c->tape0 = 0; }
// A number that comes from elsewhere (the tape, the clipboard). RPN: as one that is typed, it lifts the stack where the next number would, and the number
// after it lifts it in turn (657: it wrote over X, or the next digit wrote over it).
static void take_value(calc *c, cval v) {
    if (c->error) clear_all(c);
    if (c->rpn) {
        if (c->lift && c->has_cur) rpn_push(c, rpn_x(c));
        set_cur(c, mkitem(c, v));
        c->lift = 1; c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
        return;
    }
    if (c->just_eq) { c->nv = c->nops = 0; }
    set_cur(c, mkitem(c, v));
    c->just_eq = 0; c->show_last = 0; c->rep_ok = 0;
}
void calc_tape_recall(calc *c, int i) {
    if (i < 0 || i >= c->ntape) return;
    const tapeent *t = &c->tape[(c->tape0 + i) % NTAPE];
    cval v = t->v;
    if (t->mode == CM_PROG && !isprog(c)) v.d = cd_u64(v.u);
    if (t->mode != CM_PROG && isprog(c)) v.u = cd_to_u64_wrap(&v.d);
    take_value(c, v);
}

void calc_copy(const calc *c, char *out, int outsz) {
    if (c->error) { scpy(out, "", outsz); return; }
    item x = shown_item(c);
    if (isprog(c)) {
        char t[96]; fmt_prog(c, x.v.u, t, sizeof t);
        int o = 0;
        for (const char *p = t; *p && o < outsz - 1; p++) if (*p != ' ') out[o++] = *p;
        out[o] = 0;
        return;
    }
    if (c->entering) {   // as typed, without grouping
        int o = 0;
        for (const char *p = c->entry; *p && o < outsz - 1; p++) {
            if (*p == '.') { for (const char *g = c->dec; *g && o < outsz - 1; g++) out[o++] = *g; }
            else out[o++] = *p;
        }
        out[o] = 0;
        return;
    }
    cd_format(&x.v.d, 16, 40, "", c->dec, out, outsz);
}

// The sign that groups digits here ("." or ","), met in a pasted number: 1 it groups, 0 it is the decimal sign of whoever wrote it, -1 so it is, and the decimal
// sign of here groups there ("1.234,56" in an English one). Asked of the whole text (683): more than one groups, in twos as well (1,00,000); a single one groups
// with one to three digits before it, not a zero alone, and exactly three after it. (657: "3.14" became 314 where the point groups.)
static int sign_groups(const char *text, char group, char dec) {
    const char *g = strrchr(text, group), *first = strchr(text, group), *d = dec ? strrchr(text, dec) : NULL;
    if (!g || (d && d > g)) return 1;
    if (d) return g == first ? -1 : 1;
    if (g != first) return 1;
    int before = 0, after = 0;
    while (g - before > text && g[-before - 1] >= '0' && g[-before - 1] <= '9') before++;
    while (g[after + 1] >= '0' && g[after + 1] <= '9') after++;
    return after == 3 && before >= 1 && before <= 3 && !(before == 1 && g[-1] == '0') && g[4] != 'e' && g[4] != 'E';
}
int calc_paste(calc *c, const char *text) {
    char t[160], whole[512]; int o = 0;
    scpy(whole, text, sizeof whole);   // (a full stop or a comma at the very end is the sentence's, not the number's: "12,34." became 1234 where the point groups)
    for (size_t n = strlen(whole); n > 0 && strchr(" \t\r\n.,", whole[n - 1]); n--) whole[n - 1] = 0;
    text = whole;
    const char *group = c->group, *dec = c->dec;
    int point = 0;   // (the grouping sign of here is the text's decimal sign)
    if (!isprog(c) && (!strcmp(group, ".") || !strcmp(group, ","))) {
        int g = sign_groups(text, group[0], !strcmp(dec, ".") || !strcmp(dec, ",") ? dec[0] : 0);
        if (g < 0) { group = c->dec; dec = c->group; }
        point = g == 0;
    }
    for (const char *p = text; *p && o < (int)sizeof t - 2; ) {
        if (!strncmp(p, "\xE2\x88\x92", 3)) { t[o++] = '-'; p += 3; continue; }                 // U+2212 minus
        if (!strncmp(p, "\xE2\x80\xAF", 3) || !strncmp(p, "\xE2\x80\x89", 3)) { p += 3; continue; }   // thin spaces
        if (!strncmp(p, "\xC2\xA0", 2)) { p += 2; continue; }
        if (*p == ' ' || *p == '\'' || *p == '\n' || *p == '\t' || *p == '\r' || *p == '_') { p++; continue; }
        if (group[0] && !strncmp(p, group, strlen(group)) && !isprog(c)) {
            if (point) t[o++] = '.';
            p += strlen(group);
            continue;
        }
        if (dec[0] && strcmp(dec, ".") && !strncmp(p, dec, strlen(dec))) { t[o++] = '.'; p += strlen(dec); continue; }
        t[o++] = *p++;
    }
    t[o] = 0;
    if (!o) return 0;
    cval v = zero_v();
    if (isprog(c)) {
        char *s = t;
        if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X') && c->base == 16) s += 2;
        else if (s[0] == '0' && (s[1] == 'b' || s[1] == 'B') && c->base == 2) s += 2;
        else if (s[0] == '0' && (s[1] == 'o' || s[1] == 'O') && c->base == 8) s += 2;
        if (!*s) return 0;
        for (char *p = s; *p; p++) if (*p >= 'a' && *p <= 'f') *p = (char)(*p - 32);
        if (strlen(s) > 64 || !parse_entry(c, s, &v) || !prog_fits(c, s)) return 0;
    } else if (!cd_parse(t, &v.d) || cd_isnan(&v.d)) return 0;
    take_value(c, v);
    return 1;
}

// ---------------------------------------------------------------- state

static void vstr(const calc *c, cval v, int prog, char *out, int n) {
    (void)c;
    if (prog) snprintf(out, n, "%llu", (unsigned long long)v.u);
    else cd_tostr(&v.d, out, n);
}
static int vparse(const char *s, int prog, cval *v) {
    *v = zero_v();
    if (prog) { v->u = strtoull(s, NULL, 10); return 1; }
    if (!strcmp(s, "nan")) return 0;
    return cd_parse(s, &v->d);
}
int calc_save(const calc *c, char *out, int outsz) {
    char b[128];
    out[0] = 0;
    snprintf(b, sizeof b, "v1\nmode\t%d\nbase\t%d\nrad\t%d\n", c->mode, c->base, c->rad); scat(out, b, outsz);
    if (c->rpn) scat(out, "rpn\t1\n", outsz);   // (1.8.9.9; an older build skips the line)
    if (c->rpn) for (int i = 0; i < c->nv; i++) { char m[96]; vstr(c, c->vals[i].v, 0, m, sizeof m); snprintf(b, sizeof b, "stack\t%s\n", m); scat(out, b, outsz); }   // (657: the stack under X was gone when iPadOS had ended the app)
    if (c->memset) { char m[96]; vstr(c, c->mem, 0, m, sizeof m); snprintf(b, sizeof b, "mem\t%s\n", m); scat(out, b, outsz); }
    if (!c->error) { char m[96]; vstr(c, shown_item(c).v, isprog(c), m, sizeof m); snprintf(b, sizeof b, "cur\t%s\n", m); scat(out, b, outsz); }
    for (int i = 0; i < c->ntape; i++) {
        const tapeent *t = &c->tape[(c->tape0 + i) % NTAPE];
        char m[96]; vstr(c, t->v, t->mode == CM_PROG, m, sizeof m);
        char line[CT + 200];
        snprintf(line, sizeof line, "tape\t%d\t%s\t%s\t%s\n", t->mode, m, t->r, t->e);
        if ((int)(strlen(out) + strlen(line)) >= outsz - 1) return 0;
        scat(out, line, outsz);
    }
    return 1;
}
int calc_restore(calc *c, const char *in) {
    if (strncmp(in, "v1\n", 3)) return 0;
    clear_all(c);
    c->ntape = c->tape0 = 0; c->memset = 0;
    char line[CT + 200];
    const char *p = in + 3;
    char curs[96] = "";
    int rpn = 0, ns = 0;
    cval stack[sizeof c->vals / sizeof c->vals[0]];
    while (*p) {
        const char *nl = strchr(p, '\n');
        int len = nl ? (int)(nl - p) : (int)strlen(p);
        if (len >= (int)sizeof line) len = (int)sizeof line - 1;
        memcpy(line, p, len); line[len] = 0;
        p += len + (nl ? 1 : 0);
        char *f[5] = {0}; int nf = 0;
        for (char *s = line; nf < 5; ) { f[nf++] = s; char *tb = strchr(s, '\t'); if (!tb || nf == 5) break; *tb = 0; s = tb + 1; }
        if (nf < 2) continue;
        if (!strcmp(f[0], "mode")) { int m = atoi(f[1]); if (m >= CM_BASIC && m <= CM_PROG) c->mode = m; }
        else if (!strcmp(f[0], "base")) { int b = atoi(f[1]); if (b == 2 || b == 8 || b == 10 || b == 16) c->base = b; }
        else if (!strcmp(f[0], "rad")) c->rad = atoi(f[1]) ? 1 : 0;
        else if (!strcmp(f[0], "rpn")) rpn = atoi(f[1]) ? 1 : 0;
        else if (!strcmp(f[0], "stack")) { cval v; if (ns < (int)(sizeof stack / sizeof stack[0]) && vparse(f[1], 0, &v)) stack[ns++] = v; }
        else if (!strcmp(f[0], "mem")) { cval v; if (vparse(f[1], 0, &v)) { c->mem = v; c->memset = 1; } }
        else if (!strcmp(f[0], "cur")) scpy(curs, f[1], sizeof curs);
        else if (!strcmp(f[0], "tape") && nf == 5 && c->ntape < NTAPE) {
            tapeent *t = &c->tape[c->ntape];
            t->mode = atoi(f[1]) == CM_PROG ? CM_PROG : CM_SCI;
            if (!vparse(f[2], t->mode == CM_PROG, &t->v)) continue;
            scpy(t->r, f[3], sizeof t->r); scpy(t->e, f[4], CT);
            c->ntape++;
        }
    }
    if (curs[0]) { cval v; if (vparse(curs, isprog(c), &v)) { set_cur(c, mkitem(c, v)); c->just_eq = 1; } }
    if (rpn && !isprog(c)) { c->rpn = 1; c->just_eq = 0; c->lift = 1; if (!c->has_cur) set_cur(c, mkitem(c, zero_v())); for (int i = 0; i < ns; i++) rpn_push(c, mkitem(c, stack[i])); }
    return 1;
}
