#!/usr/bin/env python3
"""App Store Connect API für Ruff un Runner (braucht nur `cryptography`).

    python3 scripts/asc.py check       # App, Versionen, Builds, vorhandene Texte
    python3 scripts/asc.py metadata    # Untertitel, Werbetext, Beschreibung, Schlüsselwörter
    python3 scripts/asc.py testinfo    # „Was soll getestet werden?“ für den neuesten Build

Texte kommen aus Design/AppStore-Texte.md. Der API-Schlüssel ist ein Teamschlüssel und gilt für
alle Apps: ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8 und ~/.appstoreconnect/asc.json
({"key_id": …, "issuer_id": …}). ASC_KEY_DIR / ASC_KEY_ID / ASC_ISSUER_ID überschreiben das.
Das Skript reicht nichts zur Prüfung ein.
"""
import base64, json, os, re, sys, time, urllib.error, urllib.request
from pathlib import Path

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

ROOT = Path(__file__).resolve().parent.parent
KEY_DIR = Path(os.environ.get("ASC_KEY_DIR", Path.home() / ".appstoreconnect"))
_CONF_FILE = KEY_DIR / "asc.json"
_CONF = json.loads(_CONF_FILE.read_text()) if _CONF_FILE.exists() else {}
KEY_ID = os.environ.get("ASC_KEY_ID", _CONF.get("key_id", ""))
ISSUER = os.environ.get("ASC_ISSUER_ID", _CONF.get("issuer_id", ""))
BUNDLE_ID = "de.pluralog.RuffUnRunner"
LOCALE = "de-DE"
TEXTS = ROOT / "Design/AppStore-Texte.md"
API = "https://api.appstoreconnect.apple.com"


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def key_file() -> Path:
    for p in (KEY_DIR / "private_keys" / f"AuthKey_{KEY_ID}.p8", KEY_DIR / f"AuthKey_{KEY_ID}.p8"):
        if p.exists():
            return p
    raise SystemExit(f"Kein Schlüssel AuthKey_{KEY_ID}.p8 in {KEY_DIR} gefunden")


def token() -> str:
    if not (KEY_ID and ISSUER):
        raise SystemExit(f"key_id / issuer_id fehlen ({_CONF_FILE})")
    key = serialization.load_pem_private_key(key_file().read_bytes(), None)
    head = b64(json.dumps({"alg": "ES256", "kid": KEY_ID, "typ": "JWT"}).encode())
    now = int(time.time())
    body = b64(json.dumps({"iss": ISSUER, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"}).encode())
    r, s = decode_dss_signature(key.sign(f"{head}.{body}".encode(), ec.ECDSA(hashes.SHA256())))
    return f"{head}.{body}.{b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


_tok = None


def call(method: str, path: str, body=None):
    global _tok
    _tok = _tok or token()
    req = urllib.request.Request(API + path, data=json.dumps(body).encode() if body is not None else None,
                                 method=method,
                                 headers={"Authorization": f"Bearer {_tok}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{method} {path} → HTTP {e.code}\n{e.read().decode()}")


def texts() -> dict:
    """Abschnitte aus Design/AppStore-Texte.md, Schlüssel = Überschrift ohne Klammerzusatz."""
    parts = re.split(r"^## ", TEXTS.read_text(), flags=re.M)[1:]
    out = {}
    for part in parts:
        title, body = part.split("\n", 1)
        out[re.sub(r"\s*\(.*\)$", "", title.strip())] = body.strip()
    return out


LIMITS = {"Untertitel": 30, "Werbetext": 170, "Schlüsselwörter": 100, "Beschreibung": 4000}


def app_id() -> str:
    data = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    if not data:
        raise SystemExit(f"Keine App mit Bundle-ID {BUNDLE_ID} in App Store Connect")
    return data[0]["id"]


def localization(items: list, kind: str):
    for item in items:
        if item["attributes"]["locale"] == LOCALE:
            return item
    raise SystemExit(f"Keine {kind}-Lokalisierung {LOCALE} – Hauptsprache in App Store Connect prüfen")


def editable_version(aid: str):
    for v in call("GET", f"/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS")["data"]:
        if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED",
                                                 "METADATA_REJECTED"):
            return v
    raise SystemExit("Keine bearbeitbare iOS-Version gefunden")


def editable_app_info(aid: str):
    infos = call("GET", f"/v1/apps/{aid}/appInfos")["data"]
    for info in infos:
        if info["attributes"].get("appStoreState") != "READY_FOR_SALE":
            return info
    return infos[0]


def cmd_check():
    aid = app_id()
    v = editable_version(aid)
    print(f"App {aid}, Version {v['attributes']['versionString']} ({v['attributes']['appStoreState']})")
    loc = localization(call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"], "Versions")
    for k in ("promotionalText", "keywords", "description"):
        print(f"  {k}: {len(loc['attributes'].get(k) or '')} Zeichen")
    info = editable_app_info(aid)
    iloc = localization(call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"], "App-Info")
    print(f"  Untertitel: {iloc['attributes'].get('subtitle')!r}")
    for b in call("GET", f"/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=5")["data"]:
        a = b["attributes"]
        print(f"  Build {a['version']}: {a['processingState']}")


def cmd_metadata():
    t = texts()
    for name, limit in LIMITS.items():
        if len(t[name]) > limit:
            raise SystemExit(f"{name}: {len(t[name])} Zeichen, erlaubt {limit}")
    aid = app_id()
    v = editable_version(aid)
    loc = localization(call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"], "Versions")
    call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {
        "type": "appStoreVersionLocalizations", "id": loc["id"],
        "attributes": {"description": t["Beschreibung"], "keywords": t["Schlüsselwörter"],
                       "promotionalText": t["Werbetext"]}}})
    print("Beschreibung, Schlüsselwörter, Werbetext gesetzt")
    info = editable_app_info(aid)
    iloc = localization(call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"], "App-Info")
    call("PATCH", f"/v1/appInfoLocalizations/{iloc['id']}", {"data": {
        "type": "appInfoLocalizations", "id": iloc["id"], "attributes": {"subtitle": t["Untertitel"]}}})
    print("Untertitel gesetzt")


def cmd_testinfo():
    text = next(v for k, v in texts().items() if k.startswith("TestFlight"))
    aid = app_id()
    builds = call("GET", f"/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=1")["data"]
    if not builds:
        raise SystemExit("Noch kein Build")
    build = builds[0]
    existing = call("GET", f"/v1/builds/{build['id']}/betaBuildLocalizations")["data"]
    mine = [x for x in existing if x["attributes"]["locale"] == LOCALE]
    if mine:
        call("PATCH", f"/v1/betaBuildLocalizations/{mine[0]['id']}", {"data": {
            "type": "betaBuildLocalizations", "id": mine[0]["id"], "attributes": {"whatsNew": text}}})
    else:
        call("POST", "/v1/betaBuildLocalizations", {"data": {
            "type": "betaBuildLocalizations", "attributes": {"locale": LOCALE, "whatsNew": text},
            "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
    print(f"„Was soll getestet werden?“ für Build {build['attributes']['version']} gesetzt")


if __name__ == "__main__":
    cmds = {"check": cmd_check, "metadata": cmd_metadata, "testinfo": cmd_testinfo}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        raise SystemExit(__doc__)
    cmds[sys.argv[1]]()
