#!/usr/bin/env python3
# test-webapptool-http.py -- the stand-in download server of tools/test-webapptool.sh (127.0.0.1, a free port written to <dir>/port).
# Serves <dir>/srv/<name> with Range (206 / 416), /redirect/<name> (302 to /<name>, as GitHub's release links do), /whole/<name> (Range
# ignored: 200 with the whole file), /slow/<name> (as /<name>, 32 KB every 0.25 s: a download that takes a while), /badrange/<name> (a Range
# answered with 206 but the whole file and a Content-Range from 0, as a wrong proxy would). 314 (review 311 S3): /big/<name> (a 200 that says
# and sends 1 MB more than the file), /nolen/<name> (a 200 without a length, 4 MB more than the file, the end told by closing), /star/<name> (a
# Range answered with 206 whose Content-Range does not name the size: "/*"), /loop/<n>/<name> (n redirects, then <name>), /gz/<name> (a 200
# sent gzip-encoded: its Content-Length is the encoded size, the client decodes it). Every request is one
# line in <dir>/http.log: path, Range header, status.
import gzip, http.server, os, re, socketserver, sys, time

D = sys.argv[1]

class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def note(self, code):
        with open(os.path.join(D, "http.log"), "a") as f:
            f.write("%s range=%s status=%d\n" % (self.path, self.headers.get("Range", "-"), code))

    def do_GET(self):
        p = self.path
        if p.startswith("/redirect/"):
            self.note(302)
            self.send_response(302)
            self.send_header("Location", "/" + p[len("/redirect/"):])
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        m = re.match(r"/loop/(\d+)/(.+)$", p)
        if m:
            n = int(m.group(1))
            self.note(302)
            self.send_response(302)
            self.send_header("Location", ("/loop/%d/%s" % (n - 1, m.group(2))) if n > 1 else "/" + m.group(2))
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        whole = p.startswith("/whole/")
        big = p.startswith("/big/")
        nolen = p.startswith("/nolen/")
        star = p.startswith("/star/")
        gz = p.startswith("/gz/")
        slow = p.startswith("/slow/")
        badrange = p.startswith("/badrange/")
        name = p.split("/")[-1]
        f = os.path.join(D, "srv", os.path.basename(name))
        if not os.path.isfile(f):
            self.note(404)
            self.send_error(404)
            return
        data = open(f, "rb").read()
        r = self.headers.get("Range")
        m = re.match(r"bytes=(\d+)-$", r or "")
        if m and badrange:
            body = data
            self.note(206)
            self.send_response(206)
            self.send_header("Content-Range", "bytes 0-%d/%d" % (len(data) - 1, len(data)))
        elif m and not whole and not big and not nolen:
            start = int(m.group(1))
            if start >= len(data):
                self.note(416)
                self.send_response(416)
                self.send_header("Content-Range", "bytes */%d" % len(data))
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            body = data[start:]
            self.note(206)
            self.send_response(206)
            self.send_header("Content-Range", ("bytes %d-%d/*" % (start, len(data) - 1)) if star else ("bytes %d-%d/%d" % (start, len(data) - 1, len(data))))
        else:
            body = data + (b"\0" * (1 << 20) if big else b"\0" * (4 << 20) if nolen else b"")
            if gz:
                body = gzip.compress(body)
            self.note(200)
            self.send_response(200)
            if gz:
                self.send_header("Content-Encoding", "gzip")
        self.send_header("Content-Type", "application/octet-stream")
        if not nolen:
            self.send_header("Content-Length", str(len(body)))
        else:
            self.send_header("Connection", "close")
            self.close_connection = True
        self.end_headers()
        try:
            step = 32768 if slow else 65536
            for i in range(0, len(body), step):
                self.wfile.write(body[i:i + step])
                if slow:
                    self.wfile.flush()
                    time.sleep(0.25)
        except (BrokenPipeError, ConnectionResetError):
            pass

class S(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

s = S(("127.0.0.1", 0), H)
with open(os.path.join(D, "port.tmp"), "w") as f:
    f.write(str(s.server_address[1]))
os.replace(os.path.join(D, "port.tmp"), os.path.join(D, "port"))
s.serve_forever()
