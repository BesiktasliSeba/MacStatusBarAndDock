// calc: the Calculator's brain (plain C, shared by an iOS 9 port, the iPadOS 15-17 build and the Mac unit tests).
// Keys in, display text, expression line and paper tape out. Operator precedence (x / before + -, powers right-associative,
// parentheses), macOS behaviour for repeated "=", "5 + =", %, +/-, AC/C, memory, EE; Basic, Scientific and Programmer
// (64-bit, bases 2/8/10/16, bit toggles) modes. The UI owns nothing but the layout.
#ifndef CALC_H
#define CALC_H
#include "cdec.h"

enum { CM_BASIC = 0, CM_SCI = 1, CM_PROG = 2 };

enum {
    CK_0 = 0, CK_1, CK_2, CK_3, CK_4, CK_5, CK_6, CK_7, CK_8, CK_9, CK_A, CK_B, CK_C, CK_D, CK_E_HEX, CK_F,
    CK_DOT = 20, CK_00, CK_FF, CK_EE,
    // binary operators
    CK_ADD = 30, CK_SUB, CK_MUL, CK_DIV, CK_POW, CK_YPOWX, CK_YROOT, CK_LOGY, CK_AND, CK_OR, CK_NOR, CK_XOR, CK_SHLY, CK_SHRY,
    // control
    CK_EQ = 60, CK_PCT, CK_NEG, CK_AC, CK_CLEAR, CK_BACK, CK_LP, CK_RP, CK_RAD,
    CK_MC = 70, CK_MPLUS, CK_MMINUS, CK_MR,
    // functions of the shown value
    CK_SQ = 80, CK_CUBE, CK_EXP, CK_10X, CK_2X, CK_INV, CK_SQRT, CK_CBRT, CK_LN, CK_LOG10, CK_LOG2, CK_FACT,
    CK_SIN, CK_COS, CK_TAN, CK_ASIN, CK_ACOS, CK_ATAN, CK_SINH, CK_COSH, CK_TANH, CK_ASINH, CK_ACOSH, CK_ATANH,
    CK_PI = 110, CK_E, CK_RAND,
    CK_SHL1 = 120, CK_SHR1, CK_ROL, CK_ROR, CK_2S, CK_1S, CK_BYTEFLIP, CK_WORDFLIP,
    // RPN only (1.8.9.9, F43): exchange X and Y, roll the stack down / up, drop X (Y comes down). "=" is Enter there.
    CK_SWAP = 130, CK_ROLLDN, CK_ROLLUP, CK_DROP,
};

typedef struct calc calc;

calc *calc_new(void);
void calc_free(calc *c);
// group: thousands separator ("," / "." / ...), dec: decimal separator; show_group 0 hides the grouping
void calc_set_format(calc *c, const char *group, const char *dec, int show_group);
void calc_set_mode(calc *c, int mode);             // value carried over (truncated / wrapped into Programmer)
int calc_mode(const calc *c);
void calc_set_base(calc *c, int base);              // 2, 8, 10, 16 (Programmer)
int calc_base(const calc *c);

void calc_key(calc *c, int key);
int calc_key_enabled(const calc *c, int key);       // digits outside the base, FF outside hex, ... are off

// maxchars: what fits the display at its smallest font (the UI measures it); decimals are rounded to fit
void calc_display(const calc *c, char *out, int outsz, int maxchars);
void calc_expression(const calc *c, char *out, int outsz);
cdec calc_value(const calc *c);                     // the shown value (Basic / Scientific)
uint64_t calc_prog_value(const calc *c);            // the shown value (Programmer)
void calc_toggle_bit(calc *c, int bit);             // Programmer bit view

int calc_ac_shows_c(const calc *c);                 // the clear key reads "C" (clears the entry) instead of "AC"
int calc_pending_op(const calc *c);                 // operator key to highlight (0 = none)
int calc_has_memory(const calc *c);
int calc_is_rad(const calc *c);
int calc_is_error(const calc *c);
int calc_open_parens(const calc *c);

int calc_tape_count(const calc *c);
void calc_tape_entry(const calc *c, int i, char *expr, int esz, char *res, int rsz);   // 0 = oldest
void calc_tape_clear(calc *c);
void calc_tape_recall(calc *c, int i);              // the entry's result becomes the current number

void calc_copy(const calc *c, char *out, int outsz);   // the shown value, without grouping
int calc_paste(calc *c, const char *text);          // 1 = taken as the current number, 0 = not a number

// RPN (macOS Calculator's View > RPN Mode, Command-R; Basic and Scientific, never Programmer): numbers go onto a stack with Enter ("=") and an
// operator works on the two last (Y op X); "(" is x<->y, ")" roll down, Delete with nothing typed drops X. Turning it on or off keeps the
// shown value and empties the stack.
void calc_set_rpn(calc *c, int on);                 // refused in Programmer; Programmer turns it off
int calc_rpn(const calc *c);
int calc_stack_count(const calc *c);                // the numbers above X (0 = only X)
void calc_stack_entry(const calc *c, int i, char *out, int outsz, int maxchars);   // 0 = Y (just above X), 1 = Z, ...

int calc_save(const calc *c, char *out, int outsz); // mode, base, angle unit, RPN, memory, tape, shown value
int calc_restore(calc *c, const char *in);

#endif
