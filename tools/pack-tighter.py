#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# pack-tighter.py <deb> -- the same package, packed tighter (1.9.5.3; the Makefile's after-package runs it on a release build). The package builders pack
# data.tar with LZMA's general settings (lc 3, lp 0), which suit text. Most of ours is arm64 code, whose instructions are four bytes wide: lc 0, lp 2, pb 2
# take about 140 KB off. The format stays the same: these numbers stand in every .lzma file's first byte, and each reader takes them from there (lc + lp
# is 4 at most).
# One kind of file changes its form, not its words: the web app template's 343 .strings. Theos makes every one of them a binary table right before it
# packs; as the text they were written from they take 50 KB less, and 1.2 MB less on the iPad for each web app. Everything else is read back and must be
# the same byte for byte, each word of these the same word. Not smaller, another format, or anything unexpected: the package stays as it was. Ends with "PACKED: <new> bytes, <n> less" or "PACKED: as it was (why)"; exit 1 only when the
# file can't be read or written.
import io, lzma, os, plistlib, re, sys, tarfile

WAYS = {"id": lzma.FILTER_LZMA1, "preset": 9, "lc": 0, "lp": 2, "pb": 2, "nice_len": 96}   # (nice_len: 64 and 273 both pack 13 KB and more worse, measured on 1.9.5.3)

WORDS = re.compile(r"^(?:\./)?var/jb/usr/lib/MacStatusBarAndDock/WebApps/Template\.app/(?:.*/)?[^/]+\.strings$")
SHORT = {"\\": "\\\\", '"': '\\"', "\n": "\\n", "\r": "\\r", "\t": "\\t"}

def as_text(raw):
    """A flat binary table of texts as "key" = "word"; lines (UTF-8). Anything else: None."""
    if raw[:6] != b"bplist":
        return None
    table = plistlib.loads(raw)
    if not isinstance(table, dict) or not all(isinstance(k, str) and isinstance(v, str) for k, v in table.items()):
        return None
    esc = lambda t: "".join(SHORT.get(c) or (c if ord(c) >= 32 and c != "\x7f" else "\\U%04x" % ord(c)) for c in t)
    return "".join('"%s" = "%s";\n' % (esc(k), esc(table[k])) for k in sorted(table)).encode("utf-8")

def from_text(raw):
    """What such a text says, read by itself (not by the code above)."""
    back = {"n": "\n", "r": "\r", "t": "\t"}
    un = lambda t: re.sub(r"\\(U[0-9a-f]{4}|.)", lambda m: chr(int(m[1][1:], 16)) if m[1][0] == "U" and len(m[1]) == 5 else back.get(m[1], m[1]), t, flags=re.S)
    t, at, table = raw.decode("utf-8"), 0, {}
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";\n', t, re.S):
        if m.start() != at:
            return None
        at = m.end()
        table[un(m[1])] = un(m[2])
    return table if at == len(t) else None

def words_as_text(tar):
    """The tar with those files as text: their blocks, their size and the check sum of their heads; every other byte as it was."""
    out, at, n = [], 0, 0
    for m in tarfile.open(fileobj=io.BytesIO(tar), mode="r:"):
        if not m.isreg() or not WORDS.match(m.name):
            continue
        old = tar[m.offset_data:m.offset_data + m.size]
        new = as_text(old)
        if new is None:   # (a longer one too, Greek or Chinese: it packs better all the same)
            continue
        if from_text(new) != plistlib.loads(old):
            raise ValueError("%s would say something else" % m.name)
        head = bytearray(tar[m.offset_data - 512:m.offset_data])
        head[124:136] = b"%011o\0" % len(new)
        head[148:156] = b" " * 8
        head[148:156] = b"%06o\0 " % sum(head)
        out += [tar[at:m.offset_data - 512], bytes(head), new, b"\0" * (-len(new) % 512)]
        at = m.offset_data + m.size + (-m.size % 512)
        n += 1
    return b"".join(out + [tar[at:]]), n

def listed(tar):
    return [(m.name, m.type, m.mode, m.uid, m.gid, m.uname, m.gname, m.mtime, m.linkname, tar[m.offset_data:m.offset_data + m.size] if m.isreg() else b"") for m in tarfile.open(fileobj=io.BytesIO(tar), mode="r:")]

def same(old, new):
    """Every file of the new tar is the old one's, or one of those that says the same as text."""
    a, b = listed(old), listed(new)
    return len(a) == len(b) and all(x == y or (x[:9] == y[:9] and WORDS.match(x[0]) and from_text(y[9]) == plistlib.loads(x[9])) for x, y in zip(a, b))

def members(deb):
    if deb[:8] != b"!<arch>\n":
        raise ValueError("not a .deb")
    p, out = 8, []
    while p + 60 <= len(deb):
        head = deb[p:p + 60]
        if head[58:60] != b"`\n":
            raise ValueError("a broken member head")
        size = int(head[48:58])
        if p + 60 + size > len(deb):
            raise ValueError("a member is cut off")
        out.append((head, deb[p + 60:p + 60 + size]))
        p += 60 + size + size % 2
    return out

def main():
    if len(sys.argv) != 2:
        print("usage: pack-tighter.py <deb>", file=sys.stderr)
        return 2
    path = sys.argv[1]
    try:
        deb = open(path, "rb").read()
        parts = members(deb)
    except (OSError, ValueError) as e:
        print("pack-tighter: %s: %s" % (os.path.basename(path), e))
        return 1
    names = [h[:16].decode("ascii", "replace").strip().rstrip("/") for h, _ in parts]
    if names[:1] != ["debian-binary"] or names.count("data.tar.lzma") != 1:
        print("PACKED: as it was (no data.tar.lzma in it)")
        return 0
    i = names.index("data.tar.lzma")
    try:
        tar = lzma.decompress(parts[i][1], format=lzma.FORMAT_ALONE)
        text, n = words_as_text(tar)
        new = lzma.compress(text, format=lzma.FORMAT_ALONE, filters=[WAYS])
        right = same(tar, lzma.decompress(new, format=lzma.FORMAT_ALONE))
    except (lzma.LZMAError, tarfile.TarError, ValueError, plistlib.InvalidFileException) as e:
        print("PACKED: as it was (%s)" % e)
        return 0
    if not right or len(new) >= len(parts[i][1]):
        print("PACKED: as it was (%s)" % ("it did not come out the same" if not right else "no smaller"))
        return 0
    parts[i] = (parts[i][0][:48] + b"%-10d" % len(new) + b"`\n", new)
    out = b"!<arch>\n" + b"".join(h + d + b"\n" * (len(d) % 2) for h, d in parts)
    try:
        with open(path + ".tighter", "wb") as f:
            f.write(out)
        os.chmod(path + ".tighter", os.stat(path).st_mode & 0o777)
        os.replace(path + ".tighter", path)
    except OSError as e:
        print("pack-tighter: %s" % e)
        return 1
    print("PACKED: %d bytes, %d less (%d files of words as text)" % (len(out), len(deb) - len(out), n))
    return 0

if __name__ == "__main__":
    sys.exit(main())
