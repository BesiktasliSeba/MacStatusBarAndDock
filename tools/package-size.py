#!/usr/bin/env python3
# package-size.py <deb> [--limit <bytes>] -- the release's size limit (1.9.2, 429). The package grew from 4 to 10.8 MB with Web Apps in 1.9.0 and
# nobody saw it until an upload page refused the file (10 MB is the usual limit of one). tools/verify-release.sh runs this: above the limit the
# release is a NO-GO and the largest files are named, each with its own compressed size (about what taking it out would save).
# Raising LIMIT is a decision about every user's download: find what grew first.
# Prints the size and ends with "SIZE: GO" (exit 0) or "SIZE: NO-GO" (exit 1; 2: the package can't be read).
import io, lzma, os, sys, tarfile

LIMIT = 9900000
AIM = 9000000       # (what 1.9.2 was brought under; between the two it is only said)
TOP = 15

def members(deb):
    if deb[:8] != b"!<arch>\n":
        raise ValueError("not a .deb")
    p = 8
    while p + 60 <= len(deb):
        name, size = deb[p:p + 16].decode("ascii").strip().rstrip("/"), int(deb[p + 48:p + 58])
        yield name, deb[p + 60:p + 60 + size]
        p += 60 + size + size % 2

def largest(deb):
    for name, data in members(deb):
        if not name.startswith("data.tar"):
            continue
        raw = lzma.decompress(data) if name.endswith((".lzma", ".xz")) else data
        rows = []
        with tarfile.open(fileobj=io.BytesIO(raw), mode="r:*") as t:
            for m in t:
                if m.isfile():
                    b = t.extractfile(m).read()
                    rows.append((len(lzma.compress(b, preset=1)), len(b), m.name.lstrip("./")))
        return sorted(rows, reverse=True)[:TOP]
    raise ValueError("no data.tar in it")

def main():
    a = sys.argv[1:]
    limit = LIMIT
    if len(a) == 3 and a[1] == "--limit":
        limit = int(a[2])
    elif len(a) != 1:
        print("usage: package-size.py <deb> [--limit <bytes>]", file=sys.stderr)
        return 2
    try:
        deb = open(a[0], "rb").read()
        size = len(deb)
        names = [n for n, _ in members(deb)]
        if not any(n.startswith("data.tar") for n in names):
            raise ValueError("no data.tar in it")
        if size <= limit:
            print("%d bytes, %d under the limit of %d%s" % (size, limit - size, limit, "" if size <= AIM or limit != LIMIT else " (over the %d it should stay under)" % AIM))
            print("SIZE: GO")
            return 0
        print("%d bytes, %d OVER the limit of %d. The largest files (compressed on their own / as installed):" % (size, size - limit, limit))
        for c, n, name in largest(deb):
            print("  %9d %9d  %s" % (c, n, name))
        print("SIZE: NO-GO")
        return 1
    except (OSError, ValueError, lzma.LZMAError, tarfile.TarError) as e:
        print("package-size: %s: %s" % (os.path.basename(a[0]), e))
        print("SIZE: NO-GO")
        return 2

sys.exit(main())
