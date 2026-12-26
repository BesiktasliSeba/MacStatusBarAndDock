#!/usr/bin/env python3
# slim-assets.py -- 1.9.2 (429): the web app template's Assets.car without what a web app never shows, and with its symbols stored plain.
# The app layer brings Reynard's whole asset catalog: its app icon at 1024 px in six copies, pictures of browser pages that site mode does not
# have, symbols no source file names. The pictures a web app does show stay exactly as they are: nothing is drawn again, scaled or left coarser.
#   slim-assets.py <in.car> <out.car> <unused-assets.txt>              (stage-webapps.py calls slim() itself)
#   slim-assets.py --check-source <fork>/browser <unused-assets.txt>   after a re-pin: does each line of the list still hold?
# Three steps, all on the catalog's own records (a BOM store: numbered blocks, trees of key -> value):
#   1. every name in the list goes: its renditions, its name entry, its bitmap key entry. A name the catalog lacks is an error.
#   2. each vector symbol whose SVG is stored LZVN compressed is stored plain, as Xcode itself stores the ones that do not get smaller (flag 0 in
#      the 'RAWD' record): the same SVG text, which the package's own compression packs better than 2,500 small pieces compressed before.
#   3. (1.9.5.3) the pictures at 3x go, with their sheets: only iPhones draw at 3x. Those at 2x (iPads) and 1x (some displays) stay, both are used: they
#      are the symbols' ready-drawn copies in their standard size. One without a 2x twin stays.
# Python 3 standard library only, no Apple tool: every build slot makes the same bytes.
import os, re, struct, sys

class Bad(Exception):
    pass

def lzvn(src, n):
    """One LZVN payload (Apple's open source lzfse: lzvn_decode_base.c) of n bytes."""
    out = bytearray()
    p = d = 0
    while True:
        if p >= len(src):
            raise Bad("LZVN: no end mark")
        op = src[p]
        hi, lo = op >> 4, op & 7
        l = m = 0
        if op == 0x06:
            break
        if op in (0x0e, 0x16):
            p += 1
            continue
        if hi == 0xf:
            if op == 0xf0:
                m = src[p + 1] + 16; p += 2
            else:
                m = op & 15; p += 1
        elif hi == 0xe:
            if op == 0xe0:
                l = src[p + 1] + 16; p += 2
            else:
                l = op & 15; p += 1
        elif hi in (0xa, 0xb):
            w = src[p + 1] | src[p + 2] << 8
            l = op >> 3 & 3; m = (lo << 2 | w & 3) + 3; d = w >> 2; p += 3
        elif hi in (0x7, 0xd) or (op < 0x40 and lo == 6):
            raise Bad("LZVN: opcode %02x" % op)
        else:
            l = op >> 6; m = (op >> 3 & 7) + 3
            if lo == 7:
                d = src[p + 1] | src[p + 2] << 8; p += 3
            elif lo == 6:
                p += 1
            else:
                d = lo << 8 | src[p + 1]; p += 2
        if l:
            out += src[p:p + l]; p += l
        if m:
            if not 0 < d <= len(out):
                raise Bad("LZVN: distance %d at %d" % (d, len(out)))
            if d >= m:
                out += out[len(out) - d:len(out) - d + m]
            else:
                for _ in range(m):
                    out.append(out[-d])
        if len(out) > n:
            raise Bad("LZVN: too long")
    if len(out) != n:
        raise Bad("LZVN: %d bytes, not %d" % (len(out), n))
    return bytes(out)

def plain_svg(csi):
    """A rendition (its record starts with 'CTSI' read backwards) with its LZVN-compressed SVG stored plain, or None when it is not one."""
    if csi[:4] != b"ISTC" or csi[24:28] != b" GVS":
        return None
    tl, = struct.unpack_from("<I", csi, 168)
    rl, = struct.unpack_from("<I", csi, 180)
    at = 184 + tl
    if at + rl != len(csi) or csi[at:at + 4] != b"DWAR":
        raise Bad("a symbol's record is not as expected")
    flag, size = struct.unpack_from("<II", csi, at + 4)
    body = csi[at + 12:]
    if size != len(body):
        raise Bad("a symbol's length is not its data's")
    if flag != 1 or body[:4] != b"bvxn":
        return None                                 # plain already, or a few in the other format: left alone
    n, k = struct.unpack_from("<II", body, 4)
    if body[12 + k:] != b"bvx$":
        raise Bad("a symbol has more than one compressed piece")
    svg = lzvn(body[12:12 + k], n)
    if not (svg.startswith(b"<?xml") and svg.rstrip().endswith(b"</svg>")):
        raise Bad("a symbol's data is not an SVG")
    return csi[:180] + struct.pack("<I", 12 + len(svg)) + csi[184:at] + struct.pack("<4sII", b"DWAR", 0, len(svg)) + svg

