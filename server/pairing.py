"""One browser approval per game-generated proof. Single room process."""
import hashlib
import re
import secrets
import time

pending = {}


def prune():
    now = time.monotonic()
    for key, record in list(pending.items()):
        if record["expires"] <= now:
            del pending[key]


def begin(key):
    prune()
    if not re.fullmatch("[0-9a-f]{64}", key) or key in pending or len(pending) >= 512:
        return None
    state = secrets.token_urlsafe(32)
    pending[key] = dict(state=state, expires=time.monotonic() + 300)
    return state


def approve(key, state, subject):
    prune()
    record = pending.get(key)
    if not record or record.get("state") != state:
        return False
    del record["state"]
    record.update(subject=subject, expires=time.monotonic() + 120)
    return True


def consume(proof):
    prune()
    if not isinstance(proof, str) or not re.fullmatch("[0-9a-f]{64}", proof):
        return None
    key = hashlib.sha256(proof.encode()).hexdigest()
    if "subject" not in pending.get(key, {}):
        return None
    return pending.pop(key)["subject"]
