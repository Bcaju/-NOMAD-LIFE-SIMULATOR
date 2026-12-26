"""Run only against disposable test stores. Stub the Google provider, not the WebSocket."""
import json
import os
import subprocess
import sys
import tempfile
from contextlib import contextmanager
from urllib.parse import parse_qs, urlsplit

import requests
from websockets.sync.client import connect

BASE = "http://127.0.0.1:18766"
WS = "ws://127.0.0.1:18766"
BOOT = """
import asyncio, rooms, google_login
google_login.CLIENT = 'test'
google_login.SECRET = 'fake'
google_login.CALLBACK = 'https://example.org/auth/google/callback'
def fake_exchange(code, nonce):
    if code != 'fixture':
        raise ValueError()
    return 'fixture-user'
google_login.exchange = fake_exchange
asyncio.run(rooms.main())
"""


@contextmanager
def server(path):
    proc = subprocess.Popen([sys.executable, "-c", BOOT], cwd="server",
                            env=dict(os.environ, NOMAD_DB=path, PORT="18766", NOMAD_BIND="127.0.0.1"),
                            stdout=subprocess.PIPE, text=True)
    try:
        assert proc.stdout.readline().strip() == "Ready"
        yield
    finally:
        proc.terminate()
        proc.wait(timeout=5)


def ticket():
    start = requests.get(BASE + "/auth/google", allow_redirects=False, timeout=5)
    assert start.status_code == 302
    state = parse_qs(urlsplit(start.headers["Location"]).query)["state"][0]
    cookie = start.headers["Set-Cookie"].split(";")[0]
    def finish(value, code):
        return requests.get(BASE + "/auth/google/callback", params={"code":code,"state":value},
                            headers={"Cookie":cookie}, timeout=5)
    assert finish("wrong", "fixture").status_code == 400
    assert finish(state, "bad").status_code == 403
    response = finish(state, "fixture")
    assert response.status_code == 200 and response.headers["Cache-Control"] == "no-store"
    return response.text.splitlines()[-1]


def call(ws, key, **payload):
    ws.send(json.dumps(payload))
    for _ in range(10):
        result = json.loads(ws.recv(timeout=5))
        if key in result:
            return result
    raise AssertionError(key)


with tempfile.TemporaryDirectory() as folder:
    path = folder + "/test.sqlite"
    with server(path):
        code = ticket()
        with connect(WS) as ws:
            call(ws, "error", room="", transfer=code)
        with connect(WS) as ws:
            first = call(ws, "me", room="", google=code)
            call(ws, "saved", op="save", revision=first["revision"], data="Монгол")
        with connect(WS) as ws:
            call(ws, "error", room="", google=code)
    with server(path):
        with connect(WS) as ws:
            second = call(ws, "me", room=first["room"], google=ticket())
            assert first["me"] == second["me"] and first["token"] != second["token"]
            assert call(ws, "data", op="load")["data"] == "Монгол"
        with connect(WS) as ws:
            call(ws, "error", room="", token=first["token"])
print("PASS mocked Google callback, state, ticket isolation and replay, restart, save and rotation")
