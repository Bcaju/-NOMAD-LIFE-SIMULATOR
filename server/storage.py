"""Single room process, short explicit transactions on both backends."""
import os
import sqlite3


class Postgres:
    def __init__(self, url):
        import psycopg
        self.conn = psycopg.connect(url, autocommit=True, connect_timeout=8,
                                    options="-c statement_timeout=5000")

    def execute(self, sql, params=()):
        # Only the fixed qmark statements in rooms.py, never user input.
        return self.conn.execute(sql.replace("?", "%s"), params)

    def executescript(self, sql):
        self.conn.execute(sql)

    def __enter__(self):
        self.transaction = self.conn.transaction()
        self.transaction.__enter__()
        return self

    def __exit__(self, *args):
        return self.transaction.__exit__(*args)


def open_store():
    if "NOMAD_DATABASE_URL" in os.environ:
        url = os.environ["NOMAD_DATABASE_URL"]
        if not url.startswith(("postgres://", "postgresql://")):
            raise ValueError("NOMAD_DATABASE_URL must point to PostgreSQL")
        return Postgres(url)
    return sqlite3.connect(os.getenv("NOMAD_DB", "rooms.sqlite"))


SCHEMA = """
CREATE TABLE IF NOT EXISTS players(
 id TEXT PRIMARY KEY, secret TEXT UNIQUE, coins INTEGER DEFAULT 100,
 wool INTEGER DEFAULT 2, save TEXT DEFAULT '{}', revision INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS google_accounts(subject TEXT PRIMARY KEY, owner TEXT UNIQUE REFERENCES players(id));
CREATE TABLE IF NOT EXISTS ranch(code TEXT PRIMARY KEY, herd INTEGER DEFAULT 3,
 feed INTEGER DEFAULT 0, revenue INTEGER DEFAULT 0, last_sale INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS friends(owner TEXT, friend TEXT, PRIMARY KEY(owner,friend));
CREATE TABLE IF NOT EXISTS trucks(owner TEXT PRIMARY KEY, amount INTEGER DEFAULT 1);
"""
