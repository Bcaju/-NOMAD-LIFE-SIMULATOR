"""REBORN identity only. No local economy upload, no plaintext phone storage."""
import asyncio
import base64
from collections import deque
import hashlib
import hmac
import json
import os
import re
import secrets
import time
from urllib import request, parse, error
import pairing

SCHEMA = """CREATE TABLE IF NOT EXISTS reborn_accounts(
 provider TEXT NOT NULL, subject_hash TEXT NOT NULL, account_id TEXT UNIQUE NOT NULL,
 PRIMARY KEY(provider, subject_hash));"""
PHONE = re.compile(r"\+976[0-9]{8}\Z")
CODE = re.compile(r"[0-9]{4,10}\Z")
recent = deque()
by_number = {}
daily = deque()
MAX_PER_MINUTE = 5
MAX_PER_DAY = 30  # conservative preview spend ceiling per single worker
MAX_PER_NUMBER = 3


def phone_config():
    sid = os.getenv("NOMAD_VERIFY_ACCOUNT_SID", "")
    token = os.getenv("NOMAD_VERIFY_AUTH_TOKEN", "")
    service = os.getenv("NOMAD_VERIFY_SERVICE_SID", "")
    pepper = os.getenv("NOMAD_PHONE_HASH_KEY", "")
    if (not re.fullmatch(r"AC[0-9a-fA-F]{32}", sid)
        or not re.fullmatch(r"VA[0-9a-fA-F]{32}", service)
        or not token or len(pepper.encode()) < 32):
        return None
    return sid, token, service, pepper


def phone_subject(number, pepper):
    return hmac.new(pepper.encode(), number.encode(), hashlib.sha256).hexdigest()


def allow_send(key, now=None):
    now = time.monotonic() if now is None else now
    while recent and recent[0] <= now - 60:
        recent.popleft()
    while daily and daily[0] <= now - 86400:
        daily.popleft()
    for k, times in list(by_number.items()):
        while times and times[0] <= now - 3600:
            times.popleft()
        if not times:
            del by_number[k]
    times = by_number.get(key, deque())
    if (len(recent) >= MAX_PER_MINUTE or len(daily) >= MAX_PER_DAY
        or len(times) >= MAX_PER_NUMBER or (times and now - times[-1] < 60)):
        return False
    recent.append(now)
    daily.append(now)
    times.append(now)
    by_number[key] = times
    return True


def provider_call(config, endpoint, values):
    sid, token, service, _ = config
    auth = base64.b64encode(f"{sid}:{token}".encode()).decode()
    url = f"https://verify.twilio.com/v2/Services/{service}/{endpoint}"
    req = request.Request(url, data=parse.urlencode(values).encode(),
                          headers={"Authorization": "Basic " + auth,
                                   "Content-Type": "application/x-www-form-urlencoded"},
                          method="POST")
    try:
        with request.urlopen(req, timeout=8) as response:
            data=json.loads(response.read(65536))
            return data if isinstance(data,dict) else {}
    except (error.URLError, ValueError, TimeoutError, OSError):
        return {}


def create_identity(db, provider, digest):
    # The provider-specific subject must come from verified OAuth/OTP, not client input.
    ident = secrets.token_hex(12)
    with db:
        db.execute("INSERT INTO reborn_accounts(provider,subject_hash,account_id) VALUES(?,?,?) "
                   "ON CONFLICT(provider,subject_hash) DO NOTHING", (provider,digest,ident))
        row = db.execute("SELECT account_id FROM reborn_accounts WHERE provider=? AND subject_hash=?",
                         (provider,digest)).fetchone()
    return row[0]


async def send(ws, **payload):
    await ws.send(json.dumps(payload))


async def handle(ws, hello, db):
    mode = hello.get("reborn_auth")
    if mode == "google":
        subject = pairing.consume(hello.get("proof"))
        if not subject:
            await send(ws, status="waiting")
            return
        digest = hashlib.sha256(subject.encode()).hexdigest()
        account = create_identity(db, "google", digest)
        await send(ws, status="verified", provider="google", account_id=account)
        return
    if mode != "phone":
        await send(ws, status="error", message="Unknown sign-in method")
        return
    config = phone_config()
    if not config:
        await send(ws, status="error", message="Phone verification is not configured")
        return
    number = hello.get("number")
    if not isinstance(number,str) or not PHONE.fullmatch(number):
        await send(ws, status="error", message="Use +976 and 8 digits")
        return
    digest = phone_subject(number, config[3])
    if not allow_send(digest):
        await send(ws,status="error",message="Try again later")
        return
    result = await asyncio.to_thread(provider_call,config,"Verifications",{"To":number,"Channel":"sms"})
    if result.get("status")!="pending" or not re.fullmatch(r"VE[0-9a-fA-F]{32}",str(result.get("sid",""))):
        await send(ws,status="error",message="Could not send verification; try later")
        return
    verification_sid = result["sid"]
    await send(ws,status="needs_code")
    expires = time.monotonic()+180
    for _ in range(3):
        remaining = expires-time.monotonic()
        if remaining<=0: break
        try:
            raw = await asyncio.wait_for(ws.recv(),remaining)
            msg = json.loads(raw)
        except (TimeoutError, ValueError):
            return
        if not isinstance(msg,dict) or not isinstance(msg.get("code"),str) or not CODE.fullmatch(msg["code"]):
            await send(ws,status="error",message="Invalid code format")
            return
        result = await asyncio.to_thread(provider_call,config,"VerificationCheck",
                                         {"VerificationSid":verification_sid,"Code":msg["code"]})
        if result.get("status")=="approved" and result.get("to")==number:
            account = create_identity(db,"phone",digest)
            await send(ws,status="verified",provider="phone",account_id=account)
            return
        await send(ws,status="retry",message="Code not approved")
    await send(ws,status="error",message="Verification expired or attempt limit reached")
