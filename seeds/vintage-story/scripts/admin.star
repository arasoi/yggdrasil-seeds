# The Admin panel's functions (ADR-250), sent to the server's console. A
# command's reply is what the server prints in the next two seconds; the
# first line of each carries a date, the lines after it do not.

def _after(line, label):
    i = line.find(label)
    if i < 0:
        return None
    return line[i + len(label):].strip()

def status(ctx):
    # /stats: "Players online: 0 / 16", "Uptime: 8 days, 20 hours, ...",
    # "Last 2s Ticks/s: 30.5", among other lines.
    out = {"Online": "", "Slots": "", "Ticks": "", "Uptime": ""}
    for line in console.send("/stats").splitlines():
        v = _after(line, "Players online:")
        if v != None and "/" in v:
            parts = v.split("/")
            out["Online"] = parts[0].strip()
            out["Slots"] = parts[1].strip()
        v = _after(line, "Ticks/s:")
        if v != None:
            out["Ticks"] = v
        v = _after(line, "Uptime:")
        if v != None:
            out["Uptime"] = ", ".join(v.split(", ")[:2])
    return out

def players(ctx):
    # /list clients: one "[id] name address" line per player. A script
    # table's headers are its rows' keys; the address is never shown.
    rows = []
    for line in console.send("/list clients").splitlines():
        line = line.strip()
        if not line.startswith("[") or "]" not in line:
            continue
        head, _, rest = line.partition("]")
        if not head[1:].isdigit():
            continue
        name = rest.strip().split(" ")[0]
        if name:
            rows.append({"Player": name})
    return rows

def _name(ctx):
    name = ctx.row["Player"]
    if " " in name or "/" in name:
        fail("That player name cannot be sent.")
    return name

def kick(ctx):
    name = _name(ctx)
    console.send("/kick " + name + " Kicked by an admin")
    return "Kicked %s." % name

def ban(ctx):
    name = _name(ctx)
    console.send("/ban " + name + " Banned by an admin")
    return "Banned %s." % name

def save(ctx):
    console.send("/autosavenow")
    return "World saved."

def announce(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    console.send("/announce " + text)
    return "Posted in chat."
