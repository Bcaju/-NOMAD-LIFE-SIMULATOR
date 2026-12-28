import asyncio
import base64
import json
import os
from websockets.asyncio.client import connect


async def send(ws, **values):
    await ws.send(json.dumps(values))


async def receive(ws, key):
    while True:
        msg = json.loads(await asyncio.wait_for(ws.recv(), 3))
        if key in msg:
            return msg


async def join(code="", token=""):
    ws = await connect("ws://127.0.0.1:" + os.getenv("PORT", "8765"), max_queue=128)
    await send(ws, room=code, token=token)
    return ws, json.loads(await ws.recv())


async def test():
    reader, writer = await asyncio.open_connection("127.0.0.1",int(os.getenv("PORT","8765")))
    writer.write(b"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
    await writer.drain()
    assert b"200 OK" in await asyncio.wait_for(reader.readline(),3)
    writer.close()
    await writer.wait_closed()
    print("PASS room server readiness")
    a, first = await join()
    room = first["room"]
    b, second = await join(room)
    others = [await join(room) for _ in range(30)]
    extra, refused = await join(room)
    assert "error" in refused
    await extra.close()
    sample = base64.b64encode(bytes(1280)).decode()
    await send(a, op="voice", pcm="invalid")
    await send(a, op="voice", pcm=sample)
    packet = await receive(b, "speaker")
    assert packet["speaker"]==first["me"] and packet["pcm"]==sample
    print("PASS room voice relay")
    await send(a, op="chat", text="Сайн уу")
    assert "Сайн уу" in (await receive(b, "chat"))["chat"]
    await send(b, op="role", role="Admin")
    assert (await receive(b,"error"))["error"]=="Unknown role"
    await send(b, op="role", role="Mechanic")
    assert (await receive(b,"role"))["role"]=="Mechanic"
    await send(b, op="pose", p=[24, 20, 14905, 0])
    pose = await receive(a,"p")
    assert pose["p"][2] == 14905 and pose["job"]=="Mechanic"
    print("PASS role selection and pose labels")
    assert (await receive(b, "p"))["player"] == second["me"]
    await send(a, op="pose", p=[10, 20, 30, 0])
    assert (await receive(b, "p"))["p"][0] == 10
    await send(a, op="pose", p=[9000, 20, 30, 0])
    assert (await receive(a,"error"))["error"] == "Movement rejected"
    await send(a, op="friend", to=second["me"])
    assert (await receive(a, "friend"))["friend"] == second["me"]
    await send(a, op="offer", to=second["me"])
    await receive(b, "offer")
    for _ in range(2):
        await send(b, op="buy", to=first["me"])
    assert (await receive(b, "coins"))["coins"] == 90
    assert (await receive(a, "coins"))["coins"] == 110
    for data, revision in [("bad\0text", 0), ("bad", 2**80), ("bad", True)]:
        await send(a, op="save", data=data, revision=revision)
        assert (await receive(a, "error"))["error"] == "Invalid save"
    await send(a, op="save", data="snapshot", revision=0)
    assert (await receive(a, "saved"))["revision"] == 1
    await send(a, op="save", data="stale", revision=0)
    assert (await receive(a, "error"))["error"] == "Save conflict"
    await a.close()
    await asyncio.sleep(0.15)
    a, again = await join(room, first["token"])
    assert again["friends"] == [second["me"]] and again["coins"] == 110
    await send(a, op="load")
    assert (await receive(a, "data"))["data"] == "snapshot"
    await send(a, op="list_car", to=second["me"])
    assert (await receive(b, "listing"))["listing"] == first["me"]
    await send(b, op="buy_car", to=first["me"])
    assert (await receive(b, "trucks"))["trucks"] == 2
    assert (await receive(a, "trucks"))["trucks"] == 0
    await send(a, op="coop")
    assert (await receive(a, "wool"))["wool"] == 0
    await send(b, op="coop")
    assert (await receive(a, "coins"))["coins"] == 175
    assert (await receive(b, "coins"))["coins"] == 55
    await send(b, op="rank")
    assert (await receive(b, "rank"))["rank"][0] == first["me"] + " 175"
    await send(a, op="gift", to=second["me"])
    assert (await receive(a, "coins"))["coins"] == 165
    assert (await receive(b, "coins"))["coins"] == 65
    print("PASS room gift conserves coins")
    ticket = again["pay_ticket"]
    for who, amount in [(first["me"], 5), ("absent", 1), (second["me"], True),
                        (second["me"], 0), (second["me"], -2), (second["me"], 2.5),
                        (second["me"], 1001), (second["me"], 166)]:
        await send(a, op="pay", to=who, amount=amount, ticket=ticket)
        rejected = await receive(a, "error")
        ticket = rejected["pay_ticket"]
    order = dict(op="pay", to=second["me"], amount=17, ticket=ticket)
    await send(a, **order)
    await send(a, **order)
    paid = await receive(a, "paid")
    got = await receive(b, "received")
    assert paid["coins"] == 148 and got["coins"] == 82 and got["sender"] == first["me"]
    assert (await receive(a, "error"))["coins"] == 148
    print("PASS room payment validation, receipts and duplicate prevention")
    print("PASS truck title sale, co-op and ranking")
    await send(a, op="feed")
    assert (await receive(b,"ranch"))["ranch"]["feed"] == 1
    await send(b, op="feed")
    assert (await receive(b,"ranch"))["ranch"]["feed"] == 2
    await send(b, op="produce")
    assert (await receive(b,"ranch"))["ranch"]["revenue"] == 15
    await send(b, op="produce")
    assert "cooldown" in (await receive(b,"error"))["error"]
    await asyncio.gather(*(w.close() for w in [a, b] + [x[0] for x in others]))
    await asyncio.sleep(0.2)
    a, saved = await join(room,first["token"])
    await send(a, **order)
    assert (await receive(a, "error"))["coins"] == saved["coins"] == 143
    assert saved["ranch"] == dict(herd=3,feed=0,revenue=15)
    await a.close()
    public, profile = await join("MONGOLIA")
    await send(public,op="transfer")
    ticket = (await receive(public,"transfer"))["transfer"]
    await public.close()
    await asyncio.sleep(0.1)
    for valid in [True,False]:
        async with connect("ws://127.0.0.1:"+os.getenv("PORT","8765")) as peer:
            await send(peer,room="MONGOLIA",transfer=ticket)
            answer=json.loads(await peer.recv())
            if valid:
                assert answer["me"]==profile["me"] and answer["token"]!=profile["token"]
            else:
                assert "error" in answer
        await asyncio.sleep(0.1)
    old, refused = await join("MONGOLIA",profile["token"])
    assert "error" in refused
    await old.close()
    print("PASS public lobby, single-use device transfer and token rotation")
    print("PASS team ranch persistence and movement rejection")
    print("PASS 32 clients, capacity, chat, poses, friends, trade, cloud conflict and reconnect")
    driver, left = await join()
    guest, right = await join(left["room"])
    a_id, b_id = left["me"], right["me"]
    witness, _ = await join(left["room"])
    await send(driver, op="invite", to=b_id, kind="call")
    assert (await receive(guest,"invite"))["kind"] == "call"
    await send(guest, op="accept", **{"from":a_id, "kind":"call"})
    for peer in (driver,guest,witness):
        assert (await receive(peer,"team"))["team"]["kind"] == "call"
    await send(driver, op="call_voice", pcm=sample)
    assert (await receive(guest,"speaker"))["speaker"] == a_id
    await send(driver, op="unpair")
    assert "team" in json.loads(await asyncio.wait_for(witness.recv(),3))
    for peer in (guest,driver): await receive(peer,"team")
    await asyncio.sleep(.075)
    await send(driver, op="call_voice", pcm=sample)
    await send(driver, op="chat", text="end")
    assert "chat" in json.loads(await asyncio.wait_for(witness.recv(),3))
    await witness.close()
    print("PASS consent, private audio isolation and late packet after hangup")
    await send(driver, op="pose", p=[0,0,0,0])
    await receive(guest, "p")
    await send(guest, op="pose", p=[2,0,0,0], foot=True)
    await receive(driver, "p")
    await send(guest, op="accept", **{"from":a_id, "kind":"ride"})
    assert "expired" in (await receive(guest,"error"))["error"]
    await send(driver, op="invite", to=b_id, kind="ride")
    assert (await receive(guest,"invite"))["invite"] == a_id
    await send(guest, op="accept", **{"from":a_id, "kind":"ride"})
    assert (await receive(driver,"team"))["team"]["partner"] == b_id
    assert (await receive(guest,"team"))["team"]["kind"] == "ride"
    await send(driver, op="unpair")
    for peer in (guest, driver):
        assert (await receive(peer,"team"))["team"]["kind"] == ""
    await send(guest, op="pose", p=[2,0,0,0])
    await receive(driver, "p")
    for kind in ("tow","herd"):
        await send(driver, op="invite", to=b_id, kind=kind)
        assert (await receive(guest,"invite"))["kind"] == kind
        await send(guest, op="accept", **{"from":a_id, "kind":kind})
        for peer in (guest,driver):
            assert (await receive(peer,"team"))["team"]["kind"] == kind
        if kind=="tow":
            await send(guest, op="unpair")
            for peer in (guest,driver): await receive(peer,"team")
    await asyncio.sleep(.1)
    await send(driver, op="pose", p=[0,0,0,0])
    assert (await receive(guest,"team"))["team"]["flock"][1]>4
    await driver.close()
    assert (await receive(guest,"team"))["team"]["reason"] == "Partner disconnected"
    await guest.close()
    print("PASS paired ride consent, tow release, joint herding and disconnect")


asyncio.run(test())
