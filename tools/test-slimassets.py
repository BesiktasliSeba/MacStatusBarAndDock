#!/usr/bin/env python3
# test-slimassets.py <old.car> <new.car> <names left out, one a line> -- the new catalog read with a reader of its own (nothing of slim-assets.py):
# its blocks, its trees (each leaf's copies of its keys too: readers look a picture up in those), the names gone, and every record that stays the
# old one's, or its SVG stored plain = what the system's own decoder makes of the old one's. (1.9.5.3) A picture at 3x that is there at 2x too is
# gone, with the sheets only those were cut out of; a name's bitmap key says the scales it has. Prints one line per problem; exit 1 with any.
import collections, ctypes, struct, sys

def car(path):
    d = open(path, "rb").read()
    magic, ver, top, ioff, ilen, voff, vlen = struct.unpack_from(">8sIIIIII", d)
    n, = struct.unpack_from(">I", d, ioff)
    idx = [struct.unpack_from(">II", d, ioff + 4 + 8 * i) for i in range(n)]
    bad = []
    if magic != b"BOMStore" or ver != 1 or top != n - 1 or ioff + ilen != len(d):
        bad.append("the store's header or index is not as a reader expects (highest block %d, index of %d)" % (top, n))
    end = 512
    for a, l in sorted(x for x in idx if x[1]):
        if a < end or a % 16 or a + l > min(ioff, voff):
            bad.append("the block at %d overlaps, is not aligned or lies outside" % a); break
        end = a + l
    blk = lambda i: d[idx[i][0]:idx[i][0] + idx[i][1]]
    names, p = {}, voff + 4
    for _ in range(struct.unpack_from(">I", d, voff)[0]):
        b, l = struct.unpack_from(">IB", d, p); names[d[p + 5:p + 5 + l].decode()] = b; p += 5 + l
    trees = {}
    for name, b in names.items():
        t = blk(b)
        if t[:4] != b"tree":
            continue
        _, _, root, _, count, inline, ks = struct.unpack_from(">4sIIIIBI", t)
        ks, rows, prev, order = 0 if ks == 0xffffffff else ks, [], 0, []
        def walk(i):
            x = blk(i); leaf, c = struct.unpack_from(">HH", x)
            es = [struct.unpack_from(">II", x, 12 + 8 * j) for j in range(c)]
            if not c:
                bad.append("%s: an empty node" % name)
            for j, (_, k) in enumerate(es):
                if ks and x[16 + 8 * c + ks * j:16 + 8 * c + ks * (j + 1)] != blk(k):
                    bad.append("%s: a node's copy of a key is not the key" % name); break
            if leaf:
                order.append(i); rows.extend((k if inline else blk(k), blk(v)) for v, k in es)
            else:
                for v, _ in es: walk(v)
                last, = struct.unpack_from(">I", x, 12 + 8 * c)
                if last: walk(last)
        walk(root)
        links = [struct.unpack_from(">II", blk(i), 4) for i in order]
        if links != [(order[j + 1] if j + 1 < len(order) else 0, order[j - 1] if j else 0) for j in range(len(order))]:
            bad.append("%s: its leaves are not linked in order" % name)
        if count != len(rows):
            bad.append("%s: says %d entries, has %d" % (name, count, len(rows)))
        trees[name] = rows
    h = blk(names["CARHEADER"])
    if struct.unpack_from("<I", h, 16)[0] != len(trees["RENDITIONS"]):
        bad.append("the catalog's header says %d renditions, there are %d" % (struct.unpack_from("<I", h, 16)[0], len(trees["RENDITIONS"])))
    k = blk(names["KEYFORMAT"]); parts = struct.unpack_from("<%dI" % struct.unpack_from("<I", k, 8)[0], k, 12); at = parts.index(17)
    ids = {}
    for key, v in trees["FACETKEYS"]:
        ids[key.decode()] = dict(struct.unpack_from("<HH", v, 6 + 4 * j) for j in range(struct.unpack_from("<H", v, 4)[0]))[17]
    others = {n: blk(b) for n, b in names.items() if blk(b)[:4] != b"tree" and n != "CARHEADER"}
    return bad, trees, ids, parts, others, h[:16] + h[20:]

def system_decoder():
    try:
        f = ctypes.CDLL("/usr/lib/libcompression.dylib").compression_decode_buffer
    except (OSError, AttributeError):
        return None
    f.restype = ctypes.c_size_t
    def dec(b, n):
        o = ctypes.create_string_buffer(n + 64)
        got = f(o, ctypes.c_size_t(n + 64), b, ctypes.c_size_t(len(b)), None, 0x801)
        return o.raw[:got]
    return dec

