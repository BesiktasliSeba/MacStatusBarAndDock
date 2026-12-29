#!/usr/bin/env python3
# check.py - names every line of a language file that needs a repair and says what to do.
# Use: python3 check.py ru.tsv      (it only reads that file; it changes nothing)
# What it checks is what README.md promises:
#  1. places (%@, %lu, %1$@ ...) stay as they are written; a percent sign beside them stays doubled (%%); \n stays
#     (they may be numbered, %2$@ ... %1$@, to change their order; the English s of "shortcut%@" may be left out where the note says so;
#     "(none)" says that a piece needs no word in this language)
#  2. one line for each count form (the end of the id says which form)
#  3. the code of the language in the title of the third column
#  4. UTF-8 (or Excel's "Unicode Text") with the head of the table unchanged, 7 cells in every line
#  5. lines that begin with # stay as they are
#  6. "longest": a number there is a limit; an empty cell is none, but more than twice as long as the English is named
import re
import sys

HEAD = ["id", "English", None, "where it stands", "note", "Apple's word", "longest"]

# The lines that begin with # in these files (first two cells). Nothing else may stand in them.
HASH_LINES = {
    ("# MORE", "Everything else, place by place"),
    ("# MORE", "Everything else: the most seen first"),
    ("#", "Menu bar and its menus"),
    ("#", "Finder"),
    ("#", "Dock"),
    ("#", "Windows"),
    ("#", "Control Center and the menu bar's own menus"),
    ("#", "Settings"),
    ("#", "Alerts and messages"),
    ("#", "Crash reports"),
    ("#", "Read aloud by VoiceOver"),
    ("#", "Other places"),
}

# Count forms each language needs for whole numbers (the CLDR plural rules).
FORMS = {
    "ru": ["one", "few", "many"], "uk": ["one", "few", "many"], "be": ["one", "few", "many"],
    "pl": ["one", "few", "many"], "cs": ["one", "few", "other"], "sk": ["one", "few", "other"],
    "lt": ["one", "few", "other"], "hr": ["one", "few", "other"], "sr": ["one", "few", "other"],
    "bs": ["one", "few", "other"], "sl": ["one", "two", "few", "other"], "ar": ["zero", "one", "two", "few", "many", "other"],
    "he": ["one", "two", "other"], "ga": ["one", "two", "few", "many", "other"], "cy": ["zero", "one", "two", "few", "many", "other"],
    "zh": ["other"], "ja": ["other"], "ko": ["other"], "vi": ["other"], "th": ["other"], "id": ["other"], "ms": ["other"],
    "en": ["one", "other"], "de": ["one", "other"], "es": ["one", "other"], "it": ["one", "other"], "pt": ["one", "other"],
    "nl": ["one", "other"], "sv": ["one", "other"], "da": ["one", "other"], "nb": ["one", "other"], "fi": ["one", "other"],
    "tr": ["one", "other"], "el": ["one", "other"], "hu": ["one", "other"], "fr": ["one", "other"], "ca": ["one", "other"],
    "ro": ["one", "few", "other"], "lv": ["zero", "one", "other"],
}
NONE = "(none)"                              # a piece that this language does not need
NO_SPACES = {"zh", "ja", "th", "lo", "km"}   # languages without spaces between words
ALL_FORMS = {"zero", "one", "two", "few", "many", "other"}
LANG_NAMES = {"ru": "Russian", "zh": "Chinese", "pl": "Polish", "uk": "Ukrainian", "de": "German", "fr": "French",
              "es": "Spanish", "tr": "Turkish", "ar": "Arabic", "cs": "Czech", "ja": "Japanese", "ko": "Korean"}

START_RE = re.compile(r"^The first [0-9]+ lines: what everybody sees every day$")
ID_RE = re.compile(r"^[a-z][2-9][a-z][2-9][a-z][2-9][a-z](-[a-z]+)*$")
PLACE_RE = re.compile(r"%(?:[1-9][0-9]*\$)?[-+#0']*(?:[0-9]+|\*)?(?:\.(?:[0-9]+|\*))?(?:hh|h|ll|l|q|L|z|j|t)?[@dDiuUxXoOfFeEgGcCsSpaA]")
PLURAL_S_RE = re.compile(r"(?<=[A-Za-z])%(?:[1-9]\$)?[@s]")   # the English s of "shortcut%@"
LONGEST_RE = re.compile(r"^([0-9]+) letters$")
CODE_RE = re.compile(r"^translation \(([a-z]{2,3}(?:-[A-Za-z0-9]{2,8})*)\)$")


