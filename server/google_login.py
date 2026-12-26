"""Browser OIDC. No Google token or client secret is returned to the game."""
import asyncio
import os
import secrets
from urllib.parse import urlencode, urlsplit, parse_qs

import requests
from google.auth.transport.requests import Request
from google.oauth2.id_token import verify_oauth2_token

CLIENT = os.getenv("GOOGLE_CLIENT_ID")
SECRET = os.getenv("GOOGLE_CLIENT_SECRET")
CALLBACK = os.getenv("GOOGLE_REDIRECT_URI", "")


def exchange(code, nonce):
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
    if url.path not in ("/auth/google", "/auth/google/callback"):
        return None

    def reply(status, message):
        result = connection.respond(status, message)
        result.headers["Cache-Control"] = "no-store"
        result.headers["Referrer-Policy"] = "no-referrer"
        return result

    if not (CLIENT and SECRET and CALLBACK.startswith("https://")):
        return reply(503, "Google login is not configured.")
    if url.path == "/auth/google":
        state = secrets.token_urlsafe(32)
        nonce = secrets.token_urlsafe(32)
        result = reply(302, "Continue to Google")
        result.headers["Set-Cookie"] = (
            f"__Host-nomad={state}.{nonce}; Max-Age=300; Path=/; Secure; HttpOnly; SameSite=Lax")
        result.headers["Location"] = "https://accounts.google.com/o/oauth2/v2/auth?" + urlencode({
            "response_type": "code", "client_id": CLIENT, "redirect_uri": CALLBACK,
            "scope": "openid", "state": state, "nonce": nonce, "prompt": "select_account"})
        return result

    query = parse_qs(url.query)
    cookie = next((v.strip().removeprefix("__Host-nomad=") for line in connection.request.headers.get_all("Cookie")
                   for v in line.split(";") if v.strip().startswith("__Host-nomad=")), "")
    state, _, nonce = cookie.partition(".")
    if not nonce or query.get("state") != [state] or not query.get("code"):
        return reply(400, "Restart Google login from the game.")
    try:
        subject = await asyncio.to_thread(exchange, query["code"][0], nonce)
    except Exception:
        return reply(403, "Google verification failed. Try again.")
    ticket = issue(subject)
    result = reply(200, "NOMAD LIFE | Google\nPaste into the game within 120 seconds. "
                   "Do not share this code.\n\n" + ticket)
    result.headers["Set-Cookie"] = "__Host-nomad=; Max-Age=0; Path=/; Secure; HttpOnly; SameSite=Lax"
    return result
