#!/usr/bin/env python3
"""Starts Dune's on-demand maps: a stand-in for Funcom's Kubernetes API.

Funcom's battlegroup director scales the on-demand maps through Funcom's
Kubernetes operator (IGWO), reached as an in-cluster Kubernetes API. This
answers the director over HTTPS as that API would, and logs what it asks
(method, path, body; never the Authorization header) to its console and to
requests.jsonl. The director polls about once a second whether or not anybody
is travelling, so a poll that was answered is logged once per start and then
only counted, in one console line every ten minutes. requests.jsonl is kept
under 5 MB, with one older file beside it (requests.jsonl.1). Until 0.24.3
every poll was written to both, for ever: about 26 MB a day.

It answers as a cluster whose operator scales the 30 on-demand maps:

  - battlegroups/<name>: a minimal BattleGroup whose database template lists
    the on-demand maps' partitions (the director reads which partitions a map
    has from there) and no server sets. It carries no database login: the
    seed sets Database_address, which keeps the director on its own.
  - serversetscales: one ServerSetScale per on-demand map, named
    <battlegroup>-<map in lowercase, dashes>, annotated
    igw.funcom.com/map-name, at zero replicas.
  - serversetscales/<name> PATCH: applied (JSON patch or merge patch), kept in
    memory, and logged as a "scale" line naming the map and its partitions.
  - battlegroupdirectorstats/<name> PATCH: accepted.

Since 0.17.0 it is what starts those maps. Every map with a replica wanted is
a line of wanted.txt ("<map> <partition> <scale name>"), which the seed's
wanted-maps tool reads and Yggdrasil follows with one map container each
(yggdrasil ADR-247). The file is rewritten on every change and read back at
start, so a restart of this add-on keeps the maps that were wanted. A map
stops when the director scales it to zero, or when an operator releases it
(GET /release?map=<map> on port 8080, which the tool's Stop action calls).

The maps that always run (the Sietches, Overmap, Arrakeen, Harko Village, the
Deep Desert) are deliberately absent: a partition the BattleGroup does not
list is one the director leaves alone.

Run by the seed's optional igwo-probe add-on. Serves the
certificate it presents on plain HTTP as well (/ca.crt on port 8080), so it
can be copied to where the director reads it.
"""

import copy
import json
import os
import re
import ssl
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

DATA = os.environ.get("PROBE_DATA", "/data")
CERT = os.path.join(DATA, "tls.crt")
KEY = os.path.join(DATA, "tls.key")
LOG = os.path.join(DATA, "requests.jsonl")
WANTED = os.path.join(DATA, "wanted.txt")
MAX_BODY = 64 * 1024
MAX_LOG = 5 * 1024 * 1024
ROUTINE_EVERY = 600  # seconds between the console's counts of routine polls
GROUP = "igw.funcom.com/v1"
MAP_ANNOTATION = "igw.funcom.com/map-name"

# The on-demand maps and their partitions, as the director reports them in
# battlegroupdirectorstats on build 2181988 (the probe's first run).
ON_DEMAND = {
    "CB_Story_Hephaestus": 5,
    "CB_Story_Ecolab_Carthag": 6,
    "CB_Story_WaterFatManor": 7,
    "Story_ProcesVerbal": 9,
    "DLC_Story_LostHarvest_EcolabA": 10,
    "DLC_Story_LostHarvest_EcolabB": 11,
    "DLC_Story_LostHarvest_ForgottenLab": 12,
    "Story_ArtOfKanly": 13,
    "CB_Dungeon_Hephaestus": 14,
    "CB_Dungeon_OldCarthag": 15,
    "Story_Faction_Outpost_Atre": 16,
    "Story_Faction_Outpost_Hark": 17,
    "Story_HeighlinerDungeon": 18,
    "CB_Ecolab_Bronze_Green_089": 19,
    "CB_Ecolab_Bronze_Green_152": 20,
    "CB_Ecolab_Bronze_Green_024": 21,
    "CB_Ecolab_Bronze_Green_195": 22,
    "CB_Ecolab_Bronze_Green_136": 23,
    "CB_Overland_M_01": 24,
    "CB_Overland_S_04": 25,
    "CB_Overland_S_06": 26,
    "CB_Story_BanditFortress01": 27,
    "CB_Overland_S_07": 28,
    "CB_Overland_S_08": 29,
    "CB_Dungeon_ThePit": 30,
    "CB_Story_DestroyedZanovar": 31,
    "CB_Story_OrbitalMonitor": 32,
    "CB_Arrakis_Story_Paranoid_PrayerRoom": 33,
    "CB_Arrakis_Story_Glutton_DiningRoom": 34,
    "CB_Arrakis_Generic_Sietch_Room": 35,
}

lock = threading.Lock()
scales = {}  # ServerSetScale name -> object
version = [1]


