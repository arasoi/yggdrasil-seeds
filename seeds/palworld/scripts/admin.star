# The Admin panel's functions (ADR-250), over the server's RCON (the rcon:
# block in seed.yaml). Palworld listens for RCON only with Enable RCON on and
# an admin password set, after a rebuild.

def _steam(value):
    value = value.strip()
    if value.startswith("steam_"):
        value = value[len("steam_"):]
    return value

def players(ctx):
    # ShowPlayers answers a "name,playeruid,steamid" header, then one line per
    # player; a name may hold a comma, so the line is split from the right. A
    # script table's headers are its rows' keys.
    rows = []
    for line in rcon.send("ShowPlayers").splitlines():
        parts = line.strip().rsplit(",", 2)
        if len(parts) != 3 or parts[0] == "name":
            continue
        steam = _steam(parts[2])
        if not steam.isdigit():
            continue
        rows.append({"Player": parts[0], "Steam ID": steam})
    return rows

def kick(ctx):
    rcon.send("KickPlayer steam_" + ctx.row["Steam ID"])
    return "Kicked %s." % ctx.row["Player"]

def ban(ctx):
    rcon.send("BanPlayer steam_" + ctx.row["Steam ID"])
    return "Banned %s." % ctx.row["Player"]

def save(ctx):
    rcon.send("Save")
    return "World saved."

def broadcast(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    # Palworld's RCON cuts a broadcast at its first space.
    rcon.send("Broadcast " + text.replace(" ", "_"))
    return "Shown to everyone online."
