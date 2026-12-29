# The Admin panel's functions (ADR-250), sent to bedrock_server's console.
# `list` answers "There are N/M players online:" and the names on the next
# line, comma-separated; a command's reply is what the server prints in the
# next two seconds.

def _quoted(name):
    if '"' in name:
        fail("A gamertag holding a quotation mark cannot be sent.")
    return '"' + name + '"'

def players(ctx):
    # A script table's headers are its rows' keys.
    lines = console.send("list").splitlines()
    rows = []
    for i in range(len(lines)):
        if "players online:" not in lines[i]:
            continue
        if i + 1 < len(lines):
            names = lines[i + 1]
            if "]" in names and names.startswith("["):
                names = ""
            for name in names.split(","):
                name = name.strip()
                if name:
                    rows.append({"Player": name})
        break
    return rows

def kick(ctx):
    console.send("kick " + _quoted(ctx.row["Player"]))
    return "Kicked %s." % ctx.row["Player"]

def op(ctx):
    console.send("op " + _quoted(ctx.row["Player"]))
    return "%s is an operator." % ctx.row["Player"]

def say(ctx):
    text = ctx.inputs["message"].strip()
    if not text:
        fail("Write a message first.")
    console.send("say " + text)
    return "Posted in chat."

def day(ctx):
    console.send("time set day")
    return "It is day."

def clear_weather(ctx):
    console.send("weather clear")
    return "The weather is clear."
