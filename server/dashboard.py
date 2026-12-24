"""Local, read-only operations dashboard for the room service."""
import os
import sqlite3
from pathlib import Path

path = Path(os.getenv("NOMAD_DB", "rooms.sqlite")).resolve()
with sqlite3.connect(path.as_uri() + "?mode=ro", uri=True) as db:
    print("NOMAD • SERVER OVERVIEW")
    print("Accounts / coins / wool / saved careers")
    print(db.execute("SELECT COUNT(*),SUM(coins),SUM(wool),SUM(revision>0) FROM players").fetchone())
    print("Account     Coins  Wool  Trucks")
    for row in db.execute("""SELECT id,coins,wool,amount FROM players JOIN trucks ON players.id=trucks.owner
                             ORDER BY coins DESC LIMIT 20"""):
        print("%10s %6d %5d %7d" % row)
