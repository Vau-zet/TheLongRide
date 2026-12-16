# Hinweise für KI-Agenten (Claude, Freebuff, Codex …)

Roblox-Koop-Horrorspiel „The Long Ride“: 1–4 Spieler fahren mit einem Wohnmobil
durch einen nächtlichen Wald und entscheiden, wen sie mitnehmen.

## Zuerst lesen

1. `PROJECT_STATUS.md`: was es gibt, was fehlt, Testplan
2. `BUGS_AND_TASKS.md`: offene Risiken und Aufgaben
3. `docs/GAME_DESIGN.md`, `docs/ARCHITECTURE.md`, `docs/ASSETS.md`

## Regeln

- **Keine Testergebnisse erfinden.** Klar sagen, was nicht getestet wurde.
- **Nichts Wichtiges löschen**, ohne es vorher anzusehen.
- Nach jeder Änderung `PROJECT_STATUS.md` und `BUGS_AND_TASKS.md` aktualisieren.
- Texte im Spiel und in den Dokumenten auf Deutsch, **mit echten Umlauten (ä, ö, ü, ß)** in allen Spieltexten. Nur Schlüssel/Ids bleiben ASCII.
- Luau mit `--!strict`. Spielregeln entscheidet nur der Server, der Client zeigt an.
- Neue Server-Systeme in `src/server/init.server.luau` (ORDER) eintragen,
  neue Client-Controller in `src/client/init.client.luau`.
- Neue RemoteEvents nur über `src/shared/Remotes.luau`.
- Blender-Modelle entstehen per Skript (`tools/blender/*.py`), nicht von Hand.
  Neue Materialnamen in `tools/blender/rbxlib.py` (COLORS) **und**
  `src/shared/AssetLook.luau` eintragen.

## Arbeiten mit Git

- Arbeits-Branch: `claude/prototyp-wohnmobil` (oder ein eigener neuer Branch).
- Kleine Commits mit verständlicher Nachricht, danach `git push`.
- Nicht direkt auf `main` pushen, sondern einen Pull Request öffnen.

## Testen

Code läuft nur in Roblox Studio (über Rojo: `rojo serve`, siehe `README.md`).
Ohne Studio kann man nur die Syntax prüfen, zum Beispiel mit StyLua.