def payload(csi):
    at = 184 + struct.unpack_from("<I", csi, 168)[0]
    return at, struct.unpack_from("<4sII", csi, at), csi[at + 12:]

old, new, out = sys.argv[1], sys.argv[2], set(open(sys.argv[3]).read().split())
b0, t0, id0, parts, o0, h0 = car(old)
b1, t1, id1, _, o1, h1 = car(new)
at, sc = parts.index(17), parts.index(12)
bad = ["(the old catalog) " + x for x in b0] + b1
if set(id1) != set(id0) - out or not out <= set(id0) or any(id1[n] != id0[n] for n in id1):
    bad.append("the names are not the old ones without the list")
gone = {id0[n] for n in out if n in id0}
if o0 != o1 or h0 != h1 or t0["APPEARANCEKEYS"] != t1["APPEARANCEKEYS"]:
    bad.append("something besides the names and the symbols changed")
key = lambda k: struct.unpack_from("<%dH" % len(parts), k)
masks = collections.Counter()   # (which scales each name has now, from the records themselves)
for k, _ in t1["RENDITIONS"]:
    masks[key(k)[at]] |= 1 << key(k)[sc]
w = 16 + 4 * sc
if [(k, v[:w] + v[w + 4:]) for k, v in t0["BITMAPKEYS"] if k not in gone] != [(k, v[:w] + v[w + 4:]) for k, v in t1["BITMAPKEYS"]]:
    bad.append("the bitmap keys are not the old ones without the list's")
if any(struct.unpack_from("<I", v, w)[0] != masks[k] for k, v in t1["BITMAPKEYS"]):
    bad.append("a bitmap key does not say the scales its name has")
KIND = lambda v: {1003: "cut", 1004: "sheet"}.get(struct.unpack_from("<H", v, 36)[0], "other")
stay = [(key(k), KIND(v), k, v) for k, v in t0["RENDITIONS"] if key(k)[at] not in gone]
cuts = {k for k, kind, _, _ in stay if kind == "cut"}
double = lambda k: k[:sc] + (2,) + k[sc + 1:]
stay = [x for x in stay if x[1] != "cut" or x[0][sc] != 3 or double(x[0]) not in cuts]
def sheet_of(v):   # (the sheet a picture is cut out of: the last list in its link record, pairs of part and value up to a pair of zeros)
    p = v.index(b"KLNI", 184) + 30; d = {}
    while v[p:p + 4] != bytes(4):
        a, x = struct.unpack_from("<HH", v, p); d[a] = x; p += 4
    return tuple(d.get(a, 0) for a in parts)
used = {sheet_of(v) for _, kind, _, v in stay if kind == "cut"}
stay = [x for x in stay if x[1] != "sheet" or x[0] in used]
if not used or not used <= {x[0] for x in stay if x[1] == "sheet"} or {x[0][sc] for x in stay if x[1] != "other"} != {1, 2}:
    bad.append("(the old catalog) its pictures and sheets are not as this test reads them")
keep = [(k, v) for _, _, k, v in stay]
dec, plain, packed, wrong = system_decoder(), 0, 0, collections.Counter()
if [k for k, _ in keep] != [k for k, _ in t1["RENDITIONS"]]:
    bad.append("the pictures that stay are not the old ones in their order")
else:
    for (_, a), (_, b) in zip(keep, t1["RENDITIONS"]):
        if a == b:
            continue
        if a[24:28] != b" GVS" or b[24:28] != b" GVS":
            wrong["a picture that is no symbol changed"] += 1; continue
        (p, (_, f0, n0), x), (q, (tag, f1, n1), y) = payload(a), payload(b)
        if a[:180] != b[:180] or a[184:p] != b[184:q] or tag != b"DWAR" or f0 != 1 or f1 != 0 or n1 != len(y) or struct.unpack_from("<I", b, 180)[0] != len(b) - q:
            wrong["a symbol's record is not the old one with its SVG plain"] += 1
        elif dec and dec(x, struct.unpack_from("<I", x, 4)[0]) != y:
            wrong["a symbol's SVG is not what the system decodes"] += 1
        plain += 1; packed += len(y) - len(x)
bad += ["%s (%d)" % x for x in wrong.items()]
if not plain:
    bad.append("no symbol was stored plain")
for x in bad:
    print("FAIL  " + x)
if not bad:
    print("PASS  %d names and %d pictures left out, %d stay: %d symbols plain%s, the rest byte for byte" % (
        len(out), len(t0["RENDITIONS"]) - len(keep), len(keep), plain, " (= the system's own decoder)" if dec else ""))
sys.exit(1 if bad else 0)
