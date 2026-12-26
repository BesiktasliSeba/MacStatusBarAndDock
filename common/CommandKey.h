// CommandKey.h -- which key a Command shortcut means (770): the one that TYPES the letter in the keyboard layout in use, not the one that stands where a US
// keyboard has it. By the place alone Command-A was Command-Q on a French or Belgian keyboard (Select All force-quit the app in front, with its unsaved work),
// Command-Z closed a window of ours and Command-W undid. The key's place counts only where the layout types no letter of ours there: another script (Russian,
// Greek, Arabic, Korean...), for which iPadOS too goes by the places, or no character read. Plain C, Mac-tested (tools/test-commandkey.sh).
#ifndef MSBD_COMMAND_KEY_H
#define MSBD_COMMAND_KEY_H
#include <stdbool.h>
#include <stddef.h>

// A letter's key as HID usages number them (keyboard page, UIKey.keyCode): A 0x04 ... Z 0x1D, by a US keyboard.
#define MSBD_COMMAND_KEY(letter) (0x04 + ((letter) - 'a'))

// `place`: the key's HID usage; `plain`: what the layout types with it alone, UTF-8 (UIKey.charactersIgnoringModifiers; NULL: not read). The HID usage of the
// letter it types; `place` for every key that is no letter's (arrows, digits, Return, a dead key beside the letters) and for another script; 0 where a letter's
// key types something else (Turkish F's soft g): no letter shortcut at all. A sign of ours that a Latin layout types on a letter's key (Dvorak's full stop on E's
// place, its comma on W's, AZERTY's comma on M's) is that sign's key: by its place Dvorak's Command-comma and Finder's Shift-Command-full stop were nowhere (828).
static inline long MSBDCommandKey(long place, const char *plain) {
    const unsigned char *u = (const unsigned char *)plain;
    bool letters = place >= MSBD_COMMAND_KEY('a') && place <= MSBD_COMMAND_KEY('z');
    if (!u || u[0] < 0x20) return place;                      // (no character, or a control character)
    if (u[0] < 0x80) {
        if (u[1]) return place;                               // (a key's name: "UIKeyInputUpArrow")
        int c = u[0] | 0x20;
        if (c >= 'a' && c <= 'z') return MSBD_COMMAND_KEY(c);
        if (!letters) return place;
        // (signs that layouts of another script have on a letter's key: Hebrew / and ', Greek ;, Bulgarian ,)
        if (place == MSBD_COMMAND_KEY('q') && (u[0] == '/' || u[0] == ';' || u[0] == ',')) return place;
        if (place == MSBD_COMMAND_KEY('w') && u[0] == '\'') return place;
        switch (u[0]) {   // (as HID usages number a US keyboard's)
            case '-': return 0x2D; case '=': return 0x2E; case '[': return 0x2F; case ']': return 0x30; case ',': return 0x36; case '.': return 0x37; case '/': return 0x38;
        }
        return 0;
    }
    if (u[0] <= 0xC9) {                                       // (up to U+027F: Latin letters with a mark, and signs)
        if (u[0] == 0xC4 && (u[1] == 0xB0 || u[1] == 0xB1)) return MSBD_COMMAND_KEY('i');   // (Turkish: the key beside U types a dotless i)
        return letters ? 0 : place;
    }
    return place;
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#include <objc/message.h>
// The same for a key press's UIKey, asked only with Command held: every other key goes by its place, as before.
static inline long MSBDCommandKeyOf(id key, long place, BOOL command) {
    SEL s = NSSelectorFromString(@"charactersIgnoringModifiers");
    if (!command || ![key respondsToSelector:s]) return place;
    NSString *plain = ((id (*)(id, SEL))objc_msgSend)(key, s);
    return MSBDCommandKey(place, [plain isKindOfClass:[NSString class]] ? plain.UTF8String : NULL);
}
#endif
#endif
