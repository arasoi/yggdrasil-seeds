#!/usr/bin/env python3
"""Register this server's Sietch with the battlegroup's database.

A Sietch is one dimension of Survival_1 (a copy of the Hagga Basin), with
its own map server, its own world_partition row and a label that is the
name players see -- the way Funcom's battlegroup editor and the DASH
project's sietches.sh add one. In Yggdrasil each Sietch is a member of the
battlegroup's cluster (ADR-228): the host, ordinal 0, is dimension 0 and
partition 1 from Funcom's template, which the partitions step writes; a
later member, ordinal N, is dimension N and partition 1000 + N, the number
its map server is started with.

A Sietch also has its own Polar Sink (PolarCap_1, from build 27097813), an
instanced survival map like the Hagga Basin: the host's is partition 38 from
the template, dimension 0, and member N's is dimension N, partition
2000 + N. Funcom gives PolarCap_1 the same ClassicalInstancing mode Survival_1
has, where every dimension is a server of its own.

Runs on every start of every member (once: true), before its map server.
On a member the database is the host's, reached over the cluster's shared
network, and may not be up yet (the host starting, or restarting under
this member), so connecting is retried for a while. It only ever adds this
member's own row or unblocks it, and sets its label when a name is given;
an empty name leaves the game's own (Abbir, Alraab, ...). It never deletes
a row: a Sietch's bases survive its member being removed and added again.
"""

import os
import sys
import time

import psycopg2

PARTITION_BASE = 1000
POLAR_PARTITION = 38
POLAR_PARTITION_BASE = 2000
CONNECT_FOR_SECONDS = 600


def connect():
    deadline = time.monotonic() + CONNECT_FOR_SECONDS
    while True:
        try:
            return psycopg2.connect(
                host=os.environ.get("PGHOST", "postgres"),
                port=int(os.environ.get("PGPORT", "5432")),
                user=os.environ.get("PGUSER", "dune"),
                password=os.environ["PGPASSWORD"],
                dbname=os.environ.get("PGDATABASE", "dune"),
                connect_timeout=5,
            )
        except psycopg2.OperationalError as err:
            if time.monotonic() > deadline:
                raise SystemExit("the battlegroup's database did not answer: %s" % err)
            print("waiting for the battlegroup's database: %s" % str(err).strip())
            time.sleep(5)


def main():
    ordinal = int(os.environ.get("DUNE_SIETCH_ORDINAL") or "0")
    label = (os.environ.get("DUNE_SIETCH_LABEL") or "").strip()
    if ordinal < 0 or ordinal > 99:
        raise SystemExit("Sietch number %d is outside 0..99" % ordinal)
    partition_id = 1 if ordinal == 0 else PARTITION_BASE + ordinal
    polar_id = POLAR_PARTITION if ordinal == 0 else POLAR_PARTITION_BASE + ordinal

    conn = connect()
    with conn, conn.cursor() as cur:
        cur.execute("SET search_path TO dune, public")
        if ordinal > 0:
            if not add_dimension(cur, "Survival_1", partition_id, ordinal):
                raise SystemExit("the battlegroup has no Survival_1 dimension 0 yet; start its host first")
            if not add_dimension(cur, "PolarCap_1", polar_id, ordinal):
                print("the battlegroup has no PolarCap_1 dimension 0; this Sietch has no Polar Sink")
            cur.execute(
                "SELECT setval(pg_get_serial_sequence('world_partition', 'partition_id'),"
                " GREATEST((SELECT max(partition_id) FROM world_partition), 1))"
            )
        if label:
            cur.execute("UPDATE world_partition SET label = %s WHERE partition_id = %s", (label, partition_id))
        cur.execute("SELECT update_partition_labels(false)")
        cur.execute("SELECT label FROM world_partition WHERE partition_id = %s", (partition_id,))
        named = cur.fetchone()
        cur.execute("SELECT 1 FROM world_partition WHERE partition_id = %s", (polar_id,))
        polar = cur.fetchone() is not None
    conn.close()
    print("Sietch %d is partition %d, %s" % (ordinal, partition_id, named[0] if named else "unnamed"))
    if polar:
        print("its Polar Sink is partition %d" % polar_id)


def add_dimension(cur, world_map, partition_id, ordinal):
    """Add (or unblock) dimension ordinal of world_map as partition_id,
    copying dimension 0's definition. False when there is no dimension 0."""
    cur.execute(
        "SELECT partition_definition::text FROM world_partition"
        " WHERE map = %s AND dimension_index = 0 ORDER BY partition_id LIMIT 1",
        (world_map,),
    )
    row = cur.fetchone()
    if row is None:
        return False
    cur.execute(
        "INSERT INTO world_partition"
        " (partition_id, map, partition_definition, dimension_index, blocked)"
        " VALUES (%s, %s, %s::jsonb, %s, false)"
        " ON CONFLICT (partition_id) DO UPDATE SET blocked = false",
        (partition_id, world_map, row[0], ordinal),
    )
    return True


if __name__ == "__main__":
    sys.exit(main())
