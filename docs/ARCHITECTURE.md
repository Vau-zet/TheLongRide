# Technische Architektur

## Werkzeuge

- Rojo 7.7.1 (über Aftman, siehe `aftman.toml`) synchronisiert `src/` nach Roblox Studio.
- Luau mit `--!strict` in allen Dateien.
- Welt und Wohnmobil werden **per Code als Greybox** gebaut (Kollision, Physik).
- Das sichtbare Wohnmobil und die Bäume kommen aus **Blender-Skripten**
  (`tools/blender`, Ergebnis in `assets/`). Nach dem Import liegen sie in
  `ServerStorage.Assets` und werden automatisch benutzt. Details: `docs/ASSETS.md`.

## Ordnerstruktur

```text
src/
├── shared/                 -> ReplicatedStorage.Shared (Client kann lesen!)
│   ├── Config.luau         Alle Zahlenwerte (Preise, Tempo, Schaden …)
│   ├── PassengerTypes.luau Texte und Werte der Passagiertypen
│   ├── AssetLook.luau      Farben/Materialien der Blender-Teile nach Namen
│   └── Remotes.luau        Liste aller RemoteEvents
├── server/                 -> ServerScriptService.Server
│   ├── init.server.luau    Einziges Server-Script, startet die Systeme
│   ├── Net.luau            Erstellt Remotes, Rate-Limits
│   ├── Builders/
│   │   └── RVBuilder.luau  Baut das Wohnmobil (Greybox)
│   └── Systems/            Ein Modul pro System, Start in fester Reihenfolge
│       ├── GameState.luau  Geld, Benzin, Strecke, Rundenstatus
│       ├── World.luau      Teststraße, Startplatz, Haltestelle, Tankstelle
│       ├── Atmosphere.luau Licht, Nebel, Tag-Nacht
│       ├── Vehicle.luau    Fahren, Benzin, Tür, Tanken
│       ├── Passengers.luau Begegnungen, Entscheidungen, Verhalten
│       └── Round.luau      Spawn, Tod, Game Over, neue Runde
└── client/                 -> StarterPlayerScripts.Client
    ├── init.client.luau    Einziges LocalScript, startet die Controller
    └── Controllers/
        ├── Ui.luau             ScreenGui, Bausteine, Meldungen
        ├── CameraController    Feste Ego-Perspektive
        ├── Hud.luau            Geld, Benzin, Tempo, Strecke
        ├── Dialog.luau         Gespräch mit Fremden
        └── GameOver.luau       Zuschauen und Game-Over-Bildschirm
```

## Start-Reihenfolge

Server: `GameState → World → Atmosphere → Vehicle → Passengers → Round`.
Zuerst `init()` für alle (ohne Warten), dann `start()` (Schleifen).

## Server-Autorität

| Thema | Entscheidet | Client darf |
| --- | --- | --- |
| Geld, Benzin, Strecke | Server (Attribute an `ReplicatedStorage.GameState`) | nur lesen |
| Passagier-Typ und -Verhalten | Server | nur Texte sehen |
| Mitnehmen / Ablehnen | Server prüft Abstand, Zustand, Rate-Limit | Wahl senden |
| Schaden, Tod, Game Over | Server | Anzeige |
| Neue Runde | Server, wenn alle bereit | „bereit“ senden |
| Fahrphysik | Fahrer-Client als Network Owner, Motor/Lenkung setzt der Server | Lenkrad/Gas (VehicleSeat) |

Remotes (`shared/Remotes.luau`): `PassengerDialog`, `PassengerDecision`,
`Notify`, `GameOver`, `RequestNewRound`. Eingehende Remotes laufen über
`Net.on` mit Rate-Limit und Typprüfung im Handler.

## Fahrzeugphysik

- Fahrgestell (Boden) trägt die Masse, Ballast unten gegen Umkippen,
  alle anderen Aufbauteile sind `Massless` und angeschweißt.
- Pro Rad: `PrismaticConstraint` (senkrechter Federweg) + `SpringConstraint`,
  vorne zusätzlich `HingeConstraint` als Lenk-Servo, Radachse als `HingeConstraint`
  (hinten Motor = Heckantrieb).
- Federhärte und Motorkraft werden beim Spawnen **aus der Masse berechnet**
  (`RVBuilder.tuneSuspension`), damit Modelländerungen die Federung nicht zerstören.
- Räder und Aufbau sind in getrennten Kollisionsgruppen (`RVWheels`, `RVBody`).

## Hinweise für Team Create

- Code wird nur über Git/Rojo geändert, nicht direkt in Studio. Sonst überschreibt
  Rojo die Änderungen beim nächsten Sync.
- In Studio bauen (Team Create) darf man alles, was nicht von Rojo verwaltet wird,
  z. B. Modelle in `ServerStorage` oder `Workspace`, solange es nicht mit den
  Greybox-Teilen aus `World.luau` kollidiert.
- `Players.MaxPlayers = 4` muss in den Spieleinstellungen (Game Settings →
  Places) gesetzt werden, das geht nicht per Script.
