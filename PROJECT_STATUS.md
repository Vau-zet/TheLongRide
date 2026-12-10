# Projektstatus

Letzte Aktualisierung: 10.12.2026

## Wichtig vorab

**Nichts davon wurde bisher in Roblox Studio getestet.** Der Code wurde ohne
Studio, ohne Rojo-Build und ohne Luau-Typprüfung geschrieben. Erste Aufgabe ist
daher ein Test in Studio (siehe Testplan unten). Fehler bitte in
`BUGS_AND_TASKS.md` eintragen.

## Was es gibt (geschrieben, ungetestet)

- Projektstruktur mit je einem Server- und Client-Einstiegspunkt.
- Teststrecke: Startplatz, 2 km Landstraße durch den Wald, Bushaltestelle,
  Rastplatz mit Tankstelle, Straßensperre.
- Begehbares Wohnmobil mit Fahrerkabine, Beifahrersitz, Sitzecke, Küche,
  Kühlschrank, Schränken, Schlafbereich, Fenstern, Tür und Stufen.
- Fahren mit Federung, Lenkung, Heckantrieb, Bremse und Rückwärtsgang.
- Benzinverbrauch, Tankanzeige, Tanken gegen Geld an der Zapfsäule.
- Passagiere: freundlich, verdächtig, gefährlich, mit Dialog und Entscheidung.
- Tod, Zuschauen, gemeinsames Game Over und neue Runde.
- Feste Ego-Perspektive.
- Detailliertes Wohnmobil und 10 Bäume aus Blender (`assets/`), werden nach
  dem Import in Studio automatisch benutzt (Anleitung `docs/ASSETS.md`).
- Grundstimmung: Dämmerung, Nebel, Tag-Nacht-Wechsel.

## Was gerade entwickelt wird

- Phase 2 abschließen: Test und Feinabstimmung von Fahrzeug und Innenraum.

## Was noch fehlt

- Phase 3: Inventar und Vorräte, Essen/Trinken/Schlafen, Reifen- und
  Motorschäden, Reparaturen, Laden an der Tankstelle.
- Phase 4: Weitere Gebiete, Kreaturen, Ereignisse, Wetter, Sound.
- Licht-Schalter, Fenster öffnen, Hupe.
- Sounds (Motor, Umgebung, Passagiere).
- Animationen für Passagiere (bisher Standard-Animationen).

## Entscheidungen

| Entscheidung | Begründung |
| --- | --- |
| Welt und Wohnmobil im Prototyp per Code (Greybox) | Versionierbar in Git, beide Entwickler können ändern, später durch Modelle ersetzbar |
| Fahrphysik simuliert der Fahrer (Network Owner), Motor setzt der Server | Flüssiges Fahren, trotzdem kontrolliert der Server Benzin und Tempo |
| Federhärte wird aus der Masse berechnet | Modelländerungen zerstören die Federung nicht |
| Passagiertyp nur auf dem Server | Spieler sollen Hinweise deuten, nicht im Code nachsehen |
| Keine Waffen, nur Rauswerfen (F halten) | Passt zum Konzept „Vertrauen“; Waffen sind offene Frage |
| Spieler, die mitten in einer Runde beitreten, leben | Freunde können später dazukommen |
| Kein Speichern zwischen Runden | Noch nicht nötig, siehe offene Fragen im GDD |
| Immer Ego-Perspektive | Wunsch des Teams (10.12.2026) |
| Blender-Modelle per Skript statt von Hand | Reproduzierbar und änderbar; Greybox bleibt für Kollision |

## Testplan für Studio (zuerst)

1. `rojo serve` starten, in Studio verbinden. Modelle nach `docs/ASSETS.md`
   importieren. **Play** (1 Spieler). Im Output muss `Blender-Modell: true` stehen.
2. Wohnmobil steht auf der Straße, fällt nicht um, federt leicht ein?
3. Einsteigen über die Stufen, Tür öffnen/schließen (E).
4. Fahrersitz: W/S/A/D. Fährt es vorwärts? (Wenn rückwärts: `Config.Vehicle.DriveSign = -1`.)
5. Während der Fahrt im Innenraum herumlaufen: Bleibt man drin?
6. Zur Bushaltestelle fahren, Fremden ansprechen, Mitnehmen testen.
7. Rastplatz: Tanken an der Zapfsäule.
8. **Test → Clients and Servers → 2 Spieler**: Einer fährt, einer läuft im Innenraum.
9. Tod testen (z. B. vom Dach springen oder gefährlicher Passagier), Game Over mit 2 Spielern.

## Aufgaben für den zweiten Entwickler

Klar getrennt, damit sich niemand in die Quere kommt:

| Bereich | Wer | Dateien |
| --- | --- | --- |
| Blender-Modelle in Studio importieren und prüfen | Entwickler 2 | `ServerStorage/Assets` (siehe `docs/ASSETS.md`) |
| Gebäude und Kulisse an Haltestelle und Rastplatz | Entwickler 2 | `World.luau` Abschnitte `buildPassengerSpot`, `buildRestStop` oder Studio-Modelle |
| Sounds (Motor, Wald, Wind, Stimmen) | Entwickler 2 | neue `Assets`-Ordner |
| Systeme: Inventar, Bedürfnisse, Schäden | Entwickler 1 / Claude | `server/Systems/*` neu |
| Passagier-Verhalten erweitern | Entwickler 1 / Claude | `Passengers.luau`, `PassengerTypes.luau` |
