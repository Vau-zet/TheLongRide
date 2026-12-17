# KI-Figuren der Passagiere

Die Passagiere sind realistische Figuren, erzeugt mit dem KI-Tool in Roblox Studio
(`generate_avatar`, Pipeline `npc`, Dynamic Head). Sie liegen als **eine Datei**
im Repo: `assets/PassengerAvatars.rbxm` (ein Ordner mit je einem Modell pro Figur).

Rojo legt die Datei automatisch nach `ServerStorage → PassengerAvatars`
(siehe `default.project.json`). Wer `test/alles` holt und Rojo verbindet, hat alle Figuren.

- Name des Modells = Passagier-Id aus `src/shared/PassengerTypes.luau` (z. B. `Mara`).
- `<Id>_Anomalie` = wahre Gestalt der Anomalie, die die Türkamera zeigt (noch keine erzeugt).
- Fehlt eine Figur, baut `Characters.build` die alte Klotzfigur als Ersatz.

## Neue Figur hinzufügen oder ändern

Rojo synchronisiert nur in eine Richtung (Datei → Studio). Änderungen am Ordner in
Studio gehen beim nächsten Sync verloren, wenn sie nicht in die Datei kommen:

1. Rojo trennen (sonst überschreibt es den Ordner).
2. Figur in Studio erzeugen und in `ServerStorage.PassengerAvatars` legen, Namen = Id.
3. Rechtsklick auf `PassengerAvatars` → „In Datei speichern…“ →
   `assets/PassengerAvatars.rbxm` überschreiben.
4. Committen, pushen, Rojo wieder verbinden.

Stand 17.12.2026: alle 25 Menschen erzeugt. Die 9 neuen (Jonas, Matteo, Ines, Wendt,
Dima, Lore, Rocco, Roth, Kai) liegen in Studio schon in `PassengerAvatars` (Sicherung in
`ServerStorage.NewAvatars`), müssen aber noch per „In Datei speichern…“ in
`assets/PassengerAvatars.rbxm` landen. Offen: alle Anomalie-Formen (`<Id>_Anomalie`).

## Animationen

Die Roblox-Standardanimationen knicken bei diesen Skeletten die Knie ein. Darum nutzen
KI-Figuren eigene, mit dem KI-Tool erzeugte Animationen (`src/server/Builders/NpcAnimate.luau`,
`IDS_AI`, `IDS_AI_OLD`). Alte Figuren (Hilde, Kowalski) stehen gebückt und gehen langsamer.
Die Animationen gehören dem Konto, dem das Spiel gehört. Nach dem Wechsel zur Gruppe
müssen sie neu erzeugt bzw. für die Gruppe hochgeladen werden.
