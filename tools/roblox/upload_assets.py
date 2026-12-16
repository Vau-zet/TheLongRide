#!/usr/bin/env python3
"""Laedt die Blender-Modelle (assets/**/*.fbx) ueber die Roblox Open Cloud API hoch.

Danach laedt das Spiel sie beim Start selbst (InsertService:LoadAsset), ein
Import in Studio ist nicht mehr noetig. Die Asset-IDs landen in
src/shared/ModelIds.luau (von Rojo nach Studio synchronisiert) und assets/asset_ids.json.

Einmal vorbereiten (alles auf DEINEM Computer, den Schluessel nie in Chat oder Git!):
  1. create.roblox.com -> Open Cloud -> API Keys -> Create.
     Berechtigung "Assets": Read und Write. Als Konto-Besitzer den eigenen Account waehlen.
  2. Umgebungsvariablen setzen:
       ROBLOX_API_KEY   der Schluessel
       ROBLOX_USER_ID   deine Roblox-Nutzer-ID (steht in der URL deines Profils)
     oder statt ROBLOX_USER_ID: ROBLOX_GROUP_ID, wenn das Spiel einer Gruppe gehoert.
     Wichtig: Besitzer der Modelle muss derselbe sein wie der Besitzer des Spiels,
     sonst darf das Spiel sie nicht laden.

Aufruf (im Projektordner):
  python3 tools/roblox/upload_assets.py --dry-run     zeigt nur, was passieren wuerde
  python3 tools/roblox/upload_assets.py --force       laedt alles neu hoch (z. B. fuer die Gruppe)
  python3 tools/roblox/upload_assets.py               laedt neue/geaenderte Dateien hoch

Nur die Python-Standardbibliothek wird benutzt. Unveraenderte Dateien werden
uebersprungen (Pruefsumme in assets/asset_ids.json).
"""

import hashlib
import json
import os
import sys
import time
import uuid
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSETS = os.path.join(ROOT, "assets")
IDS_JSON = os.path.join(ASSETS, "asset_ids.json")
IDS_LUAU = os.path.join(ROOT, "src", "shared", "ModelIds.luau")
API = "https://apis.roblox.com/assets/v1"


def find_files():
    """(Name, Gruppe, Pfad). Gruppe: "" = direkt in Assets (RV), sonst Trees/Props."""
    out = []
    if os.path.exists(os.path.join(ASSETS, "RV.fbx")):
        out.append(("RV", "", os.path.join(ASSETS, "RV.fbx")))
    for group in ("Trees", "Props"):
        d = os.path.join(ASSETS, group)
        if os.path.isdir(d):
            for f in sorted(os.listdir(d)):
                if f.lower().endswith(".fbx"):
                    out.append((f[:-4], group, os.path.join(d, f)))
    return out


