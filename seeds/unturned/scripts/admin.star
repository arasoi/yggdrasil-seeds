# The Admin panel's functions (ADR-250), sent to the server's console. Its
# commands split their arguments at "/", so nothing sent may hold one.

def players(ctx):
    # `players` prints a line per player starting with their SteamID64; the
    # rest of the line is shown as it comes. A script table's headers are its
    # rows' keys.
    rows = []
    for line in console.send("players").splitlines():
        parts = line.strip().split(" ", 1)
        if len(parts) == 2 and len(parts[0]) == 17 and parts[0].isdigit() and parts[0].startswith("7656"):
            rows.append({"Player": parts[1].strip(), "Steam ID": parts[0]})
    return rows

def kick(ctx):
    console.send("kick " + ctx.row["Steam ID"] + "/Kicked by an admin")
    return "Kicked %s." % ctx.row["Player"]

def save(ctx):
    out = console.send("save")
    if "saved" not in out.lower():
        fail("The server did not say it saved: " + out.strip())
    return "World saved."

def say(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    if "/" in text:
        fail("A message cannot hold a /.")
    console.send("say " + text)
    return "Posted in chat."

def day(ctx):
    console.send("day")
    return "It is day."
