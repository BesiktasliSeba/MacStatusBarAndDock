// Lang9.h (MacStatusBar&Dock's Calculator, iPadOS 15-17): the shared sources look their texts up with L9(@"English"). The iOS 9 port's
// build translates them (its own Lang9); this Calculator shows English, as the tweak's other texts.
#pragma once
#import <Foundation/Foundation.h>
static inline NSString *L9(NSString *english) { return english; }