def read_text(path):
    raw = open(path, "rb").read()
    if raw.startswith(b"\xff\xfe") or raw.startswith(b"\xfe\xff"):
        try:
            return raw.decode("utf-16").lstrip("\ufeff"), None
        except UnicodeDecodeError:
            return None, "Line 1: The file is not readable as Unicode Text. Save it again as TSV in UTF-8."
    if raw.startswith(b"\xef\xbb\xbf"):
        raw = raw[3:]
    try:
        return raw.decode("utf-8"), None
    except UnicodeDecodeError as e:
        line = raw[:e.start].count(b"\n") + 1
        return None, "Line %d: This line is not UTF-8. Save the file as TSV (tab separated) in UTF-8; in Excel the kind “Unicode Text” works too." % line


def unquote(cell):
    # Excel puts a cell with a quotation mark between quotation marks and doubles the ones inside.
    if len(cell) >= 2 and cell[0] == '"' and cell[-1] == '"':
        inner = cell[1:-1]
        if '"' not in inner.replace('""', ''):
            return inner.replace('""', '"')
    return cell


def places(text):
    return PLACE_RE.findall(text.replace("%%", ""))


def plural_s(en, note):
    """The places that are only the English s of a word: they may be left out where the note says so."""
    return PLURAL_S_RE.findall(en.replace("%%", "  ")) if "leave it out in your language" in note else []


def numbered(en_places, tr_places):
    """%2$@ ... %1$lu instead of %lu ... %@: the same places with numbers, so that their order may change. The English ones, or None."""
    if any("$" in p for p in en_places) or not tr_places or not all("$" in p for p in tr_places):
        return None
    got = {}
    for p in tr_places:
        n, kind = p[1:].split("$", 1)
        if got.setdefault(int(n), "%" + kind) != "%" + kind:
            return None
    return got if sorted(got) == list(range(1, len(en_places) + 1)) and [got[i + 1] for i in range(len(en_places))] == en_places else None


def lone_percent(text):
    rest = PLACE_RE.sub("", text.replace("%%", ""))
    return "%" in rest


def split_form(cid):
    m = re.match(r"^(.*)-(zero|one|two|few|many|other)$", cid)
    return (m.group(1), m.group(2)) if m else (cid, None)


