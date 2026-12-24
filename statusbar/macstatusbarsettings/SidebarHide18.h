// SidebarHide18.h -- iPadOS 18's Settings: one row of a list without room (SidebarHide18.m): Apple's row of the sidebar whose page one of ours shows
// (SidebarRows18.x, brief 0478b).
#pragma once
#import <UIKit/UIKit.h>
typedef struct { NSInteger section, item, count; } MSBDSH18Row;   // (count: the rows of its section; section NSNotFound: no row)
#define MSBDSH18_NONE ((MSBDSH18Row){NSNotFound, 0, 0})
// Hooks UIKit's compositional layout (`hook`: puts make(was) in the place of c's sel). `which` is asked on every layout call: the row of that layout
// that takes no room now. NO: a call is not there with the types expected, and nothing is hooked. Main thread.
__attribute__((visibility("hidden"))) BOOL MSBDSH18Start(void (*hook)(Class c, SEL sel, id (^make)(IMP *was)), MSBDSH18Row (*which)(UICollectionViewLayout *layout));
// Can the rows beside it take over a card's round corners (the row is the first or the last of its card)? Not on 18.5, whose UIKit has no such call for
// others (macOS 15's has): a card's first or last row keeps its room there. Apple's Multitasking & Gestures is neither.
__attribute__((visibility("hidden"))) BOOL MSBDSH18Corners(void);
