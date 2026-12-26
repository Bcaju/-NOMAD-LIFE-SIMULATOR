"""Local-only Android smoke fixture. Simulate browser approval after first poll."""
import asyncio
import hashlib
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "server"))
assert os.environ["NOMAD_BIND"] == "127.0.0.1" and os.environ["NOMAD_DB"] == ":memory:"
assert "NOMAD_DATABASE_URL" not in os.environ
import rooms
import pairing

original = pairing.consume


def auto_approve(proof):
    subject = original(proof)
    if subject:
        return subject
    key = hashlib.sha256(proof.encode()).hexdigest()
    assert pairing.approve(key, pairing.begin(key), "android-fixture")
    return None


pairing.consume = auto_approve
asyncio.run(rooms.main())
