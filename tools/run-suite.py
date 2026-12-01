#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# run-suite.py (tools/run-suite.sh): the Mac tests, picked and run in one go.
#   run-suite.sh [--changed BASE | --all | --pure-c | TEST...] [--tier fast|full] [--asan] [-j N] [--timeout S] [--mem-mb M] [--list] [--json]
#     --changed BASE  the tests a change touches: tools/test-* files changed themselves, and every test naming a changed source file
#                     (git diff BASE, the working tree's own changes and new files included)
#     --all           every tools/test-*.sh;  --pure-c  the C suites (a test-*.c, no Objective-C or Mac Catalyst build in the script)
#     --tier fast     leave out the Mac Catalyst (UIKit) tests; full (default) keeps them
#     --asan          build each test with AddressSanitizer + UndefinedBehaviorSanitizer (a clang in front on PATH adds
#                     -fsanitize=address,undefined; Mac Catalyst builds are left as they are); a sanitizer report fails the test
#     -j N            tests at once (default 2: memory); --timeout S per test (default 300); --mem-mb M resident per test (default 1536)
#     --list          print the tests picked, run nothing;  --json  one JSON object instead of lines
# Each test runs with bash in its own session; one over its time or memory is stopped (each of its processes ended by pid, TERM then KILL),
# and whatever a test leaves running is ended the same way. Exit 0 when every test passed, 1 otherwise, 2 on a usage error.
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(ROOT, "tools")
SOURCE_EXT = (".x", ".xm", ".h", ".m", ".mm", ".c", ".plist", ".py")
SAN_FLAGS = "-fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer"


def all_tests():
    return sorted("tools/" + f for f in os.listdir(TOOLS) if f.startswith("test-") and f.endswith(".sh"))


def text(rel):
    try:
        return open(os.path.join(ROOT, rel), encoding="utf-8", errors="replace").read()
    except OSError:
        return ""


def is_catalyst(rel):
    return "macabi" in text(rel)


def is_pure_c(rel):
    base = rel[:-3]
    if not os.path.isfile(os.path.join(ROOT, base + ".c")):
        return False
    t = text(rel)
    return "macabi" not in t and not re.search(r"\.mm?\b", t)


def git_lines(*args):
    r = subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("run-suite: git %s: %s" % (" ".join(args), r.stderr.strip()))
    return [x for x in r.stdout.splitlines() if x.strip()]


def changed_tests(base):
    files = set(git_lines("diff", "--name-only", base)) | set(git_lines("diff", "--name-only")) | \
        set(git_lines("ls-files", "--others", "--exclude-standard"))
    tests = set()
    names = set()
    for f in files:
        if f.startswith("tools/test-"):
            sh = re.sub(r"(\.inc)?\.[a-z]+$", "", f)
            sh = re.sub(r"-(sim|live|back|unit)$", "", sh) + ".sh"
            if os.path.isfile(os.path.join(ROOT, f[:-3] + ".sh" if f.endswith(".sh") else sh)):
                tests.add(f if f.endswith(".sh") else sh)
        elif f.endswith(SOURCE_EXT):
            names.add(os.path.basename(f))
    if names:
        rx = re.compile(r"(?<![\w.-])(" + "|".join(re.escape(n) for n in sorted(names)) + r")(?![\w-])")
        for t in all_tests():
            if rx.search(text(t)):
                tests.add(t)
    return sorted(t for t in tests if os.path.isfile(os.path.join(ROOT, t))), sorted(files)


def asan_dir():
    """a directory with clang / cc that add the sanitizers to a build (Mac Catalyst builds passed through)"""
    real = subprocess.run(["xcrun", "-f", "clang"], capture_output=True, text=True).stdout.strip() or "/usr/bin/clang"
    d = tempfile.mkdtemp(prefix="run-suite-asan.")
    body = ("#!/bin/bash\n"
            "case \" $* \" in *macabi*|*' -E '*|*' -M '*|*' -MM '*) exec %s \"$@\" ;; esac\n"
            "exec %s \"$@\" %s\n") % (real, real, SAN_FLAGS)
    for n in ("clang", "cc"):
        p = os.path.join(d, n)
        open(p, "w").write(body)
        os.chmod(p, 0o755)
    return d


