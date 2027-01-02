"""Private room service. Bind locally behind a TLS reverse proxy."""
import asyncio
import base64
import hashlib
import json
import math
import os
import secrets
import google_login
import pairing
import reborn_auth
import teams
from storage import SCHEMA, open_store
import time
from websockets.asyncio.server import serve

db = open_store()
db.executescript(SCHEMA)
db.executescript(reborn_auth.SCHEMA)
rooms = {}
coops = {}
vehicle_offers = {}
active = {}
transfers = {}
PUBLIC_ROOM = "MONGOLIA"
with db:
    db.execute("INSERT INTO ranch(code) VALUES(?) ON CONFLICT DO NOTHING", (PUBLIC_ROOM,))


def google_ticket(subject):
    row = db.execute("SELECT owner FROM google_accounts WHERE subject=?", (subject,)).fetchone()
    if row:
        uid = row[0]
    else:
        uid = secrets.token_hex(5)
        with db:
            db.execute("INSERT INTO players(id,secret) VALUES(?,?)",
                       (uid, digest(secrets.token_urlsafe(32))))
            db.execute("INSERT INTO google_accounts(subject,owner) VALUES(?,?)", (subject,uid))
    return issue_transfer(uid, "google")


def issue_transfer(uid, kind="device"):
    now = time.monotonic()
    for key, (owner, expires, _) in list(transfers.items()):
        if expires <= now or owner == uid:
            del transfers[key]
    code = secrets.token_hex(10)
    transfers[digest(code)] = (uid, now + 120, kind)
    return code


def claim_transfer(code, kind="device"):
    if not isinstance(code, str) or len(code) != 20:
        return None, None
    key = digest(code)
    owner, expires, issued = transfers.get(key, (None, 0, None))
    if kind != issued:
        return None, None
    if not owner or expires <= time.monotonic() or owner in active:
        return None, None
    token = secrets.token_urlsafe(32)
    with db:
        db.execute("UPDATE players SET secret=? WHERE id=?", (digest(token), owner))
    del transfers[key]
    return owner, token



def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()


def account(token):
    if token == "":
        token = secrets.token_urlsafe(32)
        with db:
            db.execute("INSERT INTO players(id,secret) VALUES(?,?)",
                       (secrets.token_hex(5), digest(token)))
    row = db.execute("SELECT id FROM players WHERE secret=?", (digest(token),)).fetchone()
    return (row[0], token) if row else (None, None)


def wallet(uid):
    coins, wool = db.execute("SELECT coins,wool FROM players WHERE id=?", (uid,)).fetchone()
    trucks = db.execute("SELECT amount FROM trucks WHERE owner=?", (uid,)).fetchone()[0]
    return dict(coins=coins, wool=wool, trucks=trucks)


def pay_coins(sender, recipient, amount):
    """Commit both wallet changes together, including legacy fixed gifts."""
    with db:
        debit = db.execute("UPDATE players SET coins=coins-? WHERE id=? AND coins>=?",
                           (amount, sender, amount))
        if not debit.rowcount:
            return False
        credit = db.execute("UPDATE players SET coins=coins+? WHERE id=?", (amount, recipient))
        if credit.rowcount != 1:
            raise RuntimeError("Missing recipient")
    return True


def trade(buyer, seller):
    with db:
        if buyer == seller or wallet(buyer)["coins"] < 10 or wallet(seller)["wool"] < 1:
            return False
        db.execute("UPDATE players SET coins=coins-10,wool=wool+1 WHERE id=?", (buyer,))
        db.execute("UPDATE players SET coins=coins+10,wool=wool-1 WHERE id=?", (seller,))
    return True


def ranch(code):
    result = db.execute("SELECT herd,feed,revenue FROM ranch WHERE code=?", (code,)).fetchone()
    return dict(zip(("herd","feed","revenue"), result))


async def send(ws, **message):
    await ws.send(json.dumps(message, allow_nan=False))


async def broadcast(room, **message):
    await asyncio.gather(*(send(ws, **message) for ws in list(room.values())),
                         return_exceptions=True)


def valid_text(value):
    # PostgreSQL text excludes NUL and cannot encode isolated surrogates.
    if not isinstance(value, str) or "\0" in value:
        return False
    try:
        value.encode("utf-8")
        return True
    except UnicodeEncodeError:
        return False


