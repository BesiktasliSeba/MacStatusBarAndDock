#!/usr/bin/env python3
# make-texts.py OUT_DIR LANGUAGE... : the tables the translated pages read (common/Texts.h), one per language, from texts/<language>.tsv alone.
# Refuses (exit 1, nothing written) what texts/check.py refuses, and a file whose translations the lookup would not show: so a wrong placeholder is
# found while building, never on an iPad. The same input gives the same bytes. A language's file without one translation makes no table.
#
#   texts/check.py    what a translator's file has to be (the same file translators run)
#   the table         a binary property list: { format: 1, language: "zh-Hans", texts: { English: translation } }
#                     "\n" in a cell is a new line; "(none)" is an empty text (a piece this language has no word for); an id with an ending that names
#                     a meaning ("...-screen", not a count form) has the key "English\x1fscreen": TXC(@"Home", @"screen")
# The count forms: a language with one form ("-other", as Chinese) has all it needs (an English singular in the code is a line of its own); a language
# with more forms needs a choice by the number in the code first and is refused here until it is there.
import importlib.util
import os
import plistlib
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FORMAT = 1
MAX_LETTERS = 4000        # (common/Texts.h MSBD_TEXTS_MAX_LENGTH)
MAX_BYTES = 4 << 20       # (common/Texts.h MSBD_TEXTS_MAX_BYTES)
CONTEXT = re.compile(r"^[a-z][2-9][a-z][2-9][a-z][2-9][a-z]-([a-z]+)$")
FORMS = {"zero", "one", "two", "few", "many", "other"}


def load_check():
    spec = importlib.util.spec_from_file_location("texts_check", os.path.join(ROOT, "texts", "check.py"))
    m = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(m)
    return m


def cell(text):
    return text.replace("\\n", "\n").replace("\\t", "\t")


def places(check, text):
    """[(number or 0, kind)] of a format, as common/Texts.h reads them."""
    out = []
    for p in check.PLACE_RE.findall(text.replace("%%", "")):
        m = re.match(r"^%(?:([0-9]+)\$)?(.*)$", p)
        out.append((int(m.group(1) or 0), m.group(2)))
    return out


def fits(check, english, shown):
    """What common/Texts.h MSBDTextFits says of the pair: a translation it would refuse must not get into a table."""
    want = [k for _, k in sorted(places(check, english), key=lambda x: x[0])] if any(n for n, _ in places(check, english)) else [k for _, k in places(check, english)]
    got = places(check, shown)
    if not got:
        return True
    nums = [n for n, _ in got]
    if any(nums) and not all(nums):
        return False
    if all(nums):
        return all(n <= len(want) and want[n - 1] == k for n, k in got) and set(nums) == set(range(1, max(nums) + 1))
    return [k for _, k in got] == want[:len(got)]


def table(path, code):
    check = load_check()
    problems, filled, total = check.check(path)
    if problems:
        return None, ["%s: %s" % (os.path.basename(path), p) for p in problems]
    text, _ = check.read_text(path)
    lines = text.replace("\r\n", "\n").split("\n")
    head = [check.unquote(c) for c in lines[0].split("\t")]
    if head[2] != "translation (%s)" % code:
        return None, ["%s: Line 1: the third column is \"%s\", but the file is named for %s." % (os.path.basename(path), head[2], code)]
    need = check.FORMS.get(code.split("-")[0])
    out, bad = {}, []
    for n, line in enumerate(lines[1:], 2):
        c = [check.unquote(x) for x in line.split("\t")]
        if not line or c[0].startswith("#") or c[2] == "":
            continue
        cid, english, shown = c[0], cell(c[1]), "" if c[2] == check.NONE else cell(c[2])
        stem, form = check.split_form(cid)
        if form and need != ["other"]:
            bad.append("%s: Line %d: the code cannot choose between count forms yet (%s)." % (os.path.basename(path), n, code))
            continue
        m = CONTEXT.match(stem)
        if len(shown) > MAX_LETTERS or len(english) > MAX_LETTERS:
            bad.append("%s: Line %d: longer than %d letters." % (os.path.basename(path), n, MAX_LETTERS))
        if not fits(check, english, shown):
            bad.append("%s: Line %d: the places do not fit the English ones, so it would not be shown: %s" % (os.path.basename(path), n, c[2]))
        key = english + ("\x1f" + m.group(1) if m else "")
        if out.setdefault(key, shown) != shown:
            bad.append("%s: Line %d: “%s” stands twice with two translations." % (os.path.basename(path), n, c[1]))
    if len(out) and len(plist(out, code)) > MAX_BYTES:
        bad.append("%s: the table is larger than %d bytes." % (os.path.basename(path), MAX_BYTES))
    return (None, bad) if bad else (out, [])


def plist(texts, code):
    return plistlib.dumps({"format": FORMAT, "language": code, "texts": dict(sorted(texts.items()))}, fmt=plistlib.FMT_BINARY, sort_keys=True)


def main(argv):
    if len(argv) < 3:
        print("Use: make-texts.py OUT_DIR LANGUAGE...", file=sys.stderr)
        return 2
    made, bad = [], []
    for code in argv[2:]:
        if not re.match(r"^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$", code):
            bad.append("%s is no language code" % code)
            continue
        path = os.path.join(os.environ.get("MSBD_TEXTS_SOURCE") or os.path.join(ROOT, "texts"), code + ".tsv")
        if not os.path.exists(path):
            bad.append("%s is not there" % path)
            continue
        texts, problems = table(path, code)
        bad += problems
        if texts:
            made.append((code, plist(texts, code), len(texts)))
        elif not problems:
            print("%s: no translation yet, no table" % code)
    if bad:
        for b in bad:
            print("make-texts: " + b, file=sys.stderr)
        return 1
    os.makedirs(argv[1], exist_ok=True)
    for code, data, n in made:
        with open(os.path.join(argv[1], code + ".plist"), "wb") as f:
            f.write(data)
        print("%s: %d texts, %d bytes" % (code, n, len(data)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