def sha1(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        h.update(f.read())
    return h.hexdigest()


def multipart(fields, file_field, file_name, file_bytes, file_type):
    boundary = uuid.uuid4().hex
    body = b""
    for k, v in fields.items():
        body += f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
    body += (
        f'--{boundary}\r\nContent-Disposition: form-data; name="{file_field}"; filename="{file_name}"\r\n'
        f"Content-Type: {file_type}\r\n\r\n"
    ).encode()
    body += file_bytes + f"\r\n--{boundary}--\r\n".encode()
    return boundary, body


def call(req, key, retries=5):
    req.add_header("x-api-key", key)
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")
            if e.code == 429 or e.code >= 500:
                wait = 5 * (attempt + 1)
                print(f"    HTTP {e.code}, neuer Versuch in {wait}s")
                time.sleep(wait)
                continue
            raise SystemExit(f"HTTP {e.code}: {text}")
    raise SystemExit("Zu viele Fehlversuche")


def upload(name, path, key, creator):
    with open(path, "rb") as f:
        data = f.read()
    request = json.dumps(
        {
            "assetType": "Model",
            "displayName": "TLR_" + name,
            "description": "The Long Ride: " + name,
            "creationContext": {"creator": creator},
        }
    )
    boundary, body = multipart({"request": request}, "fileContent", os.path.basename(path), data, "model/fbx")
    req = urllib.request.Request(f"{API}/assets", data=body, method="POST")
    req.add_header("Content-Type", f"multipart/form-data; boundary={boundary}")
    op = call(req, key)
    path_op = op.get("path")
    for _ in range(90):
        if op.get("done"):
            break
        time.sleep(2)
        op = call(urllib.request.Request(f"{API}/{path_op}"), key)
    if not op.get("done"):
        raise SystemExit(f"{name}: Zeitueberschreitung beim Warten auf Roblox")
    if "error" in op:
        raise SystemExit(f"{name}: Roblox meldet Fehler: {op['error']}")
    return int(op["response"]["assetId"])


def write_luau(entries):
    lines = [
        "--!strict",
        "-- Von tools/roblox/upload_assets.py erzeugt. Nicht von Hand aendern.",
        "-- Asset-IDs der hochgeladenen Blender-Modelle. Der Server laedt sie beim Start",
        "-- (server/Builders/AssetLoader.luau), wenn sie nicht schon in ServerStorage liegen.",
        "",
        "local ModelIds: { [string]: { group: string, id: number } } = {",
    ]
    for name in sorted(entries):
        e = entries[name]
        lines.append(f'\t["{name}"] = {{ group = "{e["group"]}", id = {e["id"]} }},')
    lines += ["}", "", "return ModelIds", ""]
    with open(IDS_LUAU, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def main():
    dry = "--dry-run" in sys.argv
    # --force: alles neu hochladen, auch unveraenderte Dateien (z. B. nach dem
    # Wechsel des Besitzers von einer Person zur Gruppe)
    force = "--force" in sys.argv
    files = find_files()
    state = {}
    if os.path.exists(IDS_JSON):
        with open(IDS_JSON, encoding="utf-8") as f:
            state = json.load(f)

    # Besitzer merken: gehoert ein Modell noch einer anderen Person/Gruppe,
    # wird es neu hochgeladen (auch ohne --force; ein Abbruch kann so einfach
    # neu gestartet werden, schon Erledigtes wird uebersprungen).
    owner_now = ""
    if os.environ.get("ROBLOX_GROUP_ID", "").strip():
        owner_now = "group:" + os.environ["ROBLOX_GROUP_ID"].strip()
    elif os.environ.get("ROBLOX_USER_ID", "").strip():
        owner_now = "user:" + os.environ["ROBLOX_USER_ID"].strip()

    def needs(n, p):
        e = state.get(n, {})
        if force and e.get("owner") != owner_now:
            return True
        if owner_now and e.get("owner") != owner_now:
            return True
        return e.get("sha1") != sha1(p)

    todo = [(n, g, p) for n, g, p in files if needs(n, p)]
    print(f"{len(files)} Dateien, davon {len(todo)} neu oder geaendert.")
    for n, g, p in todo:
        print(f"  {'(Probe) ' if dry else ''}{g + '/' if g else ''}{n}  ({os.path.getsize(p) // 1024} KB)")
    if dry or not todo:
        return

    key = os.environ.get("ROBLOX_API_KEY", "").strip()
    user = os.environ.get("ROBLOX_USER_ID", "").strip()
    group = os.environ.get("ROBLOX_GROUP_ID", "").strip()
    if not key or not (user or group):
        raise SystemExit("ROBLOX_API_KEY und ROBLOX_USER_ID (oder ROBLOX_GROUP_ID) setzen, siehe Kopf dieser Datei.")
    creator = {"groupId": group} if group else {"userId": user}

    for i, (n, g, p) in enumerate(todo, 1):
        print(f"[{i}/{len(todo)}] {n} ...", flush=True)
        asset_id = upload(n, p, key, creator)
        state[n] = {"group": g, "id": asset_id, "sha1": sha1(p), "owner": owner_now}
        print(f"    ok, Asset-ID {asset_id}")
        # nach jedem Erfolg speichern, damit ein Abbruch nichts verliert
        with open(IDS_JSON, "w", encoding="utf-8") as f:
            json.dump(state, f, indent=1, sort_keys=True)
        write_luau(state)
        time.sleep(1)
    print("Fertig. Jetzt src/shared/ModelIds.luau und assets/asset_ids.json committen und pushen.")


if __name__ == "__main__":
    main()
