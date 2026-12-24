// DockRecord.h -- is the Dock's layout record the one we know (1.9.5)? -[SBFloatingDockView getMetrics:forBounds:] fills a record its caller hands it.
// The Dock part hands SpringBoard a record of its own (DMDockMetrics, dock/Dock.x) and changes numbers in SpringBoard's: with a longer record
// SpringBoard writes past the end of ours, and the Home Screen crashes at the first Dock layout. iPadOS 15 to 18: 26 numbers. 26.0.1: 42, in another
// order (read from Apple's file, 494). So the Dock part asks before it hooks anything: the method's own type against ours, never the version.
#pragma once
#import <objc/runtime.h>
#include <stdlib.h>
#include <string.h>

// dockView: SpringBoard's Dock view class; ours: @encode(DMDockMetrics *). NO too for a missing class or method, or an unreadable type.
static inline BOOL MSBDDockRecordKnown(Class dockView, const char *ours) {
    Method m = dockView ? class_getInstanceMethod(dockView, sel_registerName("getMetrics:forBounds:")) : NULL;
    if (!m || !ours || method_getNumberOfArguments(m) != 4) return NO;
    char *theirs = method_copyArgumentType(m, 2);
    BOOL same = theirs && !strcmp(theirs, ours);
    free(theirs);
    return same;
}