def check(path):
    text, err = read_text(path)
    if err:
        return [err], 0, 0
    lines = text.split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    lines = [l[:-1] if l.endswith("\r") else l for l in lines]
    out = []
    lang = None
    if not lines:
        return ["Line 1: The file is empty."], 0, 0
    head = lines[0].split("\t")
    if len(head) == 7 and head[2] == "translation":
        out.append((1, "Put the code of the language into the title of the third column, for example \"translation (pl)\" for Polish."))
    elif len(head) == 7 and CODE_RE.match(head[2]):
        lang = CODE_RE.match(head[2]).group(1)
    if len(head) != 7 or any(h is not None and head[i] != h for i, h in enumerate(HEAD)) or not (head[2] == "translation" or CODE_RE.match(head[2])):
        out.append((1, "The first line is the head of the table. Keep it as it is: " + " | ".join(h or "translation (code)" for h in HEAD) + "."))
    base = lang.split("-")[0] if lang else None
    need = FORMS.get(base) if base else None
    total = filled = 0
    seen = {}
    groups = {}
    for n, line in enumerate(lines[1:], start=2):
        cells = [unquote(c) for c in line.split("\t")]
        if cells and cells[0].startswith("#"):
            two = (cells[0], cells[1] if len(cells) > 1 else "")
            if not (two in HASH_LINES or two[0] == "# START HERE" and START_RE.match(two[1])) or len(cells) != 7 or any(cells[2:]):
                out.append((n, "A line that begins with # stays as it is: nothing goes into its other cells."))
            continue
        if line.strip() == "":
            out.append((n, "An empty line. Take it out, or put back the line that stood here."))
            continue
        total += 1
        if len(cells) != 7:
            out.append((n, "This line has %d cells; it needs 7, with a tab between them. A tab was lost or added, perhaps inside the translation." % len(cells)))
            continue
        cid, en, tr, where, note, apple, longest = cells
        if not ID_RE.match(cid):
            out.append((n, "The id “%s” has changed. Leave the first column as it is." % cid))
        elif cid in seen:
            out.append((n, "The id %s stands twice (also in line %d). Leave the lines as they are." % (cid, seen[cid])))
        else:
            seen[cid] = n
        stem, form = split_form(cid)
        if form:
            groups.setdefault(stem, []).append((form, n, en))
        if longest not in ("", "as the English") and not LONGEST_RE.match(longest):
            out.append((n, "The cell under longest has changed. Leave it as it is."))
        if tr == "":
            continue
        filled += 1
        pe, pt = places(en), places(tr)
        spare = plural_s(en, note)
        if tr == NONE:
            if pe:
                out.append((n, "(none) is only for a piece without places: the iPad fills in %s here." % " ".join(pe)))
            continue
        if numbered(pe, pt):
            pt = list(pe)
        for p in sorted(set(pe)):
            if pt.count(p) < pe.count(p) - spare.count(p):
                out.append((n, "The place %s is missing. Places stay as they are written: %s." % (p, " ".join(pe))))
        for p in sorted(set(pt)):
            if pt.count(p) > pe.count(p):
                out.append((n, "%s is not in the English text. Only the places of the English stay: %s." % (p, " ".join(pe) or "none")))
        if sorted(pe) == sorted(pt):
            ue = [p for p in pe if "$" not in p]
            ut = [p for p in pt if "$" not in p]
            if ue != ut:
                out.append((n, "The places %s are in another order than in the English. Without a number in them they keep the English order. To change it, number them all: %s." % (" ".join(ue), " ".join("%%%d$%s" % (i, p[1:]) for i, p in enumerate(ue, 1)))))
        if lone_percent(tr) and not lone_percent(en):
            out.append((n, "A percent sign beside a place stays doubled: %%."))
        ne, nt = en.count("\\n"), tr.count("\\n")
        if ne != nt:
            out.append((n, "\\n is a new line and stays: the English has %d, this line has %d." % (ne, nt)))
        if en.endswith(" ") and not tr.endswith(" ") and base not in NO_SPACES:
            out.append((n, "The English ends with a space: it is a piece of a longer text. Keep the space at its end."))
        if en.startswith(" ") and not tr.startswith(" ") and base not in NO_SPACES:
            out.append((n, "The English begins with a space: it is a piece of a longer text. Keep the space at its start."))
        m = LONGEST_RE.match(longest)
        if m and len(tr) > int(m.group(1)):
            out.append((n, "This text has %d letters; only %s fit here (longest). A shorter word is right, also one shorter than Apple's." % (len(tr), m.group(1))))
        elif not m and len(tr) > 2 * len(en) and len(tr) - len(en) > 8 and tr not in apple.split(" / "):
            out.append((n, "This text is more than twice as long as the English (%d letters against %d). A third longer is fine, twice as long seldom fits." % (len(tr), len(en))))
    # count forms: one line for each form; the number stays in every line
    sets = {}
    for stem, rows in groups.items():
        forms = [f for f, _, _ in rows]
        first = min(r[1] for r in rows)
        for f in set(forms):
            if forms.count(f) > 1:
                out.append((first, "The count form “%s” of %s stands twice. One line for each form." % (f, stem)))
        if len({e for _, _, e in rows}) > 1:
            out.append((first, "The lines of %s carry different English texts. Leave the English column as it is." % stem))
        if need:
            for f in need:
                if f not in forms:
                    out.append((first, "%s needs one line for each count form: %s. The form “%s” is missing: copy the line of %s and end its id with “-%s”." % (LANG_NAMES.get(base, "This language"), ", ".join(need), f, stem, f)))
            for f in forms:
                if f not in need:
                    out.append((first, "%s has no count form “%s” (its forms: %s). Take the line %s-%s out." % (LANG_NAMES.get(base, "This language"), f, ", ".join(need), stem, f)))
        sets.setdefault(tuple(sorted(set(forms))), []).append(first)
    if not need and len(sets) > 1:
        common = max(sets, key=lambda k: len(sets[k]))
        for k, firsts in sets.items():
            if k != common:
                for first in firsts:
                    out.append((first, "These count lines have the forms %s, most others %s. One line for each count form of the language." % (", ".join(k), ", ".join(common))))
    out.sort(key=lambda x: x[0])
    return ["Line %d: %s" % (n, m) for n, m in out], filled, total


def main(argv):
    if len(argv) != 2:
        print("Use: python3 check.py ru.tsv")
        return 2
    try:
        problems, filled, total = check(argv[1])
    except OSError as e:
        print("The file cannot be read: %s" % e.strerror)
        return 2
    for p in problems:
        print("  " + p)
    if problems:
        print("")
        print("%d of %d lines are filled in. %d thing(s) to repair." % (filled, total, len(problems)))
        return 1
    print("%d of %d lines are filled in. Nothing to repair." % (filled, total))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except BrokenPipeError:
        try:
            sys.stdout = open("/dev/null", "w")
        except OSError:
            pass
        sys.exit(0)
