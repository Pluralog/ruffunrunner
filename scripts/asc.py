#!/usr/bin/env python3
"""App Store Connect API für Ruff un Runner (braucht nur `cryptography`).

    python3 scripts/asc.py check       # App, Versionen, Builds, vorhandene Texte
    python3 scripts/asc.py metadata    # Untertitel, Werbetext, Beschreibung, Schlüsselwörter
    python3 scripts/asc.py testinfo    # „Was soll getestet werden?“ für den neuesten Build
    python3 scripts/asc.py appinfo     # Kategorie, Altersfreigabe, Rechte, URLs, Prüfhinweise, Build, Game Center
    python3 scripts/asc.py pricing     # kostenlos, in allen Ländern
    python3 scripts/asc.py screenshots # Design/Screenshots/iPhone-6.9 und iPad-13 hochladen (ersetzt)

Texte kommen aus Design/AppStore-Texte.md. Der API-Schlüssel ist ein Teamschlüssel und gilt für
alle Apps: ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8 und ~/.appstoreconnect/asc.json
({"key_id": …, "issuer_id": …, "review_contact": {"firstName", "lastName", "phone", "email"}}).
ASC_KEY_DIR / ASC_KEY_ID / ASC_ISSUER_ID überschreiben das. Der Prüfkontakt steht bewusst nur dort.
Das Skript reicht nichts zur Prüfung ein.
"""
import base64, hashlib, json, os, re, sys, time, urllib.error, urllib.request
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


def first(path: str):
    data = call("GET", path).get("data")
    return data[0] if isinstance(data, list) and data else data


def cmd_appinfo():
    t = texts()
    aid = app_id()
    call("PATCH", f"/v1/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {
        "contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}})
    print("Inhaltsrechte: keine Inhalte Dritter")

    info = editable_app_info(aid)
    call("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "GAMES"}},
        "primarySubcategoryOne": {"data": {"type": "appCategories", "id": "GAMES_CARD"}},
        "primarySubcategoryTwo": {"data": {"type": "appCategories", "id": "GAMES_BOARD"}}}}})
    print("Kategorie: Spiele › Karten, Brettspiele")

    # Kartenspiel ohne Einsatz, ohne Chat, ohne fremde Inhalte → alles „keine“.
    none = ["alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
            "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation",
            "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity",
            "violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic"]
    no = ["advertising", "ageAssurance", "datingAndRelationships", "gambling", "healthOrWellnessTopics", "lootBox", "messagingAndChat",
          "parentalControls", "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess", "userGeneratedContent"]
    rating = first(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    known = rating["attributes"]
    attrs = {k: "NONE" for k in none if k in known} | {k: False for k in no if k in known}
    call("PATCH", f"/v1/ageRatingDeclarations/{rating['id']}", {"data": {
        "type": "ageRatingDeclarations", "id": rating["id"], "attributes": attrs}})
    print(f"Altersfreigabe: {len(attrs)} Angaben, alle „keine“")

    iloc = localization(call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"], "App-Info")
    call("PATCH", f"/v1/appInfoLocalizations/{iloc['id']}", {"data": {
        "type": "appInfoLocalizations", "id": iloc["id"], "attributes": {"privacyPolicyUrl": t["Datenschutz-URL"]}}})
    print("Datenschutz-URL gesetzt")

    v = editable_version(aid)
    loc = localization(call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"], "Versions")
    call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {
        "type": "appStoreVersionLocalizations", "id": loc["id"], "attributes": {"supportUrl": t["Support-URL"]}}})
    print("Support-URL gesetzt")

    contact = _CONF.get("review_contact")
    if not contact:
        raise SystemExit(f"review_contact fehlt in {_CONF_FILE}")
    review = {"contactFirstName": contact["firstName"], "contactLastName": contact["lastName"],
              "contactPhone": contact["phone"], "contactEmail": contact["email"],
              "demoAccountRequired": False, "notes": t["Hinweise für die Prüfung"]}
    detail = call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
    if detail:
        call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", {"data": {
            "type": "appStoreReviewDetails", "id": detail["id"], "attributes": review}})
    else:
        call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": review,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}}})
    print("Prüfkontakt und Hinweise gesetzt")

    build = first(f"/v1/builds?filter[app]={aid}&filter[processingState]=VALID&sort=-uploadedDate&limit=1")
    call("PATCH", f"/v1/appStoreVersions/{v['id']}/relationships/build",
         {"data": {"type": "builds", "id": build["id"]}})
    print(f"Build {build['attributes']['version']} an Version {v['attributes']['versionString']} gehängt")

    # Build hat die Game-Center-Berechtigung → Häkchen „Game Center“ an der Version ist Pflicht.
    if not call("GET", f"/v1/apps/{aid}/gameCenterDetail").get("data"):
        call("POST", "/v1/gameCenterDetails", {"data": {"type": "gameCenterDetails",
             "relationships": {"app": {"data": {"type": "apps", "id": aid}}}}})
    if not call("GET", f"/v1/appStoreVersions/{v['id']}/gameCenterAppVersion").get("data"):
        call("POST", "/v1/gameCenterAppVersions", {"data": {"type": "gameCenterAppVersions",
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}}})
    print("Game Center an der Version aktiviert")


