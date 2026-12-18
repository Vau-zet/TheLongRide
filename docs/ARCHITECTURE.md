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
│   ├── Regions.luau        Regionen der Strecke: Boden, Baumarten, Nebel, Farben
│   └── Remotes.luau        Liste aller RemoteEvents
├── server/                 -> ServerScriptService.Server
│   ├── init.server.luau    Einziges Server-Script, startet die Systeme
│   ├── Net.luau            Erstellt Remotes, Rate-Limits
│   ├── Builders/
│   │   ├── RVBuilder.luau  Baut das Wohnmobil (Greybox) mit Türkamera und Monitoren
│   │   └── Characters.luau Baut Figuren und ihre Kamera-Doppel
│   └── Systems/            Ein Modul pro System, Start in fester Reihenfolge
│       ├── GameState.luau  Geld, Benzin, Strecke, Rundenstatus
│       ├── World.luau      Straße, Regionen, Vegetation, Haltepunkte, Tankstellen
│       ├── Atmosphere.luau Licht, Nebel, Tag-Nacht
│       ├── Vehicle.luau    Strecke, Benzin, Licht, Parkbremse, Tür, Tanken
│       ├── Passengers.luau Begegnungen, Entscheidungen, Verhalten
│       ├── Npcs.luau       Tankwarte, Mechaniker, Geist, Telefonzelle
│       └── Round.luau      Spawn, Tod, Game Over, neue Runde
└── client/                 -> StarterPlayerScripts.Client
    ├── init.client.luau    Einziges LocalScript, startet die Controller
    └── Controllers/
        ├── Ui.luau             ScreenGui, Bausteine, Meldungen
        ├── CameraController    Feste Ego-Perspektive
        ├── DriveController     Fahrsystem (nur beim Fahrer aktiv)
        ├── Region.luau         Nebel/Farbe je Region, Regionsname
        ├── DoorCam.luau        Bild der Türkamera auf den Monitoren
        ├── Hud.luau            Geld, Benzin, Tempo, Strecke, Gang, Drehzahl
        ├── Dialog.luau         Gespräch mit Fremden
        └── GameOver.luau       Zuschauen und Game-Over-Bildschirm
```

## Start-Reihenfolge

Server: `GameState → World → Atmosphere → Vehicle → Passengers → Npcs → Round`.

## Türkamera

`Characters.attachDouble` legt für jede Figur ein Doppel in
`ReplicatedStorage.CameraDoubles` an (Name = Attribut `CamId` der Figur, Tag
`CamSubject`). Für Menschen ist es eine Kopie, für böse Wesen fehlt etwas oder ist
verändert. `DoorCam` (Client) klont die Doppel in einen ViewportFrame je Monitor
und setzt jedes Bild ihre Teile auf die Teile der echten Figur (Attribute
`Follow` und `Offset`). Kamera-Position: Teil mit Tag `DoorCamLens`, Monitore:
Tag `DoorCamScreen`. Gerendert wird mit 20 Bildern/s und nur, wenn der Spieler
höchstens 30 Studs von einem Monitor entfernt ist.
Zuerst `init()` für alle (ohne Warten), dann `start()` (Schleifen).

## Server-Autorität

| Thema | Entscheidet | Client darf |
| --- | --- | --- |
| Geld, Benzin, Strecke | Server (Attribute an `ReplicatedStorage.GameState`) | nur lesen |
| Passagier-Typ und -Verhalten | Server | nur Texte sehen |
| Mitnehmen / Ablehnen | Server prüft Abstand, Zustand, Rate-Limit | Wahl senden |
| Schaden, Tod, Game Over | Server | Anzeige |
| Neue Runde | Server, wenn alle bereit | „bereit“ senden |
| Fahrphysik | Fahrer-Client als Network Owner berechnet Motor, Bremsen, Lenkung | fahren; Strecke und Benzin misst der Server |
| Scheinwerfer | Server (prüft, dass der Absender am Steuer sitzt) | „lights“ senden |

Remotes (`shared/Remotes.luau`): `PassengerDialog`, `PassengerDecision`,
`Notify`, `GameOver`, `RequestNewRound`, `VehicleControl`. Eingehende Remotes laufen über
`Net.on` mit Rate-Limit und Typprüfung im Handler.

## Fahrzeugphysik

- Fahrgestell (Boden) trägt die Masse, Ballast unten gegen Umkippen,
  alle anderen Aufbauteile sind `Massless` und angeschweißt.
- Pro Rad: `PrismaticConstraint` (senkrechter Federweg) + `SpringConstraint`,
  vorne zusätzlich `HingeConstraint` „Steer“ als Lenk-Servo, Radachse
  `HingeConstraint` „Axle“ als Motor an allen Rädern (hinten Antrieb, überall Bremse).
- Federhärte wird beim Spawnen **aus der Masse berechnet**
  (`RVBuilder.tuneSuspension`), die Masse steht als Attribut `TotalMass` am Fahrgestell.
- **Fahrsystem** (`DriveController`, nur beim Fahrer): Motor mit Drehmomentkurve,
  4-Gang-Automatik, Rückwärtsgang (S im Stand halten), Bremsen 60/40,
  Handbremse hinten, Motorbremse, Rollwiderstand. Antrieb = Motor-Hinge mit
  Ziel-Drehzahl bei Drehzahlgrenze und Drehmoment-Obergrenze aus Zugkraft;
  Bremsen = Ziel 0 mit Bremsmoment. Alle Kräfte als Anteil von Masse · g
  (`Config.Vehicle`), damit das Fahrgefühl bei Modelländerungen gleich bleibt.
- Lenkung mit Ackermann-Winkeln, geschwindigkeitsabhängig weniger Einschlag.
- Stabilisator: `Torque` „AntiRoll“ am Fahrgestell gegen Wanken und Nicken.
- Ohne Fahrer setzt der Server die Parkbremse. Brems- und Rückfahrlicht setzt
  der Server aus `VehicleSeat.ThrottleFloat` und Tempo, damit alle sie sehen.
- Räder und Aufbau sind in getrennten Kollisionsgruppen (`RVWheels`, `RVBody`).

## Hinweise für Team Create

- Code wird nur über Git/Rojo geändert, nicht direkt in Studio. Sonst überschreibt
  Rojo die Änderungen beim nächsten Sync.
- In Studio bauen (Team Create) darf man alles, was nicht von Rojo verwaltet wird,
  z. B. Modelle in `ServerStorage` oder `Workspace`, solange es nicht mit den
  Greybox-Teilen aus `World.luau` kollidiert.
- `Players.MaxPlayers = 4` muss in den Spieleinstellungen (Game Settings →
  Places) gesetzt werden, das geht nicht per Script.
