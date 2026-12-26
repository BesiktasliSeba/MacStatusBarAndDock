// StateWriter.h -- a state kept in a file of ours (the desktops, the windows' places, Stage Manager's layouts), written on its own queue, and tried again when that
// failed (645, 647, 651). With the storage full nothing was in the file and nobody asked again: the state counted as written, the next save of the same one was
// left out, and at the next respring the old one came back, also long after there was room. stillLast (main thread): NO once a newer state is on its way.
#pragma once
#import <Foundation/Foundation.h>
#ifndef MSBD_STATE_RETRY
#define MSBD_STATE_RETRY 20.0   // (s)
#endif
static void MSBDStateWrite(dispatch_queue_t writer, NSDictionary *state, NSString *path, BOOL (^stillLast)(void)) __attribute__((unused));
static void MSBDStateWrite(dispatch_queue_t writer, NSDictionary *state, NSString *path, BOOL (^stillLast)(void)) {
    dispatch_async(writer, ^{
        if ([state writeToFile:path atomically:YES]) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_STATE_RETRY * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (stillLast()) MSBDStateWrite(writer, state, path, stillLast); });
    });
}
