# The Admin panel's functions (ADR-250), over Palworld's REST API (the api:
# block in seed.yaml, ADR-258). Yggdrasil adds the host and the credential.

def _ok(res, what):
    if res.status < 200 or res.status > 299:
        fail("The game refused to %s (HTTP %d)." % (what, res.status))

def players(ctx):
    # A script table's headers are its rows' keys.
    res = api.get("/players")
    _ok(res, "list its players")
    rows = []
    for p in (res.json or {}).get("players", []):
        rows.append({
            "Player": p.get("name", ""),
            "Level": str(p.get("level", "")),
            "Ping": str(int(p.get("ping", 0))),
            "User ID": p.get("userId", ""),
        })
    return rows

def kick(ctx):
    _ok(api.post("/kick", json = {"userid": ctx.row["User ID"], "message": "You were kicked by an admin."}), "kick them")
    return "Kicked %s." % ctx.row["Player"]

def ban(ctx):
    _ok(api.post("/ban", json = {"userid": ctx.row["User ID"], "message": "You were banned by an admin."}), "ban them")
    return "Banned %s." % ctx.row["Player"]

def save(ctx):
    _ok(api.post("/save"), "save the world")
    return "World saved."

def announce(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    _ok(api.post("/announce", json = {"message": text}), "announce it")
    return "Shown to everyone online."
