// webengine-gen.m -- Web Apps WA3 (R1), Mac only: what our package knows of the pinned engine, made from Reynard's official tipa with
// common/WebEngine.h's own code (the zip reader and the Mach-O code identity the root tool uses on the iPad).
//   webengine-gen <tipa> <out dir>            unpacks the tipa's engine part into a temporary folder, writes <out>/engine-<tag>.sha256 (every file)
//                                             and <out>/engine-<tag>.codeid (every Mach-O), prints the counts; refuses a tipa that is not the pin
//   webengine-gen --check <tipa> <dir>        unpacks again WITH <dir>'s manifest (every file checked as the iPad checks it) and compares both
//                                             files with what the tipa gives now (tools/test-webengine.sh, when the tipa is on this Mac)
#import <Foundation/Foundation.h>
#include "../common/WebEngine.h"

static NSString *Lines(NSDictionary<NSString *, NSString *> *m) {
    NSMutableString *s = [NSMutableString string];
    for (NSString *k in [m.allKeys sortedArrayUsingSelector:@selector(compare:)]) [s appendFormat:@"%@  ./%@\n", m[k], k];
    return s;
}
int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL check = argc == 4 && strcmp(argv[1], "--check") == 0;
        if (!check && argc != 3) { fprintf(stderr, "usage: webengine-gen [--check] <tipa> <dir>\n"); return 2; }
        const char *tipa = argv[check ? 2 : 1];
        NSString *outDir = @(argv[check ? 3 : 2]);
        char sha[65];
        if (!MSBDSHA256File(tipa, sha) || strcmp(sha, kMSBDWebEngineSHA256) != 0) { fprintf(stderr, "FAIL the tipa is not the pinned engine (%s)\n", sha); return 1; }
        NSString *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"webengine-gen.%d", getpid()]];
        mkdir(tmp.fileSystemRepresentation, 0755);
        NSString *why = nil;
        NSDictionary *manifest = nil;
        NSString *mPath = [outDir stringByAppendingPathComponent:@"engine-" kMSBDWebEngineTag ".sha256"], *cPath = [outDir stringByAppendingPathComponent:@"engine-" kMSBDWebEngineTag ".codeid"];
        if (check) {
            manifest = MSBDWebEngineManifestFrom([NSString stringWithContentsOfFile:mPath encoding:NSUTF8StringEncoding error:nil], &why);
            if (!manifest) { fprintf(stderr, "FAIL %s\n", why.UTF8String); return 1; }
        }
        long n = MSBDZipExtract(tipa, kMSBDWebEngineZipPrefix, tmp.fileSystemRepresentation, manifest, nil, &why);
        int rc = 0;
        if (n < 0) { fprintf(stderr, "FAIL unpack: %s\n", why.UTF8String); rc = 1; }
        NSMutableDictionary *files = [NSMutableDictionary dictionary], *codes = [NSMutableDictionary dictionary];
        long long bytes = 0;
        NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtPath:tmp];
        for (NSString *rel in en) {
            if (rc) break;
            if ([en.fileAttributes[NSFileType] isEqual:NSFileTypeDirectory]) continue;
            NSString *p = [tmp stringByAppendingPathComponent:rel];
            char h[65];
            if (!MSBDSHA256File(p.fileSystemRepresentation, h)) { rc = 1; break; }
            files[rel] = @(h);
            bytes += [en.fileAttributes[NSFileSize] longLongValue];
            if (MSBDIsMachO(p.fileSystemRepresentation) == 1) {
                char c[65];
                if (!MSBDMachOCodeID(p.fileSystemRepresentation, c)) { fprintf(stderr, "FAIL code identity of %s\n", rel.UTF8String); rc = 1; break; }
                codes[rel] = @(c);
            }
        }
        [[NSFileManager defaultManager] removeItemAtPath:tmp error:nil];
        if (rc) return rc;
        if ((long)files.count != n || files.count != kMSBDWebEngineFileCount || bytes != kMSBDWebEngineUnpackedBytes) {
            fprintf(stderr, "FAIL the engine has %lu files / %lld bytes (pin: %lu / %lld)\n", (unsigned long)files.count, bytes, (unsigned long)kMSBDWebEngineFileCount, kMSBDWebEngineUnpackedBytes);
            return 1;
        }
        if (check) {
            NSString *have = [NSString stringWithContentsOfFile:cPath encoding:NSUTF8StringEncoding error:nil];
            NSDictionary *haveCodes = MSBDWebEngineManifestFrom(have, &why);
            if (![haveCodes isEqual:codes]) { fprintf(stderr, "FAIL %s does not match the tipa's Mach-O files\n", cPath.UTF8String); return 1; }
            if (![manifest isEqual:files]) { fprintf(stderr, "FAIL %s does not match the tipa\n", mPath.UTF8String); return 1; }
            printf("PASS the tipa unpacks with every file checked (%lu files, %lld bytes); %lu code identities match\n", (unsigned long)files.count, bytes, (unsigned long)codes.count);
            return 0;
        }
        if (![Lines(files) writeToFile:mPath atomically:YES encoding:NSUTF8StringEncoding error:nil] || ![Lines(codes) writeToFile:cPath atomically:YES encoding:NSUTF8StringEncoding error:nil]) return 1;
        printf("wrote %s (%lu files, %lld bytes) and %s (%lu Mach-O)\n", mPath.UTF8String, (unsigned long)files.count, bytes, cPath.UTF8String, (unsigned long)codes.count);
        return 0;
    }
}
