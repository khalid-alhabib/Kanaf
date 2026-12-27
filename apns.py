"""
Apple Push Notification service (APNs), for the «ضد» race Live Activity in the Dynamic Island.

The key is the .p8 file from developer.apple.com → Keys (Apple Push Notifications service). It is a secret:
it lives only in Vercel's environment variables (APNS_KEY, APNS_KEY_ID), never in this repository.
Until it's set, configured() is False and Kanaf falls back to ntfy.

Each request is signed with a short JSON Web Token (ES256), made from that key and renewed every 50 minutes,
as Apple asks. APNs needs HTTP/2, which httpx speaks (the h2 package).
"""
import base64
import json
import time

import config

TOPIC = config.BUNDLE_ID + ".push-type.liveactivity"
HOSTS = {True: "https://api.sandbox.push.apple.com", False: "https://api.push.apple.com"}
_jwt = {"token": None, "made": 0}
_client = None


def configured():
    return bool(config.APNS_KEY and config.APNS_KEY_ID and config.APNS_TEAM_ID)


def _b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def _token():
    """The signed token APNs asks for, reused for 50 minutes (Apple refuses one older than an hour)."""
    if _jwt["token"] and time.time() - _jwt["made"] < 50 * 60:
        return _jwt["token"]
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
    key = serialization.load_pem_private_key(config.APNS_KEY.replace("\\n", "\n").encode(), password=None)
    now = int(time.time())
    header = _b64(json.dumps({"alg": "ES256", "kid": config.APNS_KEY_ID}).encode())
    claims = _b64(json.dumps({"iss": config.APNS_TEAM_ID, "iat": now}).encode())
    r, s = decode_dss_signature(key.sign(f"{header}.{claims}".encode(), ec.ECDSA(hashes.SHA256())))
    _jwt.update(token=f"{header}.{claims}.{_b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}", made=now)
    return _jwt["token"]


def send(device_token, payload, sandbox):
    """Send one Live Activity push. Returns "ok", "gone" (the token is dead: forget it) or "failed"."""
    global _client
    if not configured():
        return "failed"
    import httpx
    if _client is None:
        _client = httpx.Client(http2=True, timeout=10)
    try:
        response = _client.post(
            f"{HOSTS[bool(sandbox)]}/3/device/{device_token}",
            content=json.dumps(payload, ensure_ascii=False).encode(),
            headers={"authorization": f"bearer {_token()}", "apns-topic": TOPIC,
                     "apns-push-type": "liveactivity", "apns-priority": "10"})
    except httpx.HTTPError as error:
        print(f"[apns] couldn't reach Apple: {error}")
        return "failed"
    if response.status_code == 200:
        return "ok"
    reason = (response.json() if response.content else {}).get("reason", "")
    print(f"[apns] {response.status_code} {reason}")
    return "gone" if response.status_code == 410 or reason in ("BadDeviceToken", "Unregistered") else "failed"
