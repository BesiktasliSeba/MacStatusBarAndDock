// test-ethernetfix.m -- Mac test of EthernetFix.x's zero-poll bundle observer (1.8.9.3).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <pthread.h>
#include <stdio.h>

static int gInitCount = 0;
static int gObserverCalls = 0;
static void MLog(NSString *line) { (void)line; }

#include ETHERNET_INC

static int fails = 0;
static void Check(int ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) fails = 1;
}

static void RegisterObserverFromCtor(void) {
    EthernetInstallDetailFixIfLoaded();
    pthread_mutex_lock(&gEthernetDetailLock);
    if (!gEthernetDetailInstalled && !gEthernetBundleObserver) {
        gEthernetBundleObserver = [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            (void)note;
            gObserverCalls++;
            EthernetInstallDetailFixIfLoaded();
        }];
    }
    pthread_mutex_unlock(&gEthernetDetailLock);
}

int main(void) {
    @autoreleasepool {
        RegisterObserverFromCtor();
        Check(gInitCount == 0 && !gEthernetDetailInstalled, "before Ethernet plugin loads: EthernetDetailFix is not installed");
        Check(gEthernetBundleObserver != nil, "before Ethernet plugin loads: NSBundleDidLoadNotification observer is active");

        [[NSNotificationCenter defaultCenter] postNotificationName:NSBundleDidLoadNotification object:nil];
        Check(gInitCount == 0 && gObserverCalls == 1 && !gEthernetDetailInstalled && gEthernetBundleObserver != nil,
              "unrelated bundle load: hook not installed yet, observer kept");

        Class c = objc_allocateClassPair([NSObject class], "AppleEthernetSettingsController", 0);
        objc_registerClassPair(c);
        [[NSNotificationCenter defaultCenter] postNotificationName:NSBundleDidLoadNotification object:nil];
        Check(gInitCount == 1 && gObserverCalls == 2 && gEthernetDetailInstalled, "Ethernet bundle load: EthernetDetailFix installed synchronously");
        Check(gEthernetBundleObserver == nil, "after install: NSBundleDidLoadNotification observer reference cleared");

        [[NSNotificationCenter defaultCenter] postNotificationName:NSBundleDidLoadNotification object:nil];
        EthernetInstallDetailFixIfLoaded();
        Check(gInitCount == 1 && gObserverCalls == 2, "subsequent bundle loads and row taps: observer removed from NSNotificationCenter and never initialized twice");
    }
    return fails ? 1 : 0;
}
