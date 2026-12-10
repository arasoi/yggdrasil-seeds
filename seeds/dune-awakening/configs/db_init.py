#!/usr/bin/env python3
"""Run Funcom's updatedb with the market's own schema set aside.

Funcom's updatedb.py, when a build carries a schema patch it has not applied,
dumps the live database and replays that dump into a temporary one to test the
patches. It keeps only its own schema's CREATE statements, so anything else in
the database makes the replay fail with `schema "ygg" does not exist`. The
market add-on keeps its tables and functions in exactly such a schema (ygg),
and on a build with no pending patch updatedb returns before the replay, which
is why the market worked until the first update that had one (seen on 2201293).

This wrapper dumps schema ygg to a file in the volume, drops it, runs updatedb
with the arguments it was given, and restores the schema whatever happened, so
nothing of the market is lost and Funcom's tool sees a database it understands.
The market's tables are small (its settings, price list and state); the game
never reads them.

Safe to run again after an interruption: a dump file with no schema in the
database means the last run stopped between the drop and the restore, and the
restore is done at the end of this one. A dump file and a schema both present
means a restore finished and the file is stale.
"""

import os
import subprocess
import sys

import psycopg2

SCHEMA = "ygg"
DUMP = "/ygg/ygg-parked.sql"
UPDATEDB = "/root/PSQL/updatedb.py"


def connect():
    return psycopg2.connect(
        host=os.environ["PGHOST"],
        port=os.environ.get("PGPORT", "5432"),
        user=os.environ["PGUSER"],
        password=os.environ["PGPASSWORD"],
        dbname=os.environ["PGDATABASE"],
    )


def schema_exists():
    conn = connect()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT 1 FROM pg_namespace WHERE nspname = %s", (SCHEMA,))
            return cur.fetchone() is not None
    finally:
        conn.close()


def drop_schema():
    conn = connect()
    try:
        conn.autocommit = True
        with conn.cursor() as cur:
            # Nothing outside ygg depends on it: its functions read the game's
            # tables, the game never reads them.
            cur.execute("DROP SCHEMA %s CASCADE" % SCHEMA)
    finally:
        conn.close()


def park():
    """Dump and drop schema ygg. Returns True if it was parked by this run."""
    if not schema_exists():
        return False
    print("[db-init] setting the market's schema (%s) aside" % SCHEMA, flush=True)
    subprocess.run(
        ["/usr/bin/pg_dump", "-h", os.environ["PGHOST"], "-p", os.environ.get("PGPORT", "5432"),
         "-U", os.environ["PGUSER"], "-d", os.environ["PGDATABASE"], "-w",
         "-n", SCHEMA, "--no-owner", "-f", DUMP + ".new"],
        check=True,
    )
    os.replace(DUMP + ".new", DUMP)
    drop_schema()
    return True


def restore():
    """Restore schema ygg from the dump if it is not in the database."""
    if not os.path.exists(DUMP):
        return
    if schema_exists():
        os.remove(DUMP)  # a restore already finished; the file is stale
        return
    print("[db-init] restoring the market's schema (%s)" % SCHEMA, flush=True)
    subprocess.run(
        ["/usr/bin/psql", "-h", os.environ["PGHOST"], "-p", os.environ.get("PGPORT", "5432"),
         "-U", os.environ["PGUSER"], "-d", os.environ["PGDATABASE"], "-w",
         "-v", "ON_ERROR_STOP=1", "-q", "-f", DUMP],
        check=True, stdout=subprocess.DEVNULL,
    )
    # Kept beside the live copy until the next update replaces it.
    os.replace(DUMP, DUMP + ".last")


def main():
    try:
        park()
    except Exception as exc:  # parking failed: run updatedb anyway, as before
        print("[db-init] could not set the market's schema aside: %s" % exc, flush=True)
    script = UPDATEDB if os.path.exists(UPDATEDB) else "updatedb.py"
    code = subprocess.run([sys.executable, script] + sys.argv[1:]).returncode
    try:
        restore()
    except Exception as exc:
        print("[db-init] could not restore the market's schema: %s" % exc, flush=True)
        return code or 1
    return code


if __name__ == "__main__":
    sys.exit(main())
