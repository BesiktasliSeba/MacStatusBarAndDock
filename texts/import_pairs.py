#!/usr/bin/env python3
# import_pairs.py - puts finished translations into a language file.
# Use: python3 import_pairs.py pairs.json ru.tsv ru-filled.tsv
#   pairs.json     {"File": "Файл", ...}: the English text, then its translation
#                  (or a language file that is partly filled in, .tsv: its lines go to the lines with the same id)
#   ru.tsv         the language file; it is only read
#   ru-filled.tsv  the new file: the same lines, with the translations in the third column
#   ru-filled-open.tsv is written beside it: only the lines that are still open, to be filled in and put in the same way
# A line is filled when its English is the same and its translation is still empty. Not counted as a difference: how a new line is
# written, a space at an end, ' or ’, " or “ ”, ... or …
# Left open for a person: a text with count forms (one line per form) and the second meaning of an English word that stands in two lines.
# At the end check.py (beside this file) reads the new file.
import importlib.util
import json
import os
import re
import sys


def load_check():
    sys.dont_write_bytecode = True      # (no folder of its own beside the files)
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "check.py")
    if not os.path.exists(p):
        return None
    spec = importlib.util.spec_from_file_location("check_beside", p)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def one_line(s):
    # a new line and a tab as this table writes them
    return s.replace("\r\n", "\n").replace("\r", "\n").replace("\n", "\\n").replace("\t", "\\t")


def plain(s):
    # the same text for the search: signs that are only written another way
    s = one_line(s)
    for a, b in (("’", "'"), ("‘", "'"), ("“", '"'), ("”", '"'), ("…", "..."), ("\u00a0", " "), ("\u2011", "-")):
        s = s.replace(a, b)
    s = re.sub(r"(?:\\n)+$", "", s.strip()).strip()
    return s[7:] if s.startswith("error: ") else s


def ends(en, tr, spaces=True):
    # the space at an end belongs to the table's English: a piece of a sentence keeps it (not in languages without spaces)
    if not spaces:
        return tr
    tr = tr.strip(" ")
    if not en.endswith("\\n"):
        tr = re.sub(r"(?:\\n)+$", "", tr).rstrip(" ")
    lead, trail = en[:len(en) - len(en.lstrip(" "))], en[len(en.rstrip(" ")):]
    return lead + tr + trail


def decode(raw):
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        return raw.decode("utf-16").lstrip("\ufeff")
    return raw.decode("utf-8").lstrip("\ufeff")


def read_pairs(path):
    data = json.loads(decode(open(path, "rb").read()))
    pairs, bad = {}, 0
    items = data.items() if isinstance(data, dict) else (
        (x[0], x[1]) if isinstance(x, list) and len(x) == 2 else
        (x.get("English", x.get("en")), x.get("translation", x.get("ru", x.get("zh")))) if isinstance(x, dict) else (None, None)
        for x in data)
    for en, tr in items:
        if isinstance(en, str) and isinstance(tr, str) and en.strip() != "" and tr.strip() != "":
            pairs[en] = tr
        elif isinstance(tr, dict):
            # a group of pairs inside the file: {"Settings": {"Dock": "..."}}
            for e2, t2 in tr.items():
                if isinstance(t2, str) and e2.strip() != "" and t2.strip() != "":
                    pairs[e2] = t2
                else:
                    bad += 1
        else:
            bad += 1
    return pairs, bad


def read_table(path):
    lines = decode(open(path, "rb").read()).split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    return [l[:-1] if l.endswith("\r") else l for l in lines]


