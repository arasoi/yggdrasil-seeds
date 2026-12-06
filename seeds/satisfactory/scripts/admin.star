# The Admin panel's functions (ADR-250), through the server's own API (the
# api: block in seed.yaml). Every call is POST /api/v1 with the function in
# the body; Yggdrasil adds the host and the API token.

def save(ctx):
    name = ctx.inputs["name"].strip()
    if not name:
        fail("Name the save first.")
    res = api.post("/v1", json = {"function": "SaveGame", "data": {"SaveName": name}})
    if res.status < 200 or res.status > 299:
        message = ""
        if res.json and "errorMessage" in res.json:
            message = ": " + res.json["errorMessage"]
        fail("The server did not save (HTTP %d)%s." % (res.status, message))
    return "Saved as %s." % name