async def session(ws):
    uid = None
    code = None
    role = "Driver"
    offers = set()
    try:
        raw = await asyncio.wait_for(ws.recv(), 10)
        hello = json.loads(raw)
        if not isinstance(hello, dict):
            return
        if "reborn_auth" in hello:
            await reborn_auth.handle(ws,hello,db)
            await asyncio.wait_for(ws.wait_closed(),5)
            return
        if "google_proof" in hello:
            subject = pairing.consume(hello["google_proof"])
            if subject:
                await send(ws, google_ticket=google_ticket(subject))
            else:
                await send(ws, waiting=True)
            # Godot polls on frame boundaries. Let the client drain its reply before closing.
            await asyncio.wait_for(ws.wait_closed(), 5)
            return
        code = hello.get("room")
        token = hello.get("token", "")
        if not valid_text(token) or not valid_text(code):
            return
        creating = code == ""
        if creating:
            code = secrets.token_hex(6)
        elif len(rooms.get(code, {})) >= 32 or not db.execute(
                "SELECT 1 FROM ranch WHERE code=?", (code,)).fetchone():
            await send(ws, error="Room missing or full")
            return
        transfer = hello.get("transfer")
        if "google" in hello:
            uid, token = claim_transfer(hello["google"], "google")
        else:
            uid, token = claim_transfer(transfer) if transfer else account(token)
        if not uid or uid in active:
            await send(ws, error="Invalid or active account")
            return
        with db:
            if creating:
                db.execute("INSERT INTO ranch(code) VALUES(?)", (code,))
            db.execute("INSERT INTO trucks(owner) VALUES(?) ON CONFLICT DO NOTHING", (uid,))
        room = rooms.setdefault(code, {})
        coop = coops.setdefault(code, set())
        vehicle_offers[uid] = set()
        room[uid] = ws
        active[uid] = offers
        friends = [r[0] for r in db.execute("SELECT friend FROM friends WHERE owner=?", (uid,))]
        rev = db.execute("SELECT revision FROM players WHERE id=?", (uid,)).fetchone()[0]
        # Bound to this authenticated socket. Reconnecting invalidates all prior tickets.
        pay_ticket = secrets.token_hex(16)
        await send(ws, me=uid, token=token, pay_ticket=pay_ticket, room=code, friends=friends, revision=rev, ranch=ranch(code), **wallet(uid))
        await broadcast(room, members=list(room))
        for member in list(room):
            pair = teams.pairs.get(member)
            if pair and pair["leader"] == member:
                await send(ws, team=pair)
        start = time.monotonic()
        count = 0
        voice_at = 0.0
        async for raw in ws:
            if time.monotonic() - start >= 1:
                start, count = time.monotonic(), 0
            count += 1
            if count > 30:
                return
            msg = json.loads(raw)
            if not isinstance(msg, dict):
                return
            op = msg.get("op")
            other = msg.get("to")
            if op == "invite":
                error = teams.request(uid, room, msg)
                if error:
                    await send(ws, error=error)
                else:
                    await send(room[other], invite=uid, kind=msg["kind"])
                continue
            if op == "accept":
                pair = teams.accept(uid, room, msg)
                if pair:
                    await broadcast(room, team=pair)
                else:
                    await send(ws, error="Invitation expired or players moved")
                continue
            if op == "unpair":
                teams.invites.pop(uid, None)
                event = teams.leave(uid, "Team ended")
                if event:
                    await broadcast(room, team=event)
                continue
            if op == "pay":
                if msg.get("ticket") != pay_ticket:
                    await send(ws, error="Expired payment", pay_ticket=pay_ticket, **wallet(uid))
                    continue
                # Consume before any await, even on rejection, so a declined
                # payment cannot be replayed after a later balance increase.
                pay_ticket = secrets.token_hex(16)
                amount = msg.get("amount")
                peer = room.get(other) if isinstance(other, str) else None
                if peer is None or other == uid:
                    await send(ws, error="Select another player in this room", pay_ticket=pay_ticket)
                elif type(amount) not in (int, float) or not 1 <= amount <= 1000 or int(amount) != amount:
                    await send(ws, error="Use 1–1000 whole coins", pay_ticket=pay_ticket)
                elif not pay_coins(uid, other, int(amount)):
                    await send(ws, error="Not enough coins", pay_ticket=pay_ticket)
                else:
                    await send(ws, paid=int(amount), to=other, pay_ticket=pay_ticket, **wallet(uid))
                    if room.get(other) is peer:
                        await send(peer, received=int(amount), sender=uid, **wallet(other))
                continue
            if op == "transfer":
                await send(ws, transfer=issue_transfer(uid))
            elif op in ("voice", "call_voice"):
                pair = teams.pairs.get(uid)
                calling = bool(pair and pair["kind"] == "call")
                # Never fall back to room broadcast after hangup.
                if calling != (op == "call_voice"):
                    continue
                packet = msg.get("pcm")
                now = time.monotonic()
                if now < voice_at or not isinstance(packet, str) or len(packet) != 1708:
                    continue
                try:
                    raw_audio = base64.b64decode(packet, validate=True)
                except ValueError:
                    continue
                if len(raw_audio) != 1280:
                    continue
                voice_at = now + 0.055
                listeners = {k: v for k, v in room.items() if k != uid
                             and (teams.pairs.get(k) is pair if calling
                                  else teams.pairs.get(k, {}).get("kind") != "call")}
                await broadcast(listeners, speaker=uid, pcm=packet)
            elif op == "role":
                if msg.get("role") in ("Driver", "Herder", "Mechanic", "Medic", "Police"):
                    role = msg["role"]
                    await send(ws, role=role)
                else:
                    await send(ws, error="Unknown role")
            elif op == "pose":
                p = msg.get("p")
                if isinstance(p, list) and len(p) == 4 and all(
                    type(x) in (float, int) and -10100 <= x <= (16100 if i == 2 else 10100) and math.isfinite(x) for i, x in enumerate(p)):
                    now = time.monotonic()
                    previous = teams.poses.get(uid)
                    pair = teams.pairs.get(uid)
                    if pair and pair["kind"] == "ride" and uid == pair["partner"]:
                        continue
                    if previous and math.dist(previous[0][:3], p[:3]) > 25 + 90*(now-previous[1]):
                        await send(ws, error="Movement rejected")
                        continue
                    speed = math.dist(previous[0][:3], p[:3])/max(0.05, now-previous[1]) if previous else 0
                    mode = "foot" if msg.get("foot") is True else "car"
                    event = teams.move(uid, p, mode, speed, now)
                    if event:
                        await broadcast(room, team=event)
                    await broadcast(room, player=uid, p=p, job=role, foot=mode=="foot")
            elif op in ("feed", "expand", "produce"):
                cost = {"feed": 5, "expand": 25, "produce": 0}[op]
                if wallet(uid)["coins"] < cost:
                    await send(ws,error="Insufficient funds")
                    continue
                with db:
                    if op == "produce":
                        now = int(time.time())
                        done = db.execute("""UPDATE ranch SET revenue=revenue+herd*5, feed=feed-2, last_sale=?
                            WHERE code=? AND feed>=2 AND last_sale<=?""", (now,code,now-60))
                    elif op == "feed":
                        db.execute("UPDATE ranch SET feed=feed+1 WHERE code=?", (code,))
                    elif op == "expand":
                        db.execute("UPDATE ranch SET herd=herd+1 WHERE code=?", (code,))
                    db.execute("UPDATE players SET coins=coins-? WHERE id=?", (cost,uid))
                if op == "produce" and not done.rowcount:
                    await send(ws,error="Need two feed and 60s cooldown")
                    continue
                await broadcast(room, ranch=ranch(code))
                await send(ws, **wallet(uid))
            elif op == "chat":
                text = msg.get("text")
                if isinstance(text, str) and 0 < len(text) <= 120 and text.isprintable():
                    await broadcast(room, chat=f"[{role}] {uid} {text}")
            elif op == "save":
                payload = msg.get("data")
                revision = msg.get("revision")
                if (not valid_text(payload) or len(payload) > 8000 or
                        type(revision) is not int or not 0 <= revision < 2147483647):
                    await send(ws, error="Invalid save")
                    continue
                with db:
                    ok = db.execute("UPDATE players SET save=?,revision=revision+1 WHERE id=? AND revision=?",
                                    (payload, uid, revision))
                if ok.rowcount:
                    await send(ws, revision=msg["revision"] + 1, saved=True)
                else:
                    await send(ws, error="Save conflict")
            elif op == "load":
                data, rev = db.execute("SELECT save,revision FROM players WHERE id=?", (uid,)).fetchone()
                await send(ws, data=data, revision=rev)
            elif op == "rank":
                rows = sorted(((wallet(player)["coins"], player) for player in room), reverse=True)
                await send(ws, rank=[f"{name} {cash}" for cash, name in rows])
            elif op == "coop":
                if uid in coop or wallet(uid)["wool"] < 1:
                    await send(ws, error="One wool per member per batch")
                    continue
                coop.add(uid)
                with db:
                    db.execute("UPDATE players SET wool=wool-1 WHERE id=?", (uid,))
                    if len(coop) == 2:
                        for partner in coop:
                            db.execute("UPDATE players SET coins=coins+15 WHERE id=?", (partner,))
                if len(coop) == 2:
                    members = list(coop)
                    coop.clear()
                    for partner in members:
                        if partner in room:
                            await send(room[partner], **wallet(partner))
                else:
                    await send(ws, **wallet(uid))
            elif isinstance(other, str) and other != uid and other in room:
                if op == "gift":
                    if not pay_coins(uid, other, 10):
                        await send(ws, error="Need 10 coins")
                    else:
                        await send(ws, **wallet(uid))
                        await send(room[other], **wallet(other))
                    continue
                if op == "list_car" and wallet(uid)["trucks"] > 0:
                    vehicle_offers[uid].add(other)
                    await send(room[other], listing=uid)
                    continue
                if op == "buy_car" and uid in vehicle_offers[other]:
                    vehicle_offers[other].remove(uid)
                    if wallet(uid)["coins"] < 50 or not wallet(other)["trucks"]:
                        await send(ws, error="Not available")
                        continue
                    with db:
                        for owner, amount in [(uid,1),(other,-1)]:
                            db.execute("UPDATE trucks SET amount=amount+? WHERE owner=?", (amount,owner))
                            db.execute("UPDATE players SET coins=coins-? WHERE id=?", (50*amount,owner))
                    vehicle_offers[other].clear()
                    await send(ws, **wallet(uid))
                    if other in room:
                        await send(room[other], **wallet(other))
                    continue
                if op == "friend":
                    with db:
                        db.execute("INSERT INTO friends VALUES(?,?) ON CONFLICT DO NOTHING", (uid, other))
                    await send(ws, friend=other)
                elif op == "offer":
                    offers.add(other)
                    await send(room[other], offer=uid)
                elif op == "buy" and uid in active[other]:
                    active[other].remove(uid)
                    if trade(uid, other):
                        await send(ws, **wallet(uid))
                        if other in room:
                            await send(room[other], **wallet(other))
                    else:
                        await send(ws, error="Check balance or stock")
    except (ValueError, TimeoutError, OverflowError, RecursionError):
        pass
    finally:
        if uid and rooms.get(code, {}).get(uid) is ws:
            del active[uid]
            del vehicle_offers[uid]
            for listings in vehicle_offers.values():
                listings.discard(uid)
            if uid in coops[code]:
                coops[code].remove(uid)
                with db:
                    db.execute("UPDATE players SET wool=wool+1 WHERE id=?", (uid,))
            event = teams.leave(uid, "Partner disconnected")
            teams.poses.pop(uid, None)
            for name, pending in list(teams.invites.items()):
                if uid in (name, pending[0]):
                    teams.invites.pop(name)
            del rooms[code][uid]
            if event:
                await broadcast(room, team=event)
            for pending in active.values():
                pending.discard(uid)
            if rooms[code]:
                await broadcast(rooms[code], members=list(rooms[code]))
            else:
                del rooms[code]
                del coops[code]


async def healthcheck(connection, request):
    if request.path == "/health":
        db.execute("SELECT 1").fetchone()
        return connection.respond(200, "ready\n")
    return await google_login.route(connection, request.path, google_ticket)


async def main():
    async with serve(session, os.getenv("NOMAD_BIND", "127.0.0.1"), int(os.getenv("PORT", "8765")),
                     max_size=16384, compression=None, process_request=healthcheck):
        print("Ready", flush=True)
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())

