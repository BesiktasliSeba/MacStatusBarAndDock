// SidebarModel18.m -- iPadOS 18's Settings: Apple's rows of the sidebar by section, by their own names (SidebarModel18.h; brief 0478).
// The sidebar is a SwiftUI List: its cells carry no identifier unless an accessibility feature is on, and a section's number is not fixed (a signed-out
// account, "Finish setting up", headphones, a supervised iPad each add one). Settings' own list model says what is in it: sections, each with
// its items, each with a case of the enum PrimarySettingsListItemIdentifier ("bluetooth", "general", "accessibility").
// The way there, all of it read only, by name and checked at each step (anything else: nil, and our rows go to the end of the sidebar as before):
//   GeneralSettingsListItemProvider (an NSObject; makes the General row; kept, weakly, as Settings makes it) .invalidator = PrimarySettingsListModel
//   ._cachedDataModel = PrimarySettingsListDataModelSnapshot? .sections[] = PrimarySettingsListSectionModel .items[] = PrimarySettingsListItemModel .id
// Class fields: the Objective-C runtime's ivars. Struct fields: the Swift type's own descriptor (names, offsets: the stable Swift 5 layout of types).
// A row's name: the Swift runtime's swift_EnumCaseName. Nothing else of a row is read (no title, no account, no network).
#import "SidebarModel18.h"
#import <objc/runtime.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <ptrauth.h>
#import <string.h>

static NSString *gWhy = @"not asked yet";
static NSHashTable *gProviders;   // (weak)
#define SM_MODEL "_TtC11SettingsApp24PrimarySettingsListModel"
#define SM_GENERAL "_TtC11SettingsApp31GeneralSettingsListItemProvider"

// ---- reading (a bad address is a failed read, never a crash) ----
extern kern_return_t mach_vm_read_overwrite(vm_map_t, mach_vm_address_t, mach_vm_size_t, mach_vm_address_t, mach_vm_size_t *);
static BOOL Rd(uintptr_t p, void *out, size_t n) {
    mach_vm_size_t got = 0;
    return p >= 0x4000 && mach_vm_read_overwrite(mach_task_self(), p, n, (mach_vm_address_t)out, &got) == KERN_SUCCESS && got == n;
}
static uintptr_t Word(uintptr_t p) { uintptr_t v = 0; return Rd(p, &v, sizeof(v)) ? v : 0; }
static uint32_t Half(uintptr_t p) { uint32_t v = 0; return Rd(p, &v, sizeof(v)) ? v : 0; }
static uintptr_t Bare(uintptr_t v) { return (uintptr_t)ptrauth_strip((void *)v, ptrauth_key_process_independent_data); }
static uintptr_t Rel(uintptr_t p) { int32_t r = 0; return Rd(p, &r, sizeof(r)) && r ? p + (intptr_t)r : 0; }   // (a relative pointer)
static BOOL Named(uintptr_t p, const char *want) { char b[64] = {0}; size_t n = strlen(want) + 1; return p && n <= sizeof(b) && Rd(p, b, n) && memcmp(b, want, n) == 0; }

// ---- the Swift types ----
typedef struct { uintptr_t type; uint32_t size, stride; } STy;
// A type of Settings by its mangled name; its descriptor has to say the short name too.
static BOOL TypeNamed(const char *mangled, const char *name, uintptr_t kind, STy *out) {
    static const void *(*byName)(const char *, size_t, const void *, const void *const *);
    if (!byName) byName = dlsym(RTLD_DEFAULT, "swift_getTypeByMangledNameInContext");
    uintptr_t t = byName ? (uintptr_t)byName(mangled, strlen(mangled), NULL, NULL) : 0;
    if (!t || Word(t) != kind) return NO;
    uintptr_t d = Bare(Word(t + 8)), w = Bare(Word(t - 8));   // (descriptor; value witnesses: size, stride)
    if (!d || !w || !Named(Rel(d + 8), name)) return NO;
    uintptr_t size = Word(w + 64), stride = Word(w + 72);
    if (!size || size > 4096 || stride < size || stride > 4096) return NO;
    *out = (STy){ t, (uint32_t)size, (uint32_t)stride };
    return YES;
}
// A struct's field by its name: where it is in the struct.
static BOOL Field(STy t, const char *name, size_t need, uint32_t *off) {
    uintptr_t d = Bare(Word(t.type + 8)), f = d ? Rel(d + 16) : 0;
    uint32_t n = Half(d + 20), at = Half(d + 24);
    if (!f || !n || n > 64 || !at || at > 64 || Half(f + 12) != n || (Half(f + 8) >> 16) != 12) return NO;   // (field records of 12 bytes, as many as fields)
    for (uint32_t i = 0; i < n; i++) if (Named(Rel(f + 16 + 12 * i + 8), name)) {
        uint32_t o = Half(t.type + 8 * (uintptr_t)at + 4 * i);
        if (o + need > t.size) return NO;
        *off = o;
        return YES;
    }
    return NO;
}
static BOOL Ready(STy *sec, STy *item, STy *ident, uint32_t *items, uint32_t *itemID) {   // (once: the types do not change)
    static int state = 0;
    static STy s, i, d;
    static uint32_t oi, od;
    if (!state) {
        state = -1;
        if (TypeNamed("11SettingsApp31PrimarySettingsListSectionModelV", "PrimarySettingsListSectionModel", 0x200, &s)
            && TypeNamed("11SettingsApp28PrimarySettingsListItemModelV", "PrimarySettingsListItemModel", 0x200, &i)
            && TypeNamed("11SettingsApp33PrimarySettingsListItemIdentifierO", "PrimarySettingsListItemIdentifier", 0x201, &d)
            && Field(s, "items", 8, &oi) && Field(i, "id", d.size, &od)) state = 1;
    }
    *sec = s; *item = i; *ident = d; *items = oi; *itemID = od;
    return state == 1;
}
// A Swift array's elements: where they start, how many (native arrays: a header of 32 bytes, count at 16).
static BOOL Elements(uintptr_t array, uintptr_t max, uintptr_t *first, uintptr_t *count) {
    if (!array || (array & 7) || array >> 56) return NO;
    uintptr_t n = 0;
    if (!Rd(array + 16, &n, sizeof(n)) || n > max) return NO;
    *first = array + 32; *count = n;
    return YES;
}