def pids_of_session(sid):
    out = []
    r = subprocess.run(["/bin/ps", "-A", "-o", "pid="], capture_output=True, text=True)
    for x in r.stdout.split():
        try:
            pid = int(x)
            if os.getsid(pid) == sid:
                out.append(pid)
        except (ValueError, OSError):
            pass
    return out


def rss_kb(pids):
    if not pids:
        return 0
    r = subprocess.run(["/bin/ps", "-o", "rss=", "-p", ",".join(str(p) for p in pids)], capture_output=True, text=True)
    return sum(int(x) for x in r.stdout.split() if x.isdigit())


def end_pids(pids):
    pids = [p for p in pids if p != os.getpid()]
    for p in pids:
        try:
            os.kill(p, signal.SIGTERM)
        except OSError:
            pass
    t = time.time() + 2.0
    while time.time() < t and any(alive(p) for p in pids):
        time.sleep(0.1)
    for p in pids:
        if alive(p):
            try:
                os.kill(p, signal.SIGKILL)
            except OSError:
                pass


def alive(p):
    try:
        os.kill(p, 0)
        return True
    except OSError:
        return False


SAN_REPORT = re.compile(r"ERROR: AddressSanitizer|runtime error:|ERROR: UndefinedBehaviorSanitizer|SUMMARY: (Address|UndefinedBehavior)Sanitizer")


