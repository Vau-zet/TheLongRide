# Modelle für die Gruppe hochladen (Stand 16.12.2026)

Das Spiel (Universe `10784780001`, Place `98120097153259`) gehört jetzt der
Gruppe **TheLongRide-Studio** (Gruppen-ID `920408312`). Valentin ist Besitzer der
Gruppe, Nils hat die Rolle „Developer“.

Modelle, die einer Person gehören, laden im Gruppen-Spiel nicht
(„User is not authorized to access Asset“). Darum werden alle Blender-Modelle
einmal neu hochgeladen, diesmal mit der Gruppe als Besitzer.

**Das Repo ist öffentlich. Der API-Schlüssel steht nirgends im Repo, nur im
GitHub-Secret `ROBLOX_API_KEY`.**

## Weg 1: automatisch über GitHub (empfohlen)

Die Action `.github/workflows/upload-assets.yml` lädt Modelle hoch, sobald
`.fbx`-Dateien gepusht werden, oder per Knopf. Besitzer ist immer die Gruppe
920408312. Modelle, die noch einer Person gehören, lädt sie automatisch neu hoch.

Einmalig (Valentin):
1. Gruppen-API-Schlüssel anlegen (Creator Hub → Gruppe → API-Schlüssel →
   „Gruppen-API-Schlüssel erstellen“, nur **Assets API** Lesen + Schreiben,
   Ablaufdatum ~30 Tage).
2. GitHub → Repo → Settings → Secrets and variables → Actions →
   `ROBLOX_API_KEY` mit dem Gruppen-Schlüssel anlegen bzw. überschreiben.
3. GitHub → Actions → „Upload Roblox-Modelle“ → **Run workflow** → Branch
   `test/alles` → starten. Die Action committet die neuen IDs nach `test/alles`.

Danach (Nils' Claude):
> `origin/test/alles` in meinen Branch mergen. Bei Konflikten in
> `src/shared/ModelIds.luau` und `assets/asset_ids.json` die Version aus
> `test/alles` nehmen (dort stehen die neuen Gruppen-IDs), bei Doku-Dateien
> beide Seiten behalten. Danach pushen. Neue Modelle ab jetzt einfach als `.fbx`
> pushen, die Action lädt sie für die Gruppe hoch.

## Weg 2: vom eigenen PC (falls die Action nicht geht)

`powershell -ExecutionPolicy Bypass -File tools\roblox\gruppe_upload.ps1`
fragt nach dem Gruppen-Schlüssel (wird nicht gespeichert), lädt alles für die
Gruppe hoch und pusht die neuen IDs.

## Sicherheit

- Der Schlüssel darf nur „Assets API“ (Lesen/Schreiben). An Geld, Spieler,
  Rollen oder das Spiel selbst kommt man damit nicht.
- Er gehört nie in eine Datei, einen Commit, ein Issue oder einen öffentlichen Chat.
- Die Action läuft nur bei Pushes (Schreibrecht nötig) oder per Knopf, nie bei
  Pull Requests von Fremden.
- Valentin kann den Schlüssel jederzeit unter Gruppe → API-Schlüssel sperren.