def main(argv):
    if len(argv) != 3:
        print("Use: python3 import_pairs.py pairs.json ru.tsv ru-filled.tsv")
        return 2
    src_pairs, src, dst = argv
    if os.path.abspath(dst) in (os.path.abspath(src), os.path.abspath(src_pairs)):
        print("The new file must have another name than the files it is made from, so that nothing is lost.")
        return 2
    chk = load_check()
    unq = chk.unquote if chk else (lambda c: c)
    split_form = chk.split_form if chk else (lambda c: (c, None))
    pairs, byid, bad = {}, {}, 0
    try:
        if decode(open(src_pairs, "rb").read()).startswith("id\tEnglish\t"):
            for l in read_table(src_pairs)[1:]:
                c = [unq(x) for x in l.split("\t")]
                if len(c) >= 3 and not c[0].startswith("#") and c[2].strip() != "":
                    byid[(c[0], c[1])] = c[2]
        else:
            pairs, bad = read_pairs(src_pairs)
    except (OSError, ValueError) as e:
        print("The pairs cannot be read: %s" % e)
        return 2
    try:
        lines = read_table(src)
    except (OSError, UnicodeDecodeError) as e:
        print("The language file cannot be read: %s" % e)
        return 2
    rows, stems_by_en, forms_by_stem = [], {}, {}
    for n, l in enumerate(lines[1:], start=2):
        c = [unq(x) for x in l.split("\t")]
        if len(c) != 7 or c[0].startswith("#"):
            continue
        stem, form = split_form(c[0])
        rows.append((n, c, stem, form))
        stems_by_en.setdefault(c[1], set()).add(stem)
        forms_by_stem.setdefault(stem, set()).add(form)
    head = lines[0].split("\t")
    code = head[2][len("translation ("):-1].split("-")[0] if len(head) > 2 and head[2].startswith("translation (") else ""
    spaces = code not in (chk.NO_SPACES if chk else ())
    nearly = {}
    for en in pairs:
        if en not in stems_by_en:       # a pair with a line of its own fills that line only
            nearly.setdefault(plain(en), en)
    used, kept, two, counts, near = set(), [], [], [], 0
    for n, c, stem, form in rows:
        en = c[1]
        if byid:
            key, tr, exact = (c[0], en), byid.get((c[0], en)), True
        else:
            key = en if en in pairs else nearly.get(plain(en))
            exact = key == en
            tr = pairs.get(key)
        if tr is None:
            continue
        used.add(key)
        if not byid:
            tr = ends(en, one_line(tr), spaces)
        if c[2] != "":
            if c[2] != tr:
                kept.append((n, en))
            continue
        if not byid and len(stems_by_en[en]) > 1 and "-" in stem:   # the line without an ending is the usual meaning: it takes the pair
            two.append((n, en, tr, c[3]))
            continue
        if not byid and form and len(forms_by_stem[stem]) > 1:
            counts.append((n, en, form, tr))
            continue
        near += not exact
        c[2] = tr
        lines[n - 1] = "\t".join(c)
    with open(dst, "wb") as f:
        f.write(("\ufeff" + "\n".join(lines) + "\n").encode("utf-8"))
    empty = [(n, c) for n, c, _, _ in rows if c[2] == ""]
    openfile = (dst[:-4] if dst.endswith(".tsv") else dst) + "-open.tsv"
    with open(openfile, "wb") as f:
        f.write(("\ufeff" + "\n".join([lines[0]] + [lines[n - 1] for n, _ in empty]) + "\n").encode("utf-8"))
    missing = sorted(set(byid or pairs) - used)
    first = [(x[1] if byid else x) for x in missing]
    out = ["FILLED IN: %d of %d lines (%d of them written a little differently in the pairs)" % (sum(1 for _, c, _, _ in rows if c[2] != ""), len(rows), near)]
    out.append("PAIRS WITHOUT A LINE: %d" % len(missing))
    out.append("\n".join('  "%s"' % one_line(en) for en in first) + "\n")
    if bad:
        out.append("PAIRS THAT ARE NOT TWO TEXTS (left out): %d\n" % bad)
    if kept:
        out.append("LINES ALREADY FILLED IN, KEPT AS THEY WERE: %d" % len(kept))
        out.append("\n".join('  line %d: "%s"' % x for x in kept) + "\n")
    if two:
        out.append("ONE ENGLISH WORD WITH TWO MEANINGS, LEFT FOR A PERSON: %d" % len(two))
        out.append("\n".join('  line %d: "%s" (the pair says "%s"; this line: %s)' % x for x in two) + "\n")
    if counts:
        out.append("COUNT FORMS, LEFT FOR A PERSON: %d" % len(counts))
        out.append("\n".join('  line %d: "%s" (%s; the pair says "%s")' % x for x in counts) + "\n")
    out.append("LINES STILL EMPTY: %d, alone in %s" % (len(empty), os.path.basename(openfile)))
    out.append("\n".join('  line %d: "%s"' % (n, c[1]) for n, c in empty) + "\n")
    if chk:
        problems, filled, total = chk.check(dst)
        for p in problems:
            out.append("  " + p)
        if problems:
            out.append("\n%d of %d lines are filled in. %d thing(s) to repair." % (filled, total, len(problems)))
        else:
            out.append("%d of %d lines are filled in. Nothing to repair." % (filled, total))
    for block in out:
        print(block)
    return 0


if __name__ == "__main__":
    try:
        rc = main(sys.argv[1:])
        sys.stdout.flush()
    except BrokenPipeError:
        # the output was cut (for example by head): the new files are already written; end quietly
        try:
            sys.stdout = open(os.devnull, "w")
        except OSError:
            pass
        rc = 0
    sys.exit(rc)