def run(tests, jobs, timeout, mem_mb, asan):
    env = dict(os.environ)
    env.pop("PYTHONPATH", None)
    sd = None
    if asan:
        sd = asan_dir()
        env["PATH"] = sd + os.pathsep + env.get("PATH", "/usr/bin:/bin")
        env["ASAN_OPTIONS"] = "detect_leaks=0:halt_on_error=1:abort_on_error=0:exitcode=86"
        env["UBSAN_OPTIONS"] = "halt_on_error=1:print_stacktrace=1"
    todo, running, results = list(tests), [], []
    t0 = time.time()
    while todo or running:
        while todo and len(running) < jobs:
            t = todo.pop(0)
            log = tempfile.NamedTemporaryFile(prefix="run-suite.", suffix=".log", delete=False)
            p = subprocess.Popen(["/bin/bash", t], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, env=env,
                                 start_new_session=True)
            running.append([t, p, time.time(), log, 0])
        time.sleep(0.25)
        for r in list(running):
            t, p, st, log, peak = r
            pids = pids_of_session(p.pid)
            kb = rss_kb(pids)
            r[4] = peak = max(peak, kb)
            why = None
            if p.poll() is None:
                if kb > mem_mb * 1024:
                    why = "over %d MB resident (%d MB)" % (mem_mb, kb // 1024)
                elif time.time() - st > timeout:
                    why = "still running after %.0f s" % timeout
                if not why:
                    continue
                end_pids(pids)
                try:
                    p.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    pass
            left = [x for x in pids_of_session(p.pid) if x != p.pid]
            if left:
                end_pids(left)
            log.close()
            out = open(log.name, errors="replace").read()
            os.unlink(log.name)
            san = bool(asan and SAN_REPORT.search(out))
            ok = why is None and p.returncode == 0 and not san
            if not ok and not why:
                why = "a sanitizer report" if san else "exit %s" % p.returncode
            tail = [l for l in out.splitlines() if SAN_REPORT.search(l)][:4] if san else out.strip().splitlines()[-8:]
            results.append({"test": t, "ok": ok, "why": why or "", "seconds": round(time.time() - st, 1), "peak_mb": round(peak / 1024.0, 1),
                            "left_running": len(left), "tail": tail})
            running.remove(r)
    if sd:
        for n in os.listdir(sd):
            os.unlink(os.path.join(sd, n))
        os.rmdir(sd)
    results.sort(key=lambda x: tests.index(x["test"]))
    return results, round(time.time() - t0, 1)


def main():
    a = sys.argv[1:]
    mode, base, tier, asan, jobs, timeout, mem_mb, listing, as_json, named = None, None, "full", False, 2, 300.0, 1536, False, False, []
    try:
        i = 0
        while i < len(a):
            x = a[i]
            if x == "--changed":
                mode, base = "changed", a[i + 1]; i += 2; continue
            if x in ("--all", "--pure-c"):
                mode = x[2:]
            elif x == "--tier":
                tier = a[i + 1]; i += 2
                if tier not in ("fast", "full"):
                    raise ValueError
                continue
            elif x == "--asan":
                asan = True
            elif x in ("-j", "--jobs"):
                jobs = max(1, int(a[i + 1])); i += 2; continue
            elif x == "--timeout":
                timeout = float(a[i + 1]); i += 2; continue
            elif x == "--mem-mb":
                mem_mb = int(a[i + 1]); i += 2; continue
            elif x == "--list":
                listing = True
            elif x == "--json":
                as_json = True
            elif x in ("-h", "--help"):
                print(open(__file__).read().split("\nimport ", 1)[0].split("\n", 2)[2].replace("# ", "").replace("#", ""))
                return 0
            elif x.startswith("-"):
                raise ValueError
            else:
                named.append(x if x.startswith("tools/") else "tools/" + (x if x.endswith(".sh") else x + ".sh"))
            i += 1
    except (IndexError, ValueError):
        print("usage: run-suite.sh [--changed BASE | --all | --pure-c | TEST...] [--tier fast|full] [--asan] [-j N] [--timeout S] [--mem-mb M] "
              "[--list] [--json]", file=sys.stderr)
        return 2
    changed = []
    if mode == "changed":
        tests, changed = changed_tests(base)
    elif mode == "all":
        tests = all_tests()
    elif mode == "pure-c":
        tests = [t for t in all_tests() if is_pure_c(t)]
    elif named:
        tests = named
        missing = [t for t in tests if not os.path.isfile(os.path.join(ROOT, t))]
        if missing:
            print("run-suite: no such test: %s" % " ".join(missing), file=sys.stderr)
            return 2
    else:
        print("run-suite: say which tests (--changed BASE, --all, --pure-c or names)", file=sys.stderr)
        return 2
    if tier == "fast":
        tests = [t for t in tests if not is_catalyst(t)]
    if listing:
        for t in tests:
            print(t)
        print("run-suite: %d test(s)%s" % (len(tests), " for %d changed file(s)" % len(changed) if mode == "changed" else ""))
        return 0
    results, wall = run(tests, jobs, timeout, mem_mb, asan)
    fails = [r for r in results if not r["ok"]]
    if as_json:
        print(json.dumps({"tests": results, "failed": len(fails), "wall_seconds": wall, "asan": asan, "jobs": jobs,
                          "peak_mb": max([r["peak_mb"] for r in results] or [0])}))
    else:
        for r in results:
            print("%s  %s (%.1f s, peak %.0f MB%s)" % ("PASS" if r["ok"] else "FAIL", r["test"], r["seconds"], r["peak_mb"],
                                                      "" if r["ok"] else "; " + r["why"]))
            if not r["ok"]:
                for line in r["tail"]:
                    print("      " + line[:220])
            if r["left_running"]:
                print("      (ended %d process(es) it left running)" % r["left_running"])
        print("run-suite: %d/%d passed in %.1f s (%s, -j %d)" % (len(results) - len(fails), len(results), wall, "ASan + UBSan" if asan else "plain", jobs))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
