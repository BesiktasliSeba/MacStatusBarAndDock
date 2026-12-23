#!/usr/bin/env python3
# classro-scan.py <folder of the unpacked package | .deb> [<control file>] -- 1.9.3 (451): no signed class_ro pointer in a release for iPadOS 15.
# Newer SDKs sign the pointer from an Objective-C class to its read-only data (diversity 0x61F8). iPadOS 15 reads that pointer as it is, so a class
# built that way can stop the process that loads it. Every arm64e file of the package is asked; one signed pointer is a NO-GO while the package
# supports iPadOS 15 (control: Depends: firmware (>= 15.0)). With a higher minimum the count is only said.
# Prints the files and ends with "CLASSRO: GO" (exit 0) or "CLASSRO: NO-GO" (exit 1; 2: it could not be checked: no dyld_info, a file it cannot
# read, or not one arm64e file in the package -- an unanswered question is never a GO).
import concurrent.futures, os, re, struct, subprocess, sys, tempfile

DYLD_INFO = os.environ.get("CLASSRO_DYLD_INFO") or "/usr/bin/dyld_info"
SIGNED = re.compile(rb"div=0x61F8\b", re.I)

def is_arm64e(path):
    with open(path, "rb") as f:
        h = f.read(4096)
    arm64e = lambda cpu, sub: cpu == 0x0100000C and sub & 0xFFFFFF == 2
    if len(h) < 32:
        return False
    if h[:4] == b"\xcf\xfa\xed\xfe":
        return arm64e(*struct.unpack("<II", h[4:12]))
    if h[:4] in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
        n, step = struct.unpack(">I", h[4:8])[0], 20 if h[3] == 0xBE else 32
        return n < 40 and any(arm64e(*struct.unpack(">II", h[8 + i * step:16 + i * step])) for i in range(n))
    return False

def ask(path):
    r = subprocess.run([DYLD_INFO, "-arch", "arm64e", "-fixups", path], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
    if r.returncode or not r.stdout.strip():
        raise RuntimeError("dyld_info could not read it (%s)" % (r.stderr.decode("utf-8", "replace").strip()[:120] or "no answer, exit %d" % r.returncode))
    return len(SIGNED.findall(r.stdout))

def unpack(deb, to):
    subprocess.run(["/usr/bin/ar", "-x", deb], cwd=to, check=True)
    for part, name in (("data", "d"), ("control", "c")):
        tar = [f for f in os.listdir(to) if f.startswith(part + ".tar")]
        os.mkdir(os.path.join(to, name))
        subprocess.run(["/usr/bin/tar", "-xf", os.path.join(to, tar[0]), "-C", os.path.join(to, name)], check=True)
    return os.path.join(to, "d"), os.path.join(to, "c", "control")

def check(folder, control):
    low = None
    if control:
        m = re.search(r"^Depends:.*\bfirmware \(>=\s*(\d+)", open(control, encoding="utf-8", errors="replace").read(), re.M)
        low = int(m.group(1)) if m else None
    files = sorted(p for base, _, names in os.walk(folder) for p in (os.path.join(base, n) for n in names) if not os.path.islink(p) and is_arm64e(p))
    if not files:
        print("no arm64e file in the package: nothing was checked"); return 2
    total = 0; unread = 0
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for p, job in [(p, pool.submit(ask, p)) for p in files]:
            name = os.path.relpath(p, folder)
            try:
                n = job.result()
            except Exception as e:
                print("NOT READ  %s: %s" % (name, e)); unread += 1; continue
            if n:
                print("SIGNED %4d  %s" % (n, name)); total += n
    print("%d signed class_ro pointer(s) in %d arm64e files; the package's lowest iPadOS: %s" % (total, len(files), low or "not said"))
    if unread:
        return 2
    return 1 if total and (low is None or low < 16) else 0

def main():
    a = sys.argv[1:]
    if not 1 <= len(a) <= 2:
        print("usage: classro-scan.py <unpacked folder | .deb> [<control file>]"); return 2
    if not os.access(DYLD_INFO, os.X_OK):
        print("no %s on this Mac: the package could not be checked" % DYLD_INFO); return 2
    if os.path.isdir(a[0]):
        return check(a[0], a[1] if len(a) > 1 else None)
    with tempfile.TemporaryDirectory() as t:
        folder, control = unpack(os.path.abspath(a[0]), t)
        return check(folder, a[1] if len(a) > 1 else control)

try:
    rc = main()
except Exception as e:
    print("could not check: %s: %s" % (type(e).__name__, e)); rc = 2
print("CLASSRO: GO" if rc == 0 else "CLASSRO: NO-GO")
sys.exit(rc)