class Car:
    def __init__(self, data):
        magic, self.version, self.top, ioff, self.ilen, voff, vlen = struct.unpack_from(">8sIIIIII", data)
        if magic != b"BOMStore" or self.version != 1:
            raise Bad("not an asset catalog")
        self.header = data[:512]                    # (self.top: the highest block number, which readers check every number against)
        n, = struct.unpack_from(">I", data, ioff)
        idx = [struct.unpack_from(">II", data, ioff + 4 + 8 * i) for i in range(n)]
        free, = struct.unpack_from(">I", data, ioff + 4 + 8 * n)
        if free:
            raise Bad("the catalog has free ranges")
        self.order = sorted((i for i in range(n) if idx[i][1]), key=lambda i: idx[i][0])
        self.blocks = [data[a:a + l] for a, l in idx]
        self.varsraw = data[voff:voff + vlen]
        self.vars = {}
        p = 4
        for _ in range(struct.unpack_from(">I", self.varsraw)[0]):
            b, l = struct.unpack_from(">IB", self.varsraw, p)
            self.vars[self.varsraw[p + 5:p + 5 + l].decode()] = b
            p += 5 + l
        h = self.blocks[self.vars["CARHEADER"]]
        k = self.blocks[self.vars["KEYFORMAT"]]
        if h[:4] != b"RATC" or k[:4] != b"tmfk":
            raise Bad("the catalog's header is not as expected")
        self.keyformat = struct.unpack_from("<%dI" % struct.unpack_from("<I", k, 8)[0], k, 12)

    def nodes(self, name):
        """The nodes of a tree: (block number, leaf, entries [(value, key)], the last child)."""
        t = self.blocks[self.vars[name]]
        if t[:4] != b"tree":
            raise Bad("%s is not a tree" % name)
        todo = [struct.unpack_from(">I", t, 8)[0]]
        while todo:
            i = todo.pop()
            x = self.blocks[i]
            leaf, c = struct.unpack_from(">HH", x)
            es = [struct.unpack_from(">II", x, 12 + 8 * j) for j in range(c)]
            last = 0 if leaf else struct.unpack_from(">I", x, 12 + 8 * c)[0]
            yield i, leaf, es, last
            if not leaf:
                todo += [a for a, _ in es] + ([last] if last else [])

    def inline_keys(self, name):
        """The tree's keys are numbers in the entry itself, not blocks (BITMAPKEYS)."""
        return self.blocks[self.vars[name]][20] == 1

    def entries(self, name):
        return [e for _, leaf, es, _ in self.nodes(name) if leaf for e in es]

    def drop(self, name, gone):
        """The entries of a tree whose value block is in `gone`, taken out of its leaves. Their number.
        A leaf: 12 bytes, the entries, 4 zero bytes (an inner node's last child), then (a tree of keys of one length) a copy of each entry's
        key in the same order, then zeros."""
        t = self.blocks[self.vars[name]]
        ks, = struct.unpack_from(">I", t, 21)
        ks = 0 if ks == 0xffffffff else ks
        n = 0
        for i, leaf, es, _ in list(self.nodes(name)):
            if not leaf:
                continue
            keep = [j for j, e in enumerate(es) if e[0] not in gone]
            if len(keep) == len(es):
                continue
            if not keep:
                raise Bad("a leaf of %s would be empty" % name)
            x, at = self.blocks[i], 16 + 8 * len(es)
            copies = [x[at + ks * j:at + ks * (j + 1)] for j in range(len(es))]
            if ks and any(copies[j] != self.blocks[es[j][1]] for j in range(len(es))):
                raise Bad("a leaf of %s does not hold its keys as expected" % name)
            if any(x[at - 4:at]) or any(x[at + ks * len(es):]):
                raise Bad("a leaf of %s holds more than its entries" % name)
            new = x[:2] + struct.pack(">H", len(keep)) + x[4:12] + b"".join(struct.pack(">II", *es[j]) for j in keep) + bytes(4) + b"".join(copies[j] for j in keep)
            self.blocks[i] = new + bytes(len(x) - len(new))
            n += len(es) - len(keep)
        self.blocks[self.vars[name]] = t[:16] + struct.pack(">I", struct.unpack_from(">I", t, 16)[0] - n) + t[20:]
        return n

    def live(self):
        """Every block something still names (an inner node's keys too: they are the leaves' borders)."""
        s = set(self.vars.values())
        for name, b in self.vars.items():
            if self.blocks[b][:4] != b"tree":
                continue
            keys = not self.inline_keys(name)
            for i, leaf, es, last in self.nodes(name):
                s.add(i)
                for a, k in es:
                    s.add(a)
                    if keys:
                        s.add(k)
        return s

    def bytes(self):
        live, idx = self.live(), [(0, 0)] * len(self.blocks)
        out = bytearray(self.header)
        for i in self.order:
            if i not in live:
                continue
            out += bytes(-len(out) % 16)
            idx[i] = (len(out), len(self.blocks[i]))
            out += self.blocks[i]
        out += bytes(-len(out) % 16)
        voff = len(out)
        out += self.varsraw
        out += bytes(-len(out) % 16)
        ioff = len(out)
        index = struct.pack(">I", len(idx)) + b"".join(struct.pack(">II", *e) for e in idx) + struct.pack(">I", 0)
        index += bytes(self.ilen - len(index))
        out += index
        struct.pack_into(">8sIIIIII", out, 0, b"BOMStore", self.version, self.top, ioff, len(index), voff, len(self.varsraw))
        return bytes(out)