def record(entry):
    line = json.dumps(entry, sort_keys=True)
    with lock:
        print("igwo-probe " + line, flush=True)
        # The log is only for reading afterwards, so a disk that refuses it
        # must not cost the director its answer.
        try:
            if os.path.exists(LOG) and os.path.getsize(LOG) + len(line) > MAX_LOG:
                os.replace(LOG, LOG + ".1")
            with open(LOG, "a", encoding="utf-8") as f:
                f.write(line + "\n")
        except OSError as e:
            print("igwo-probe could not write %s: %s" % (LOG, e), flush=True)


def trim_log():
    # A log from before 0.24.3 can be hundreds of MB: keep its newest part.
    # Renaming it aside would keep all of it for as long as the new one takes
    # to fill, which is now months.
    try:
        size = os.path.getsize(LOG)
        if size <= MAX_LOG:
            return
        with open(LOG, "rb") as f:
            f.seek(size - MAX_LOG // 2)
            f.readline()  # the rest of a line cut in half
            tail = f.read()
        with open(LOG + ".tmp", "wb") as f:
            f.write(tail)
        os.replace(LOG + ".tmp", LOG)
        print("igwo-probe trimmed requests.jsonl from %d to %d bytes" % (size, len(tail)), flush=True)
    except FileNotFoundError:
        pass
    except OSError as e:
        print("igwo-probe could not trim %s: %s" % (LOG, e), flush=True)


routine_seen = {}  # (method, kind of object) -> polls since the last count
routine_since = [time.monotonic()]


def routine(method, path, status):
    # Whether this is one of the director's polls, already logged once since
    # this add-on started. Anything it did not get a 200 for is always logged.
    _, plural, name = route(path)
    if status != 200 or (method, plural, bool(name)) not in (
            ("GET", "battlegroups", True), ("GET", "serversetscales", False),
            ("GET", "serversetscales", True), ("PATCH", "battlegroupdirectorstats", True)):
        return False
    key = "%s %s" % (method, plural)
    with lock:
        first = key not in routine_seen
        routine_seen[key] = routine_seen.get(key, 0) + 1
        if time.monotonic() - routine_since[0] >= ROUTINE_EVERY:
            print("igwo-probe %s answered since the last count: %s" % (
                now(), ", ".join("%s %d" % kv for kv in sorted(routine_seen.items()))), flush=True)
            for k in routine_seen:
                routine_seen[k] = 0
            routine_since[0] = time.monotonic()
    return not first


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def scale_name(battlegroup, map_name):
    # The director's GetServerSetScaleName: lowercase, anything outside
    # [a-z0-9-] a dash, dashes trimmed at both ends.
    return battlegroup + "-" + re.sub(r"[^a-z0-9-]", "-", map_name.lower()).strip("-")


def init_scales(battlegroup, namespace):
    for map_name in ON_DEMAND:
        name = scale_name(battlegroup, map_name)
        scales[name] = {
            "apiVersion": GROUP,
            "kind": "ServerSetScale",
            "metadata": {"name": name, "namespace": namespace, "resourceVersion": "1",
                         "annotations": {MAP_ANNOTATION: map_name}},
            "spec": {"replicas": 0, "partitions": [], "arguments": []},
        }


def wanted_lines():
    # Called with lock held.
    out = []
    for name, s in sorted(scales.items()):
        if (s["spec"].get("replicas") or 0) > 0:
            m = s["metadata"]["annotations"][MAP_ANNOTATION]
            out.append("%s %d %s" % (m, ON_DEMAND[m], name))
    return out


def write_wanted():
    # Called with lock held: the whole file, replaced at once, so a reader
    # never sees half of it.
    tmp = WANTED + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        for line in wanted_lines():
            f.write(line + "\n")
    os.replace(tmp, WANTED)


def restore_wanted():
    # Called with lock held, after init_scales.
    try:
        with open(WANTED, encoding="utf-8") as f:
            lines = f.read().split("\n")
    except FileNotFoundError:
        return
    for line in lines:
        parts = line.split()
        if len(parts) == 3 and parts[2] in scales:
            scales[parts[2]]["spec"]["replicas"] = 1
            scales[parts[2]]["spec"]["partitions"] = [int(parts[1])]


def release(map_name):
    with lock:
        for s in scales.values():
            if s["metadata"]["annotations"][MAP_ANNOTATION] == map_name:
                # Exactly what the director's own scale-down writes. A scale
                # left at zero replicas but still holding its partition reads
                # to the director as a map already on its way up, so it never
                # asks for that map again.
                s["spec"]["replicas"] = 0
                s["spec"]["partitions"] = []
                version[0] += 1
                s["metadata"]["resourceVersion"] = str(version[0])
                write_wanted()
                return True
    return False


def battlegroup_object(name, namespace):
    partitions = [{"map": m, "partitions": [{"dimension": 0, "disable": False, "id": p,
                                             "minX": "0", "minY": "0", "maxX": "1", "maxY": "1"}]}
                  for m, p in ON_DEMAND.items()]
    return {
        "apiVersion": GROUP,
        "kind": "BattleGroup",
        "metadata": {"name": name, "namespace": namespace, "resourceVersion": "1"},
        "spec": {
            "name": name,
            "stop": False,
            "storage": {"accessModes": ["ReadWriteOnce"], "class": "local-path", "size": "1G"},
            "serverGroup": {"template": {"spec": {"sets": []}}},
            "database": {"template": {"spec": {"deployment": {"spec": {"worldPartitions": partitions}}}}},
        },
        "status": {"phase": "Running"},
    }


def apply_patch(obj, content_type, patch):
    if "json-patch" in content_type:
        for op in patch:
            if op.get("op") not in ("replace", "add"):
                raise ValueError("unsupported op %r" % op.get("op"))
            keys = [k for k in op["path"].split("/") if k]
            target = obj
            for k in keys[:-1]:
                target = target.setdefault(k, {})
            target[keys[-1]] = op["value"]
    else:
        def merge(dst, src):
            for k, v in src.items():
                if isinstance(v, dict) and isinstance(dst.get(k), dict):
                    merge(dst[k], v)
                elif v is None:
                    dst.pop(k, None)
                else:
                    dst[k] = v
        merge(obj, patch)


def route(path):
    # /apis/igw.funcom.com/v1/namespaces/<ns>/<plural>[/<name>]
    parts = [p for p in path.split("?")[0].split("/") if p]
    if len(parts) >= 6 and parts[:3] == ["apis", "igw.funcom.com", "v1"] and parts[3] == "namespaces":
        return parts[4], parts[5], (parts[6] if len(parts) > 6 else None)
    return None, None, None


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        pass

    def reply(self, status, obj):
        out = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    def not_found(self, why="igwo-probe has no such object"):
        return 404, {"apiVersion": "v1", "kind": "Status", "status": "Failure",
                     "reason": "NotFound", "code": 404, "message": why}

    def answer(self, body):
        namespace, plural, name = route(self.path)
        battlegroup = os.environ.get("BATTLEGROUP", "")
        with lock:
            if battlegroup and not scales:
                init_scales(battlegroup, namespace or "funcom")
                restore_wanted()
                write_wanted()
        if plural == "battlegroups" and name and self.command == "GET":
            return 200, battlegroup_object(name, namespace), None
        if plural == "serversetscales" and not name and self.command == "GET":
            with lock:
                items = [copy.deepcopy(s) for s in scales.values()]
            return 200, {"apiVersion": GROUP, "kind": "ServerSetScaleList",
                         "metadata": {"resourceVersion": str(version[0])}, "items": items}, None
        if plural == "serversetscales" and name and self.command == "GET":
            with lock:
                s = copy.deepcopy(scales.get(name))
            return (200, s, None) if s else self.not_found() + (None,)
        if plural == "serversetscales" and name and self.command == "PATCH":
            with lock:
                s = scales.get(name)
                if not s:
                    return self.not_found() + (None,)
                before = copy.deepcopy(s["spec"])
                try:
                    apply_patch(s, self.headers.get("Content-Type", ""), json.loads(body or b"null"))
                except (ValueError, KeyError, TypeError, AttributeError) as e:
                    return 422, {"apiVersion": "v1", "kind": "Status", "status": "Failure",
                                 "reason": "Invalid", "code": 422, "message": str(e)}, None
                version[0] += 1
                s["metadata"]["resourceVersion"] = str(version[0])
                out = copy.deepcopy(s)
                write_wanted()
            event = {"t": now(), "scale": out["metadata"]["annotations"][MAP_ANNOTATION],
                     "name": name, "before": before, "after": out["spec"]}
            return 200, out, event
        if plural == "battlegroupdirectorstats" and self.command == "PATCH":
            return 200, {"apiVersion": GROUP, "kind": "BattleGroupDirectorStats",
                         "metadata": {"name": name, "namespace": namespace}}, None
        return self.not_found() + (None,)

    def handle_any(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(min(length, MAX_BODY)) if length else b""
        if length > MAX_BODY:
            self.rfile.read(length - MAX_BODY)
        headers = {k: v for k, v in self.headers.items() if k.lower() != "authorization"}
        status, obj, event = self.answer(body)
        if not routine(self.command, self.path, status):
            record({"t": now(), "method": self.command, "path": self.path, "headers": headers,
                    "body": body.decode("utf-8", "replace"), "answered": status})
        if event:
            record(event)
        self.reply(status, obj)

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = handle_any


class CertHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def do_GET(self):
        if self.path.startswith("/release?"):
            from urllib.parse import parse_qs, urlsplit
            m = (parse_qs(urlsplit(self.path).query).get("map") or [""])[0]
            ok = m in ON_DEMAND and release(m)
            if ok:
                record({"t": now(), "released": m})
            self.send_response(200 if ok else 404)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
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
    trim_log()
    api = ThreadingHTTPServer(("0.0.0.0", 443), Handler)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(CERT, KEY)
    api.socket = ctx.wrap_socket(api.socket, server_side=True)
    certs = ThreadingHTTPServer(("0.0.0.0", 8080), CertHandler)
    threading.Thread(target=certs.serve_forever, daemon=True).start()
    print("igwo-probe listening on 443 (answering as IGWO, %d on-demand maps) and 8080 (/ca.crt)"
          % len(ON_DEMAND), flush=True)
    api.serve_forever()


if __name__ == "__main__":
    sys.exit(main())