def cmd_pricing():
    aid = app_id()
    points = call("GET", f"/v1/apps/{aid}/appPricePoints?filter[territory]=USA&limit=200")["data"]
    free = next(p for p in points if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "/v1/appPriceSchedules", {
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": aid}},
            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
    print("Preis: kostenlos")

    territories, path = [], "/v1/territories?limit=200"
    while path:
        r = call("GET", path)
        territories += [x["id"] for x in r["data"]]
        nxt = r.get("links", {}).get("next")
        path = nxt.replace(API, "") if nxt else None
    try:
        call("POST", "/v2/appAvailabilities", {
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                     "relationships": {
                         "app": {"data": {"type": "apps", "id": aid}},
                         "territoryAvailabilities": {"data": [
                             {"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in territories]}}},
            "included": [{"type": "territoryAvailabilities", "id": f"${{{t}}}", "attributes": {"available": True},
                          "relationships": {"territory": {"data": {"type": "territories", "id": t}}}}
                         for t in territories]})
        print(f"Verfügbar in {len(territories)} Ländern und Regionen, auch in neuen")
    except SystemExit as e:
        if "409" in str(e) or "already" in str(e).lower():
            print("Verfügbarkeit war schon gesetzt")
        else:
            raise


# Ordner in Design/Screenshots → Anzeigetyp in App Store Connect
SHOT_SETS = {"iPhone-6.9": "APP_IPHONE_67", "iPad-13": "APP_IPAD_PRO_3GEN_129"}


def cmd_screenshots():
    aid = app_id()
    v = editable_version(aid)
    loc = localization(call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"], "Versions")
    sets = {s["attributes"]["screenshotDisplayType"]: s for s in
            call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]}
    for folder, kind in SHOT_SETS.items():
        files = sorted((ROOT / "Design/Screenshots" / folder).glob("*.png"))
        if not files:
            continue
        if kind in sets:
            for old in call("GET", f"/v1/appScreenshotSets/{sets[kind]['id']}/appScreenshots")["data"]:
                call("DELETE", f"/v1/appScreenshots/{old['id']}")
            set_id = sets[kind]["id"]
        else:
            set_id = call("POST", "/v1/appScreenshotSets", {"data": {
                "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": kind},
                "relationships": {"appStoreVersionLocalization": {
                    "data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}}}})["data"]["id"]
        for f in files:
            raw = f.read_bytes()
            shot = call("POST", "/v1/appScreenshots", {"data": {
                "type": "appScreenshots", "attributes": {"fileName": f.name, "fileSize": len(raw)},
                "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
            for op in shot["attributes"]["uploadOperations"]:
                part = raw[op["offset"]:op["offset"] + op["length"]]
                req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                             headers={h["name"]: h["value"] for h in op["requestHeaders"]})
                urllib.request.urlopen(req).read()
            call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {
                "type": "appScreenshots", "id": shot["id"],
                "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}}})
            print(f"{folder}/{f.name} hochgeladen")
    time.sleep(5)
    for kind in SHOT_SETS.values():
        s = next((x for x in call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
                  if x["attributes"]["screenshotDisplayType"] == kind), None)
        if s:
            states = [x["attributes"]["assetDeliveryState"]["state"]
                      for x in call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")["data"]]
            print(f"  {kind}: {states}")


if __name__ == "__main__":
    cmds = {"check": cmd_check, "metadata": cmd_metadata, "testinfo": cmd_testinfo, "appinfo": cmd_appinfo,
            "pricing": cmd_pricing, "screenshots": cmd_screenshots}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        raise SystemExit(__doc__)
    cmds[sys.argv[1]]()
