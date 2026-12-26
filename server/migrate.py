"""Offline transfer from a frozen SQLite backup into a new PostgreSQL database."""
import argparse
import os
import sqlite3
from contextlib import closing
from pathlib import Path

import psycopg
from storage import SCHEMA

TABLES = {
    "players": "id,secret,coins,wool,save,revision",
    "trucks": "owner,amount",
    "friends": "owner,friend",
    "ranch": "code,herd,feed,revenue,last_sale",
    "google_accounts": "subject,owner",
}


def transfer(backup, url, apply=False):
    counts = {}
    uri = Path(backup).resolve(strict=True).as_uri() + "?mode=ro"
    with closing(sqlite3.connect(uri, uri=True)) as source:
        source.execute("BEGIN")
        if source.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
            raise ValueError("Invalid SQLite backup")
        tables = {r[0] for r in source.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        if not (TABLES.keys() - {"google_accounts"}) <= tables:
            raise ValueError("Missing required tables")
        with psycopg.connect(url, connect_timeout=8) as dest:
            dest.execute("SET LOCAL lock_timeout = '5s'")
            dest.execute(SCHEMA)
            dest.execute("LOCK TABLE " + ",".join(TABLES) + " IN ACCESS EXCLUSIVE MODE")
            for table in TABLES:
                if dest.execute(f"SELECT 1 FROM {table} LIMIT 1").fetchone():
                    raise ValueError("Target must be empty")
            for table, columns in TABLES.items():
                if table not in tables:
                    continue
                select = f"SELECT {columns} FROM {table}"
                rows = source.execute(select)
                with dest.cursor().copy(f"COPY {table} ({columns}) FROM STDIN") as writer:
                    for row in rows:
                        writer.write_row(row)
                # Compare all values including Unicode saves, without printing secrets.
                order = " ORDER BY 1,2" if table == "friends" else " ORDER BY 1"
                local = source.execute(select + order).fetchall()
                remote = dest.execute(select + order).fetchall()
                if local != remote:
                    raise ValueError("Verification failed for " + table)
                counts[table] = len(local)
            if not apply:
                dest.rollback()
    return counts


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("backup")
    cli.add_argument("--apply", action="store_true")
    args = cli.parse_args()
    print(transfer(args.backup, os.environ["NOMAD_DATABASE_URL"], args.apply))
    print("Committed" if args.apply else "Verified and rolled back")