static NSArray *Providers(void) { @synchronized (NSProcessInfo.processInfo) { return gProviders.allObjects; } }
static uintptr_t Snapshot(NSArray *providers) {   // (the model's sections array; 0: none)
    for (id p in providers) {
        Ivar iv = class_getInstanceVariable(object_getClass(p), "invalidator");
        if (!iv || (size_t)ivar_getOffset(iv) + 8 > class_getInstanceSize(object_getClass(p))) { gWhy = @"no invalidator field"; continue; }
        uintptr_t model = Word((uintptr_t)(__bridge void *)p + (uintptr_t)ivar_getOffset(iv));
        Class want = objc_getClass(SM_MODEL);
        if (!model || (model & 7) || model >> 48 || !Word(model) || !want || object_getClass((__bridge id)(void *)model) != want) { gWhy = @"the invalidator is not the list model"; continue; }
        Ivar cached = class_getInstanceVariable(want, "_cachedDataModel");
        if (!cached || (size_t)ivar_getOffset(cached) + 8 > class_getInstanceSize(want)) { gWhy = @"no _cachedDataModel field"; continue; }
        uintptr_t sections = Word(model + (uintptr_t)ivar_getOffset(cached));
        if (sections) return sections;
        gWhy = @"the model has no list yet";
    }
    return 0;
}
NSArray<NSArray<NSString *> *> *MSBDSM18Sections(void) {
    NSArray *providers = [NSThread isMainThread] ? Providers() : nil;
    if (!providers.count) { gWhy = @"no General row provider seen"; return nil; }
    static const char *(*caseName)(uintptr_t, uintptr_t);
    if (!caseName) caseName = dlsym(RTLD_DEFAULT, "swift_EnumCaseName");
    STy sec, item, ident; uint32_t oItems, oID;
    if (!caseName || !Ready(&sec, &item, &ident, &oItems, &oID)) { gWhy = @"the model's types are not as expected"; return nil; }
    uintptr_t first = 0, n = 0, sections = Snapshot(providers);
    if (!sections) return nil;
    if (!Elements(sections, 64, &first, &n) || !n) { gWhy = @"no sections"; return nil; }
    NSMutableArray *out = [NSMutableArray array];
    for (uintptr_t s = 0; s < n; s++) {
        uintptr_t f = 0, c = 0;
        if (!Elements(Word(first + s * sec.stride + oItems), 256, &f, &c)) { gWhy = @"a section's items are not readable"; return nil; }
        NSMutableArray *names = [NSMutableArray array];
        for (uintptr_t i = 0; i < c; i++) {
            uintptr_t at = f + i * item.stride + oID;
            uint8_t probe[256];
            if (ident.size > sizeof(probe) || !Rd(at, probe, ident.size)) { gWhy = @"an item is not readable"; return nil; }
            const char *cn = caseName(at, ident.type);
            [names addObject:cn ? [NSString stringWithUTF8String:cn] ?: @"?" : @"?"];
        }
        if (names.count) [out addObject:names];   // (an empty section is not in the list)
    }
    gWhy = @"read";
    return out;
}
NSString *MSBDSM18Why(void) { return gWhy; }

BOOL MSBDSM18Start(void) {
    Class c = objc_getClass(SM_GENERAL);
    SEL sel = @selector(allocWithZone:);
    Method m = c ? class_getClassMethod(c, sel) : NULL;
    if (!m || !objc_getClass(SM_MODEL)) { gWhy = @"no such provider or model class"; return NO; }
    IMP was = method_getImplementation(m);
    gProviders = [NSHashTable hashTableWithOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsObjectPointerPersonality];
    IMP ours = imp_implementationWithBlock(^void *(Class me, void *zone) {   // (void *: the new object goes to the caller as it came, its one reference with it)
        void *o = ((void *(*)(Class, SEL, void *))was)(me, sel, zone);
        if (o) @synchronized (NSProcessInfo.processInfo) { [gProviders addObject:(__bridge id)o]; }
        return o;
    });
    return class_addMethod(object_getClass(c), sel, ours, method_getTypeEncoding(m));   // (its own method, over the one it inherits: no other class changed)
}