LINK, SHEET = 1003, 1004                            # a rendition's layout: a picture cut out of a sheet, and the sheet
SCALE = 12                                          # the key's part that says 1x, 2x or 3x

def link_target(csi):
    """The key of the sheet a picture is cut out of: {part: value} without the parts that are 0."""
    at, end = 184, 184 + struct.unpack_from("<I", csi, 168)[0]
    while at + 8 <= end:
        tag, n = struct.unpack_from("<II", csi, at)
        if tag == 1010:
            x = csi[at + 8:at + 8 + n]
            kl, = struct.unpack_from("<I", x, 26)
            if x[:4] != b"KLNI" or 30 + kl != len(x) or kl % 4 or x[-4:] != bytes(4):
                raise Bad("a picture's link is not as expected")
            return {a: v for a, v in struct.iter_unpack("<HH", x[30:-4]) if v}
        at += 8 + n
    raise Bad("a picture cut out of a sheet names no sheet")

def for_iphones(car, ids):
    """The value blocks of the pictures at 3x that are there at 2x too, and of the sheets nothing else is cut out of. `ids`: names that go anyway."""
    sc, idn = car.keyformat.index(SCALE), car.keyformat.index(17)
    links, sheets = {}, {}
    for v, k in car.entries("RENDITIONS"):
        key = struct.unpack_from("<%dH" % len(car.keyformat), car.blocks[k])
        layout, = struct.unpack_from("<H", car.blocks[v], 36)
        if layout == SHEET:
            sheets[v] = {a: x for a, x in zip(car.keyformat, key) if x}
        elif layout == LINK and key[idn] not in ids:
            links[key] = v
    twin = lambda key: key[:sc] + (2,) + key[sc + 1:]
    gone = {v for key, v in links.items() if key[sc] == 3 and twin(key) in links}
    used = [link_target(car.blocks[v]) for v in links.values() if v not in gone]
    if any(u not in sheets.values() for u in used):
        raise Bad("a picture is cut out of a sheet that is not there")
    return gone, {v for v, key in sheets.items() if key not in used}

def scales_named(car):
    """{identifier: the scales of its renditions, one bit each}."""
    sc, idn, d = car.keyformat.index(SCALE), car.keyformat.index(17), {}
    for _, k in car.entries("RENDITIONS"):
        key = struct.unpack_from("<%dH" % len(car.keyformat), car.blocks[k])
        d[key[idn]] = d.get(key[idn], 0) | 1 << key[sc]
    return d

