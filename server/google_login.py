"""Browser OIDC. No Google token or client secret is returned to the game."""
import asyncio
import pairing
import re
import os
import secrets
from urllib.parse import urlencode, urlsplit, parse_qs


CLIENT = os.getenv("GOOGLE_CLIENT_ID")
SECRET = os.getenv("GOOGLE_CLIENT_SECRET")
CALLBACK = os.getenv("GOOGLE_REDIRECT_URI", "")


def exchange(code, nonce):
    import requests
    from google.auth.transport.requests import Request
    from google.oauth2.id_token import verify_oauth2_token

    response = requests.post("https://oauth2.googleapis.com/token", timeout=8, data={
        "client_id": CLIENT, "client_secret": SECRET, "code": code,
        "redirect_uri": CALLBACK, "grant_type": "authorization_code"})
    response.raise_for_status()
    claims = verify_oauth2_token(response.json()["id_token"], Request(), CLIENT)
    if not claims.get("sub") or claims.get("nonce") != nonce:
        raise ValueError("invalid identity")
    return claims["sub"]


async def route(connection, path, issue):
    url = urlsplit(path)
    if url.path not in ("/auth/game", "/auth/google", "/auth/google/callback"):
        return None

    def reply(status, message):
        result = connection.respond(status, message)
        result.headers["Cache-Control"] = "no-store"
        result.headers["Referrer-Policy"] = "no-referrer"
        return result

    if not (CLIENT and SECRET and CALLBACK.startswith("https://")):
        return reply(503, "Google login is not configured.")
    params = parse_qs(url.query)
    if url.path == "/auth/game":
        key = params.get("device", [""])[0]
        if not re.fullmatch("[a-f0-9]{64}", key):
            return reply(400, "Invalid device")
        result = reply(200, f"""<!doctype html><html lang="mn"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>NOMAD LIFE</title><style>
body{{background:#101d29;color:white;font:18px/1.5 system-ui;margin:12vh auto;padding:24px;max-width:440px}}
strong{{color:#80ead9;font-size:36px;letter-spacing:4px}}
a{{display:block;background:#80ead9;color:#10212b;padding:16px;border-radius:12px;text-decoration:none;text-align:center}}
</style><h2>NOMAD LIFE</h2><strong>{key[:6].upper()}</strong>
<p>Тоглоом дээрх тэмдэглэгээтэй таарч байна уу? Өөрөө нэвтрэх хүсэлт гаргаагүй бол энэ цонхыг хаана уу.</p>
<a href="/auth/google?device={key}">Таарч байна · Google-ээр нэвтрэх</a></html>""")
        del result.headers["Content-Type"]
        result.headers["Content-Type"] = "text/html; charset=utf-8"
        result.headers["Content-Security-Policy"] = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'"
        return result
    if url.path == "/auth/google":
        key = params.get("device", [""])[0]
        if key and connection.request.headers.get("Sec-Fetch-Site") != "same-origin":
            return reply(403, "Start from the game.")
        state = pairing.begin(key) if key else secrets.token_urlsafe(32)
        if not state:
            return reply(409, "Restart login from the game.")
        nonce = secrets.token_urlsafe(32)
        result = reply(302, "Continue to Google")
        result.headers["Set-Cookie"] = (
            f"__Host-nomad={state}.{nonce}.{key}; Max-Age=300; Path=/; Secure; HttpOnly; SameSite=Lax")
        result.headers["Location"] = "https://accounts.google.com/o/oauth2/v2/auth?" + urlencode({
            "response_type": "code", "client_id": CLIENT, "redirect_uri": CALLBACK,
            "scope": "openid", "state": state, "nonce": nonce, "prompt": "select_account"})
        return result

    query = parse_qs(url.query)
    cookie = next((v.strip().removeprefix("__Host-nomad=") for line in connection.request.headers.get_all("Cookie")
                   for v in line.split(";") if v.strip().startswith("__Host-nomad=")), "")
    state, _, rest = cookie.partition(".")
    nonce, _, key = rest.partition(".")
    if not nonce or query.get("state") != [state] or not query.get("code"):
        return reply(400, "Restart Google login from the game.")
    try:
        subject = await asyncio.to_thread(exchange, query["code"][0], nonce)
    except Exception:
        return reply(403, "Google verification failed. Try again.")
    if key:
        if not pairing.approve(key, state, subject):
            return reply(400, "Expired login")
        result = reply(200, "NOMAD LIFE · Google баталгаажлаа. Тоглоомдоо 2 минутын дотор буцаж орно уу.")
    else:
        ticket = issue(subject)
        result = reply(200, "NOMAD LIFE | Google\nPaste into the game within 120 seconds. "
                       "Do not share this code.\n\n" + ticket)
    result.headers["Set-Cookie"] = "__Host-nomad=; Max-Age=0; Path=/; Secure; HttpOnly; SameSite=Lax"
    return result
