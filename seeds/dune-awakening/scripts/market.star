# The Market add-on's schedule (ADR-252): restock, then buy back, every
# interval_minutes of ygg.market_config while auto is on. A trigger runs tick
# every minute; the store remembers when the market last ran, so a change of
# interval in the Market tool applies at once. The work itself is market.sh's,
# run in the add-on's container, as the Market tool's buttons run it.

def tick(ctx):
    game = db.query("select case when to_regclass('dune.dune_exchanges') is null then 0 else 1 end as ready")
    if game[0]["ready"] != "1":
        return "waiting for the game's database"

    auto, minutes = True, 15
    cfg = db.query("select case when to_regclass('ygg.market_config') is null then 0 else 1 end as ready")
    if cfg[0]["ready"] == "1":
        rows = db.query("select case when auto then 1 else 0 end as auto, interval_minutes from ygg.market_config where id = 1")
        if rows:
            auto = rows[0]["auto"] == "1"
            if rows[0]["interval_minutes"]:
                minutes = int(rows[0]["interval_minutes"])
    if minutes < 1:
        minutes = 15
    if not auto:
        return "paused"
    last = kv.get("last_run", 0)
    if ctx.now - last < minutes * 60:
        return "next run in %d min" % ((last + minutes * 60 - ctx.now + 59) // 60)

    # Recorded whatever the outcome, so a failing restock waits its interval
    # as the old loop did rather than retrying every minute.
    kv.set("last_run", ctx.now)
    said = []
    for step in ["restock", "buyback"]:
        out = exec.run("market", ["sh", "/ygg/market.sh", step])
        text = out.output.strip()
        if out.code != 0:
            said.append("%s failed: %s" % (step, text or "exit %d" % out.code))
            break
        if text:
            said.append(text)
    return " / ".join(said) or "done"
