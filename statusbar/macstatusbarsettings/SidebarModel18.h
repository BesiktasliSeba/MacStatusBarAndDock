// SidebarModel18.h -- iPadOS 18's Settings: which of Apple's rows are in which section of the sidebar, by Apple's own names for them ("bluetooth",
// "general"), read from Settings' list model (SidebarModel18.m). For our rows' places in the sidebar (SidebarRows18.x, common/SidebarRows18.h).
#pragma once
#import <Foundation/Foundation.h>
// Before Settings makes its list model (constructor): the way to the model is kept from here on. NO: this Settings is not as expected.
__attribute__((visibility("hidden"))) BOOL MSBDSM18Start(void);
// The sections that have rows, top to bottom, each as its rows' names. nil: not readable (nothing is guessed). Main thread.
__attribute__((visibility("hidden"))) NSArray<NSArray<NSString *> *> *MSBDSM18Sections(void);
// Why it is not readable, in a few words (debug log).
__attribute__((visibility("hidden"))) NSString *MSBDSM18Why(void);
