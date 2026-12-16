# Modelle für die Gruppe neu hochladen (für Nils und seinen Claude)

Stand 16.12.2026. Das Spiel (Universe `10784780001`, Place `98120097153259`)
gehört jetzt der Gruppe **TheLongRide-Studio** (Gruppen-ID `920408312`).
Valentin ist Besitzer der Gruppe, Nils hat die Rolle „Developer“.

Modelle, die einer Person gehören, laden im Gruppen-Spiel nicht
(„User is not authorized to access Asset“). Deshalb werden alle Blender-Modelle
einmal neu hochgeladen, diesmal mit der Gruppe als Besitzer.

## Was Nils machen muss

1. Den API-Schlüssel der Gruppe von Valentin bekommen (privat, nicht über GitHub).
2. Seinem Claude den Auftrag unten geben.
3. Wenn das Skript fragt, den Schlüssel einfügen und Enter drücken.

## Auftrag für Nils' Claude (Claude Code auf Nils' PC)

> Das Spiel gehört jetzt der Roblox-Gruppe 920408312. Bitte:
> 1. `git fetch origin` und `origin/test/alles` in meinen aktuellen Branch mergen
>    (Konflikte nur in Doku-Dateien: beide Seiten behalten). Danach gibt es
>    `tools/roblox/gruppe_upload.ps1` und das neue `upload_assets.py`.
> 2. Prüfen, dass Python installiert ist (`python --version`), sonst Bescheid sagen.
> 3. `powershell -ExecutionPolicy Bypass -File tools\roblox\gruppe_upload.ps1`
>    starten. Das Skript fragt mich nach dem API-Schlüssel. Den gebe ich selbst ein,
>    du sollst ihn nie sehen, speichern oder committen.
> 4. Bricht der Upload ab: Skript einfach neu starten, Erledigtes wird übersprungen.
> 5. Zum Schluss prüfen, dass `src/shared/ModelIds.luau` und `assets/asset_ids.json`
>    committet und gepusht sind, und `PROJECT_STATUS.md` / `BUGS_AND_TASKS.md`
>    kurz aktualisieren (T-39: Modelle gehören jetzt der Gruppe).
> 6. Ab jetzt neue oder geänderte Modelle immer mit `ROBLOX_GROUP_ID=920408312`
>    hochladen, nie mit `ROBLOX_USER_ID`.

## Was das Skript macht

- fragt einmal nach dem Schlüssel (wird beim Tippen nicht angezeigt, nicht gespeichert)
- Probe-Lauf: zeigt, welche Modelle hochgeladen werden
- lädt alle Modelle für die Gruppe hoch (`upload_assets.py --force`); Modelle,
  die schon der Gruppe gehören, werden übersprungen
- committet und pusht die neuen IDs (`ModelIds.luau`, `asset_ids.json`)
- löscht den Schlüssel am Ende wieder aus dem Fenster

## Sicherheit

- Der Schlüssel darf nur „Assets API“ (Lesen/Schreiben). An Geld, Spieler,
  Rollen oder das Spiel selbst kommt man damit nicht.
- Er gehört nie in eine Datei im Repo, in einen Commit oder in einen öffentlichen Chat.
- Valentin kann ihn jederzeit unter Gruppe → API-Schlüssel sperren.
