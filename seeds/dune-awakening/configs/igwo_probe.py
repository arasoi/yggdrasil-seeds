#!/usr/bin/env python3
"""An experiment: a stand-in for Funcom's Kubernetes API that only listens.

Funcom's battlegroup director scales the on-demand maps through Funcom's
Kubernetes operator (IGWO), reached as an in-cluster Kubernetes API. This
answers the director over HTTPS as that API would, logs every request it
makes (method, path, query, body; never the Authorization header), and
answers each with what an empty cluster would: an empty list for a
collection, 404 for anything else. What the director asks for, in what
order, is what a real replacement has to answer.

Run by the seed's optional igwo-probe add-on (0.10.1, an experiment).
Serves the certificate it presents on plain HTTP as well (/ca.crt on port
8080), so it can be copied to where the director reads it.
"""

import json
import os
import ssl
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DATA = os.environ.get("PROBE_DATA", "/data")
CERT = os.path.join(DATA, "tls.crt")
KEY = os.path.join(DATA, "tls.key")
LOG = os.path.join(DATA, "requests.jsonl")
MAX_BODY = 64 * 1024

lock = threading.Lock()


def record(entry):
    line = json.dumps(entry, sort_keys=True)
    with lock:
        print("igwo-probe " + line, flush=True)
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(line + "\n")


def is_collection(path):
    # /apis/<group>/<version>[/namespaces/<ns>]/<plural>[/<name>[/<sub>]]
    parts = [p for p in path.split("?")[0].split("/") if p]
    if len(parts) >= 2 and parts[0] == "apis":
        rest = parts[3:]
    elif parts and parts[0] == "api":
        rest = parts[2:]
    else:
        return False
    if len(rest) >= 2 and rest[0] == "namespaces":
        rest = rest[2:]
    return len(rest) == 1


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        pass

    def handle_any(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(min(length, MAX_BODY)) if length else b""
        if length > MAX_BODY:
            self.rfile.read(length - MAX_BODY)
        headers = {k: v for k, v in self.headers.items() if k.lower() != "authorization"}
        path = self.path
        if is_collection(path):
            status, reply = 200, {"apiVersion": "v1", "kind": "List", "metadata": {"resourceVersion": "1"}, "items": []}
        else:
            status, reply = 404, {"apiVersion": "v1", "kind": "Status", "status": "Failure",
                                  "reason": "NotFound", "code": 404, "message": "igwo-probe has no such object"}
        record({"t": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "method": self.command,
                "path": path, "headers": headers, "body": body.decode("utf-8", "replace"), "answered": status})
        out = json.dumps(reply).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = handle_any


class CertHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def do_GET(self):
        if self.path != "/ca.crt":
            self.send_response(404)
            self.end_headers()
            return
        with open(CERT, "rb") as f:
            out = f.read()
        self.send_response(200)
        self.send_header("Content-Type", "application/x-pem-file")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)


def main():
    if not (os.path.exists(CERT) and os.path.exists(KEY)):
        raise SystemExit("no certificate in %s; the add-on's command makes one before starting this" % DATA)
    api = ThreadingHTTPServer(("0.0.0.0", 443), Handler)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(CERT, KEY)
    api.socket = ctx.wrap_socket(api.socket, server_side=True)
    certs = ThreadingHTTPServer(("0.0.0.0", 8080), CertHandler)
    threading.Thread(target=certs.serve_forever, daemon=True).start()
    print("igwo-probe listening on 443 (logging) and 8080 (/ca.crt)", flush=True)
    api.serve_forever()


if __name__ == "__main__":
    sys.exit(main())