def slim(data, unused):
    """The catalog `data` without the names in `unused`, its symbols stored plain, without its pictures at 3x:
    (bytes, names gone, renditions gone with them, symbols made plain, pictures and sheets at 3x gone)."""
    car = Car(data)
    at = car.keyformat.index(17)                    # the key's identifier: which name a rendition belongs to
    facets = {}
    for v, k in car.entries("FACETKEYS"):
        d = car.blocks[v]
        attrs = dict(struct.unpack_from("<HH", d, 6 + 4 * j) for j in range(struct.unpack_from("<H", d, 4)[0]))
        facets[car.blocks[k].decode()] = (v, attrs[17])
    missing = sorted(set(unused) - set(facets))
    if missing:
        raise Bad("the catalog has no %s: check the list against this app layer" % ", ".join(missing))
    ids = {facets[n][1] for n in unused}
    if ids & {i for n, (_, i) in facets.items() if n not in unused} or 0 in ids:
        raise Bad("a name to drop shares its identifier with one that stays")
    rend = [v for v, k in car.entries("RENDITIONS") if struct.unpack_from("<H", car.blocks[k], 2 * at)[0] in ids]
    if not car.inline_keys("BITMAPKEYS"):
        raise Bad("the bitmap keys are not as expected")
    bits = [v for v, k in car.entries("BITMAPKEYS") if k in ids]
    cut, sheets = for_iphones(car, ids)
    before = scales_named(car)
    gone, scales = len(rend), len(cut) + len(sheets)
    if car.drop("RENDITIONS", set(rend) | cut | sheets) != gone + scales or car.drop("FACETKEYS", {facets[n][0] for n in unused}) != len(ids) or car.drop("BITMAPKEYS", set(bits)) != len(ids):
        raise Bad("the names' records are not one each")
    h = car.blocks[car.vars["CARHEADER"]]
    car.blocks[car.vars["CARHEADER"]] = h[:16] + struct.pack("<I", struct.unpack_from("<I", h, 16)[0] - gone - scales) + h[20:]
    after = scales_named(car)
    at = 16 + 4 * car.keyformat.index(SCALE)        # (a name's bitmap key: 16 bytes, then for each part of the key which values there are, one bit each)
    for v, k in car.entries("BITMAPKEYS"):
        b = car.blocks[v]
        if struct.unpack_from("<I", b, at)[0] != before.get(k):
            raise Bad("a name's bitmap key does not say the scales it has")
        car.blocks[v] = b[:at] + struct.pack("<I", after[k]) + b[at + 4:]
    plain = 0
    for v, _ in car.entries("RENDITIONS"):
        new = plain_svg(car.blocks[v])
        if new:
            car.blocks[v] = new
            plain += 1
    return car.bytes(), len(ids), gone, plain, scales

def list_of(path):
    """unused-assets.txt: (the commit it was checked at, {name: the source files that may name it})."""
    commit, names = None, {}
    for line in open(path, encoding="utf-8"):
        w = line.split("#")[0].split()
        if len(w) == 1 and w[0].startswith("CHECKED_COMMIT="):
            commit = w[0].split("=", 1)[1]
        elif w:
            if w[0] in names:
                raise Bad("%s is in the list twice" % w[0])
            names[w[0]] = set(w[1:])
    if not commit or not names:
        raise Bad("the list lacks its commit or its names")
    return commit, names

def check_source(browser, names):
    """The lines of the list the fork's source does not bear out: a name quoted in a file the line does not have, or no longer in one it has."""
    found = {n: set() for n in names}
    quoted = {n: re.compile("[\"']" + re.escape(n) + "[\"']") for n in names}
    seen = 0
    for d, dirs, files in os.walk(browser):
        dirs[:] = [x for x in dirs if not x.endswith(".xcassets") and x != "ThirdParty"]
        for f in files:
            if f.endswith((".swift", ".m", ".mm", ".h", ".storyboard", ".xib", ".plist", ".js", ".json")):
                seen += 1
                text = open(os.path.join(d, f), encoding="utf-8", errors="replace").read()
                for n in names:
                    if quoted[n].search(text):
                        found[n].add(f)
    if seen < 100:
        raise Bad("%s does not look like the fork's browser folder (%d source files)" % (browser, seen))
    return ["%s: named by %s, the list says %s" % (n, " ".join(sorted(found[n])) or "no file", " ".join(sorted(names[n])) or "no file")
            for n in sorted(names) if found[n] != names[n]]

def main():
    a = sys.argv[1:]
    try:
        if len(a) == 3 and a[0] == "--check-source":
            commit, names = list_of(a[2])
            wrong = check_source(a[1], names)
            print("\n".join(wrong) if wrong else "slim-assets: all %d lines hold (the list was checked at %s)" % (len(names), commit))
            return 1 if wrong else 0
        if len(a) != 3:
            print("usage: slim-assets.py <in.car> <out.car> <unused-assets.txt> | --check-source <fork>/browser <unused-assets.txt>", file=sys.stderr)
            return 2
        old = open(a[0], "rb").read()
        new, names, gone, plain, scales = slim(old, list_of(a[2])[1])
    except (Bad, struct.error, IndexError, KeyError) as e:
        print("slim-assets: %s" % (e or type(e).__name__), file=sys.stderr)
        return 1
    with open(a[1], "wb") as f:
        f.write(new)
    print("slim-assets: %d -> %d bytes, %d names (%d renditions) left out, %d symbols stored plain, %d pictures and sheets at 3x left out" % (len(old), len(new), names, gone, plain, scales))
    return 0

if __name__ == "__main__":
    sys.exit(main())
