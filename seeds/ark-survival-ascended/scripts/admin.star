# The Admin panel's functions (ADR-250), over the server's RCON (the rcon:
# block in seed.yaml). RCON listens only while the admin password is set.

def players(ctx):
    # ListPlayers answers one "N. Name, EOS id" line per player, or
    # "No Players Connected".
    rows = []
    for line in rcon.send("ListPlayers").splitlines():
        number, dot, rest = line.strip().partition(". ")
        if not dot or not number.isdigit():
            continue
        name, comma, eos = rest.rpartition(", ")
        if not comma or not eos.strip():
            continue
        rows.append({"name": name, "id": eos.strip()})
    return rows

def kick(ctx):
    rcon.send("KickPlayer " + ctx.row["id"])
    return "Kicked %s." % ctx.row["name"]

def ban(ctx):
    rcon.send("BanPlayer " + ctx.row["id"])
    return "Banned %s." % ctx.row["name"]

def save(ctx):
    rcon.send("SaveWorld")
    return "World saved."

def _message(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    return text

def broadcast(ctx):
    rcon.send("Broadcast " + _message(ctx))
    return "Shown to everyone on the server."

def chat(ctx):
    rcon.send("ServerChat " + _message(ctx))
    return "Posted in chat."

def set_time(ctx):
    hour, colon, minute = ctx.inputs["time"].strip().partition(":")
    if not colon or not hour.isdigit() or not minute.isdigit() or len(minute) != 2 or int(hour) > 23 or int(minute) > 59:
        fail("Write the time as hh:mm, from 00:00 to 23:59.")
    rcon.send("SetTimeOfDay %s:%s" % (hour, minute))
    return "Time set to %s:%s." % (hour, minute)
