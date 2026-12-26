// Composing.h -- an input method (Chinese, Japanese) puts a word together: its marked text. Esc takes the word back, Return and the arrows choose one: they are
// its keys then, never ours (696). Every place of ours that takes one of these keys ahead of a text field asks here first. Main thread.
#pragma once
#import <UIKit/UIKit.h>

static inline BOOL MSBDComposing(id input) {   // (input: a text field, a search field, a text view)
    return [input respondsToSelector:@selector(markedTextRange)] && ((id<UITextInput>)input).markedTextRange != nil;
}
// The text input that has the typing in this process, in a key window (leftOut: one that does not count; nil: any).
static inline UIResponder *MSBDTypingInput(BOOL (^leftOut)(UIResponder *)) {
    SEL fr = NSSelectorFromString(@"firstResponder");
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (w.hidden || !w.isKeyWindow || ![w respondsToSelector:fr]) continue;
            IMP get = [w methodForSelector:fr];
            UIResponder *r = ((UIResponder *(*)(id, SEL))get)(w, fr);
            if ([r isKindOfClass:[UIResponder class]] && r.isFirstResponder && [r conformsToProtocol:@protocol(UITextInput)] && !(leftOut && leftOut(r))) return r;
        }
    }
    return nil;
}
static inline BOOL MSBDComposingNow(void) { return MSBDTypingInput(^BOOL(UIResponder *r) { return !MSBDComposing(r); }) != nil; }
