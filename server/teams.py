"""Ephemeral two-player activities. Only authenticated room members can pair."""
import math
import time

poses = {}
invites = {}
pairs = {}


def nearby(a, b, limit):
    now = time.monotonic()
    return (all(k in poses and now-poses[k][1] < 3 for k in (a, b))
            and math.dist(poses[a][0][:3], poses[b][0][:3]) <= limit)


def allowed(a, b, kind):
    if kind == "call":
        return True
    if not nearby(a, b, 9):
        return False
    if kind == "herd":
        return True
    return (kind in ("ride", "tow") and poses[a][2] == "car"
            and poses[b][2] == ("foot" if kind == "ride" else "car")
            and max(poses[a][3], poses[b][3]) < 1)


def request(uid, room, msg):
    other, kind = msg.get("to"), msg.get("kind")
    if not isinstance(other, str) or other not in room or other == uid:
        return "Select a player in this room"
    if uid in pairs or other in pairs:
        return "Already teamed"
    if not allowed(uid, other, kind):
        return "Stop nearby. Ride: driver + walker. Tow: two cars."
    invites[other] = (uid, kind, time.monotonic()+20)
    return None


def accept(uid, room, msg):
    offer = invites.get(uid)
    if not offer or offer[:2] != (msg.get("from"), msg.get("kind")):
        return None
    leader, kind, expires = invites.pop(uid)
    if (leader not in room or expires < time.monotonic() or leader in pairs
            or uid in pairs or not allowed(leader, uid, kind)):
        return None
    p = [0, 0, 0] if kind == "call" else poses[leader][0]
    pair = dict(leader=leader, partner=uid, kind=kind, flock=[p[0], p[2]+4],
                goal=[p[0], p[2]+34], tick=time.monotonic())
    pairs[leader] = pairs[uid] = pair
    for name, pending in list(invites.items()):
        if name in (leader, uid) or pending[0] in (leader, uid):
            invites.pop(name)
    return pair


def leave(uid, reason):
    pair = pairs.get(uid)
    if not pair:
        return None
    for name in (pair["leader"], pair["partner"]):
        pairs.pop(name, None)
    return dict(leader=pair["leader"], partner=pair["partner"], kind="", reason=reason)


def move(uid, p, mode, speed, now):
    pair = pairs.get(uid)
    if pair and pair["kind"] == "ride" and uid == pair["partner"]:
        return None
    poses[uid] = (p, now, mode, speed)
    if not pair:
        return None
    a, b, kind = pair["leader"], pair["partner"], pair["kind"]
    if kind == "ride":
        if mode != "car":
            return leave(uid, "Driver left")
        poses[b] = (p, now, "foot", 0)
        return None
    if kind == "call":
        return None
    if not nearby(a, b, 16 if kind == "tow" else 35):
        return leave(uid, "Too far apart")
    if kind == "tow":
        if mode != "car" or speed > 13:
            return leave(uid, "Tow released")
        return None
    if uid != a:
        return None
    dt = min(0.35, now-pair["tick"])
    pair["tick"] = now
    # Both players must keep beside the flock as it advances to pasture.
    for name in (a, b):
        x, _, z, _ = poses[name][0]
        if math.dist([x, z], pair["flock"]) > 10:
            return None
    pair["flock"][1] += dt*2
    if pair["flock"][1] >= pair["goal"][1]:
        return leave(uid, "Сүргээ бэлчээрт хүргэлээ")
    return pair
