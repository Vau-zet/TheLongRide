# Aufgabe für VZ: restliche KI-Figuren fertigstellen

Stand laut `docs/AVATARS.md` auf `test/alles`: **16 von 25 Menschen sind fertig.**

- Fertig: Mara, Lenz, Rosi, Kalle, Haas, Hilde, Brandt, Elif, Tobias, Greta, Kowalski, Ayla, Bernd, Lena, Hannes, Svea.
- Offen (9): Jonas, Matteo, Ines, Wendt, Dima, Lore, Rocco, Roth, Kai.
- Danach: Anomalie-Versionen `<Id>_Anomalie` für alle 25.

Das Aussehen jeder Figur steht in `src/shared/PassengerTypes.luau` (Look je Figur).

## So geht es (siehe auch `docs/AVATARS.md`)

1. Rojo trennen, damit es den Ordner nicht überschreibt.
2. Figur in Studio mit dem KI-Werkzeug erzeugen und in `ServerStorage.PassengerAvatars` legen. Modellname = Passagier-Id.
3. Rechtsklick auf `PassengerAvatars` → „In Datei speichern…“ → `assets/PassengerAvatars.rbxm` überschreiben.
4. Committen, auf `test/alles` pushen, Rojo wieder verbinden.
5. `docs/AVATARS.md` aktualisieren (Stand und Liste der offenen Figuren).

Bis dahin zeigt das Spiel für fehlende Figuren die alte Klotzfigur.

Hinweis: Diese Aufgabe wurde von Claude im Auftrag der Projektleitung eingetragen. Nichts davon wurde in Studio getestet.
