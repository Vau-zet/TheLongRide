# TheLongRide

Kooperatives Roblox-Horror-Roadtrip-Spiel für 1 bis 4 Spieler.
Wen lasst ihr in euer Wohnmobil, und wem vertraut ihr nicht?

## Starten

1. [Aftman](https://github.com/LPGhatguy/aftman) installieren, dann im Projektordner `aftman install`.
2. `rojo serve`
3. In Roblox Studio das Rojo-Plugin öffnen und auf **Connect** klicken.
4. **Play** drücken.

## Steuerung

| Taste | Aktion |
| --- | --- |
| W A S D | Laufen / Fahren (im Fahrersitz) |
| S im Stand halten | Rückwärtsgang |
| Q | Handbremse (im Fahrersitz) |
| L | Scheinwerfer an/aus (im Fahrersitz) |
| V | Kamera: Ego-Perspektive / Verfolgerkamera (nur am Steuer) |
| Leertaste | Aussteigen |
| E | Interagieren (Tür, Fenster, Lichtschalter, Ansprechen, Tanken) |
| F (halten) | Passagier rauswerfen |

Das Spiel läuft immer in der Ego-Perspektive.

## 3D-Modelle (Blender)

Wohnmobil, 33 Bäume, Sträucher, Felsen und Baumstämme sowie 11 Kulissen-Modelle
(Autos, Zapfsäule, Bushaltestelle, Werkstatt, Wohnwagen, Zeltplatz, Hochsitz,
Strommast, Telefonzelle, Kanister) entstehen per Skript in Blender (`tools/blender`).
Die fertigen Dateien liegen in `assets/` und werden in Roblox Studio importiert.
Anleitung: [docs/ASSETS.md](docs/ASSETS.md).

## Dokumente

- [Projektstatus](PROJECT_STATUS.md)
- [Fehler und Aufgaben](BUGS_AND_TASKS.md)
- [Game Design](docs/GAME_DESIGN.md)
- [Architektur](docs/ARCHITECTURE.md)
- [Kartenplan](docs/MAP_PLAN.md)
- [Wie Claude auf GitHub hochlädt](docs/GITHUB_WORKFLOW.md)
- [Regeln für KI-Agenten](AGENTS.md)
