// Ext15OwnWindows.h -- our own windows (Finder, TextEdit, Activity Monitor) and the desktop's icons on the iPadOS 15 desktop on an external display (part of
// statusbar/Ext15Desktop.m: included by that file only, after everything it uses).
// Does a window or the desktop of ours take this event (XLayerTakes)? None is on that display: no.
static BOOL XOwnWindowsTake(__unused int kind, __unused CGPoint p, __unused id event) { return NO; }
// The desktop came into sight, or is no longer (a lock, an unplug, a rebuild, the switch).
static void XOwnWindowsParts(__unused BOOL up, __unused NSString *why) {}
