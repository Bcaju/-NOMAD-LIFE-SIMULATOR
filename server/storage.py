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
