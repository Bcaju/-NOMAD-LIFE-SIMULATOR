"""Run with PYTHONPATH=server against a new disposable PostgreSQL database."""
import os
import sqlite3
import tempfile
from pathlib import Path
import psycopg
from migrate import transfer
from storage import SCHEMA

url = os.environ["NOMAD_TEST_DATABASE_URL"]
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / "test.sqlite"
    with sqlite3.connect(path) as db:
        db.executescript(SCHEMA)
        db.execute("INSERT INTO players (id,secret,save) VALUES ('test','hash','Монгол')")
        db.execute("INSERT INTO trucks VALUES ('test',2)")
        db.execute("INSERT INTO ranch(code) VALUES ('MONGOLIA')")
        db.execute("DROP TABLE google_accounts")
    assert transfer(path, url)["players"] == 1
    with sqlite3.connect(path) as db:
        db.executescript(SCHEMA)
        db.execute("INSERT INTO google_accounts VALUES ('sub','missing')")
    try:
        transfer(path, url, True)
    except psycopg.errors.ForeignKeyViolation:
        pass
    else:
        raise AssertionError("accepted invalid account")
    with sqlite3.connect(path) as db:
        db.execute("UPDATE google_accounts SET owner='test'")
    assert transfer(path, url, True)["google_accounts"] == 1
    try:
        transfer(path, url, True)
    except ValueError as exc:
        assert "empty" in str(exc)
    else:
        raise AssertionError("accepted populated DB")
    with psycopg.connect(url) as conn:
        assert conn.execute("SELECT save FROM players WHERE id='test'").fetchone() == ("Монгол",)
print("PASS legacy preview, atomic rollback, verified copy and overwrite refusal")
