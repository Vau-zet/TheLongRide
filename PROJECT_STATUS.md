# Projektstatus

Letzte Aktualisierung: 15.12.2026

## Wichtig vorab

**Nichts davon wurde bisher in Roblox Studio getestet.** Der Code wurde ohne
Studio, ohne Rojo-Build und ohne Luau-Typprüfung geschrieben. Erste Aufgabe ist
daher ein Test in Studio (siehe Testplan unten). Fehler bitte in
`BUGS_AND_TASKS.md` eintragen.

## Änderung 15.12.2026: Wohnmobil-Innenraum neu (ungetestet in Studio)

`tools/blender/rv_interior.py` baut den Innenraum mit mehr Details und ohne Z-Fighting-Ebenen neu (siehe T-39 in `BUGS_AND_TASKS.md`). `RV.fbx` neu gebaut, in Studio nicht geprueft.

## Änderung 15.12.2026: Neue Bäume (ungetestet in Studio)

`tools/blender/trees_real.py` ersetzt 7 Hauptbaumarten durch realistischere Modelle (siehe T-40).

## Änderung 13.12.2026: Controller-Steuerung (ungetestet in Studio)

- Fahren: RT Gas, LT Bremse/rückwärts (analog), linker Stick lenken, X Handbremse, Y Licht, RB/LB Gang +/-, Steuerkreuz hoch Getriebe, A aussteigen.
- Kamera: R3 umschalten, rechter Stick umsehen (Verfolgerkamera), Steuerkreuz runter Türkamera.
- Vorräte: Steuerkreuz links Essen, rechts Wasser.
- ProximityPrompts: Stauraum E/R/Q = X/Y/B, Rauswerfen = Y (vorher alle auf X).
- Fahrer-Hinweis zeigt Controller-Tasten, wenn ein Controller aktiv ist.

## Erster Studio-Test (11.12.2026, Solo, Claude per Studio-MCP)

Getestet wurde nur der Start, nicht der Testplan unten:
- Server startet ohne Fehler (`[TheLongRide] Server gestartet`), Welt, Wohnmobil,
  HUD (Geld, Benzin, Tempo, Strecke, Gebiet „Dunkelwald“) erscheinen.
- Wohnmobil steht nach dem Spawn ruhig auf der Straße (Fahrgestell 3 s lang bei
  y = 5,70, Geschwindigkeit 0). Spieler erscheint am Startplatz (−22, 4, 8).
- Behoben: Client-Fehler `DevCameraOcclusionMode` (darf der Client nicht setzen,
  steht jetzt in `default.project.json` bei `StarterPlayer`).
- Behoben: Mit den Resten der Studio-Vorlage (Baseplate, SpawnLocation) zerfiel
  das Wohnmobil beim Start und der Spieler erschien am Ursprung. `World.init`
  entfernt diese Teile jetzt.
- Blender-Modelle sind noch nicht importiert (`Blender-Modell: false`).
- **Nicht getestet:** Fahren, Einsteigen, Passagiere, Tanken, Türkamera, Mehrspieler.

## Änderung 12.12.2026: Neue Bäume und Parkplatz-Kante (ungetestet in Studio)

- 6 Baumarten neu in `tools/blender/build_trees.py`: Fichte und Tanne (Astetagen mit hängenden Nadelpolstern, dunkler Innenkegel gegen Durchsicht), Kiefer (kahler Stamm, Schirmkrone), Eiche (knorrige Äste, lockere Krone), Birke (Flecken, hängende Zweige), toter Baum (verzweigt, Rindenrisse). Namen gleich, `Regions.luau` unverändert.
- Parkplatz von Rastplatz und Werkstatt liegt jetzt etwas tiefer als die Straße und beginnt an der Fahrbahnkante: kein Überlappen/Flimmern mehr.
- `TREES_ONLY=Spruce,Fir` beim Blender-Aufruf baut nur diese Arten (schneller testen).

## Änderung 12.12.2026: Wohnmobil-Feinschliff und Stauraum (ungetestet in Studio)

- Außen: Alkoven so breit wie der Aufbau, Zierstreifen laufen über Motorhaube
  und Heck weiter, senkrechte Blechfugen und aufgeklebte Rostflecken entfernt.
- Innen: große Holzflächen jetzt ruhiges Laminat (Plastic statt streifigem
  Roblox-Holz), Schranktüren bleiben Holz.
- Kühlschrank entfernt, Küchen-Unterschrank läuft bis zur Trennwand.
- Schränke (Küche rechts, Unterschrank links) öffnen per E, Türen schwenken auf.
  Offen: R = Essen + Wasser einlagern, Q = herausnehmen.
  Inventar fasst je 5 Essen/Wasser (`Config.Needs.CarryMax`), Schränke je 12
  (`Config.Storage.CabinetMax`). Gekaufte Vorräte gehen bei vollem Inventar in den Schrank.
- Dachträger: zeigt Ersatzreifen (max. 4) und Reservekanister (max. 3) als Ladung.
  Gekaufte Kanister landen auf dem Dach, an der Leiter hinten: E halten = einfüllen.
  Hotbar zeigt Kanister-Anzahl.
- Neues Server-System `Storage.luau`. Blender-Vorschau geprüft, Spiel in Studio **nicht** getestet.

## Änderung 15.12.2026: Echte Figuren für Passagiere (Valentin/Claude)

- Studio-Test: Spiel startet, Passagiere stehen da, Farben stimmen (T-37 behoben). Nils' Blender-Modelle laden nicht (Besitzer-Problem, T-38).
- Passagiere nutzen jetzt KI-Figuren aus `ServerStorage.PassengerAvatars` (im Ort gespeichert). Fehlt eine, kommt die alte Klotzfigur.
- `<Id>_Anomalie` = wahre Gestalt, die die Türkamera bei Anomalien zeigt.
- Katalog-Version (`src/server/Builders/Avatars.luau`) vorhanden, aber ausgeschaltet.
- Fertig (KI): 16 von 25 Menschen (Stand 15.12. abends). Offen: Jonas, Matteo, Ines, Wendt, Dima, Lore, Rocco, Roth, Kai und alle Anomalien (T-38).
- Neu: Animationen für Figuren ohne Spieler (`NpcAnimate.luau`), Anomalien bewegen sich leicht falsch. Ungetestet.

## Was es gibt (geschrieben, größtenteils ungetestet)

- Projektstruktur mit je einem Server- und Client-Einstiegspunkt.
- Strecke: 6 km Landstraße durch sechs Regionen (Dunkelwald, Birkenhain,
  Herbstwald, Moor, Brandgebiet, Kiefernhöhen) mit eigenem Boden, eigenen
  Bäumen, Nebel und Farben. Neun Begegnungsorte, Straßensperre.
- Begehbares Wohnmobil mit Fahrerkabine, Beifahrersitz, Sitzecke, Küche,
  Schränken (ohne Kühlschrank), Schlafbereich, Fenstern, Tür und Stufen.
- Fahrsystem: Motor mit Drehmomentkurve, 4-Gang-Automatik, Rückwärtsgang,
  Bremsen, Handbremse (Q), Motorbremse, Ackermann-Lenkung, Stabilisator,
  Scheinwerfer schaltbar (L), Brems- und Rückfahrlicht, Gang/Drehzahl im HUD.
- Benzinverbrauch, Tankanzeige, Tanken gegen Geld an der Zapfsäule.
- Passagiere: 9 Figuren (4 gute, 2 zwielichtige, 3 böse) mit Dialog und Entscheidung.
  Gute helfen (Geld, Sprit, Heilen), zwielichtige stehlen Geld oder Sprit, böse greifen an.
  Figuren sehen unterschiedlich aus (Haut, Kleidung, Mützen, Rucksack).
- Türkamera über der Wohnmobil-Tür mit zwei Monitoren innen: Böse Wesen sehen dort
  anders aus als durchs Fenster (Arm fehlt, kein Kopf, leuchtende Augen …).
- Leute an festen Orten: Tankwarte, Mechaniker (verkauft Kanister), ein Geist.
- Neue Orte: 3 Tankstellen, 2 Werkstätten (eine verlassen, mit Telefonzelle),
  Zeltplatz mit Wohnwagen, Hochsitz, Stromleitung entlang der ganzen Straße.
- Tod, Zuschauen, gemeinsames Game Over und neue Runde.
- Feste Ego-Perspektive; nur am Steuer mit V umschaltbar auf eine Verfolgerkamera.
- Detailliertes Wohnmobil und 33 Wald-Objekte aus Blender (`assets/`): 25 Bäume
  in 10 Arten, Sträucher, Felsen, Baumstämme. Werden nach dem Import in Studio
  automatisch benutzt (Anleitung `docs/ASSETS.md`). Dazu vier Kulissen-Modelle
  (Pannenauto, Autowrack, Zapfsäule, Bushaltestelle). Laub mit hellen und
  dunklen Tönen und weicher Schattierung.
- Grundstimmung: Dämmerung, Nebel, Tag-Nacht-Wechsel.

## Was gerade entwickelt wird

- Phase 2 abschließen: Test und Feinabstimmung von Fahrzeug und Innenraum.

## Was noch fehlt

- Phase 3: Inventar und Vorräte, Essen/Trinken/Schlafen, Reifen- und
  Motorschäden, Reparaturen, Laden an der Tankstelle.
- Phase 4: Weitere Gebiete, Kreaturen, Ereignisse, Wetter, Sound.
- Hupe (Licht-Schalter und Fenster sind seit 12.12.2026 eingebaut, ungetestet).
- Sounds (Motor, Umgebung, Passagiere).
- Animationen für Passagiere (bisher Standard-Animationen).

## Entscheidungen

| Entscheidung | Begründung |
| --- | --- |
| Welt und Wohnmobil im Prototyp per Code (Greybox) | Versionierbar in Git, beide Entwickler können ändern, später durch Modelle ersetzbar |
| Fahrsystem läuft beim Fahrer (Network Owner) | Keine Verzögerung bei Gas und Lenkung; der Server misst Strecke und Benzin |
| Regionen als Datentabelle (`Regions.luau`) | Neue Gebiete ohne Code-Änderung, gleiche Daten für Server und Client |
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
   Lenkt D nach rechts? (Sonst `SteerSign = -1`.) Schaltet die Automatik hoch
   (Gang im HUD)? S im Stand halten = Rückwärtsgang, Q Handbremse, L Licht.
   V: Verfolgerkamera an/aus, rechte Maustaste dreht sie. Aussteigen → wieder Ego.
5. Während der Fahrt im Innenraum herumlaufen: Bleibt man drin?
6. Zur Bushaltestelle fahren, Fremden ansprechen, Mitnehmen testen.
7. Rastplatz: Tanken an der Zapfsäule.
7a. Weiterfahren bis ins Moor: Wechseln Nebel und Farben, erscheint der Regionsname?
7b. Türkamera: An einer Begegnung halten, Monitor neben der Tür ansehen. Steht der
    Fremde im Bild? Bewegt sich das Bild mit? Mehrere Runden spielen, bis ein böser
    Passagier kommt: Sieht er auf dem Monitor anders aus?
7c. Werkstatt (−1750): Kanister kaufen, Mechaniker ansprechen. Verlassene Werkstatt
    (−4250): Telefon abheben, auf den Geist zugehen.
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

## Optik-Update (11.12.2026)
- Bäume neu gebaut (dichtere Kronen), Vorschau assets/previews/trees_*.png.
- Atmosphere.luau: helleres Mondlicht, Bloom, Sternenhimmel. Nicht im Spiel getestet.
- 3D-Modelle wirken erst nach manuellem Import in Studio (docs/ASSETS.md).

## Phase 3 begonnen (11.12.2026)
- Neu: Systems/Needs.luau – Hunger, Durst, Energie pro Spieler (0–100). Leer = Schaden; Energie 0 = langsamer. Ausruhen auf Beifahrersitz.
- Gemeinsame Vorräte Essen/Wasser (Start je 3), Taste F essen / G trinken (nur nahe Wohnmobil).
- Tankstellen-Shop: 10 $ = 1 Essen + 1 Wasser.
- Nicht in Studio getestet.

## Wohnmobil-Optik + Motorschaden (11.12.2026)
- RV.fbx neu gebaut: Begrenzungsleuchten, Regenrinne, Sonnendächer über Fenstern, Blechfugen, Schmutzschlieren, Zusatzscheinwerfer am Alkoven. Vorschau in assets/previews/rv_*.png.
- Motorschaden: Wert „Engine“ (0–100) im GameState. Verschleiß pro Strecke, Unfall bei starkem Abbremsen durch Aufprall. Bei 0 springt der Motor nicht an.
- Reparatur in der Werkstatt: 30 $ = +60 %. HUD zeigt „Motor X %“.
- Nicht in Studio getestet. Modelle erst im Spiel, wenn ModelIds.luau gefüllt ist (tools/roblox/upload_assets.py) oder manuell importiert.

## Mehr Orte, Reifen, Innenraum (11.12.2026)
- Welt: 5 Tankstellen mit Shop (-1200, -2250, -2950, -3800, -4950; ab -3700 heruntergekommen), 4 Werkstätten (-850, -1750, -3550, -4250; ab -4000 verlassen).
- Reifen: zufällige Pannen beim Fahren, bei Unfällen 50 % Chance auf Platten. Platten = weniger Kraft, mehr Widerstand, Wagen zieht zur Seite.
- Ersatzreifen: Start 1, in Werkstätten 35 $. Wechseln hinten am Wohnmobil (3 s halten, nur im Stand). HUD zeigt Platten und Ersatz.
- Innenraum (RV.fbx): Holzverkleidung, Bilder, Uhr, Flaschen, Jacke, Rucksack, Erste-Hilfe-Kasten, Teppich, Schuhe, Nachttischlampe, Kram am Armaturenbrett. Deckenlicht im Spiel heller.
- Nicht in Studio getestet.

## Schaltung + Kameras (11.12.2026)
- Getriebe: M wechselt Automatik/Manuell. Manuell: Shift/E/R1 hoch, Strg/R/L1 runter; im Stand aus 1. Gang runter = Rückwärts. HUD zeigt [A]/[M].
- Kamera: V am Steuer = Verfolgerkamera, V zu Fuß = Schulterkamera (Third Person), sonst Ego.
- Türkamera: C (in Monitor-Nähe, also im Wohnmobil) = Vollbild. Monster sehen auf der Kamera anders aus als durchs Fenster (bestehende CameraTells).
- Nicht in Studio getestet.

## Mechaniker + Shift-Lock (11.12.2026)
- Mechaniker-Passagier repariert beim Aussteigen zusätzlich den Motor um bis zu 40 %.
- Shift-Lock abgeschaltet (EnableMouseLockOption false), damit Shift fürs Hochschalten frei ist.
- Nicht in Studio getestet.

## Mehr Bäume + Biome (11.12.2026)
- Baumanzahl je Region ×1,7 (Regions.luau count).
- Neu: Bodendecker je Biom (World.buildCover): Gras, Farn, Blumen (Birkenwald, Höhen), Pilze (Dunkelwald, Herbst), Laub (Herbst), Schilf (Moor), Asche (Brandgebiet), Steine. Ohne Kollision/Schatten.
- Neu: Hügel am Horizont (World.buildHills), Farbe je Region.
- Nicht in Studio getestet; Performance (ca. 4000 Zusatzteile) prüfen.

## Straßenrand, Flackern, Kletterhilfe (11.12.2026)
- Straßenrand je Region (World.buildRoadside): Graben, Holzzäune, Leitplanken, Felsgruppen, Kilometersteine alle 250 Studs.
- Flackern: Linien schweben jetzt sauber über dem Asphalt (vorher bündig = Z-Fighting), Straße in 500er-Stücken statt 2000, Schotter überlappt nicht mehr.
- Fahren: Federweg 1,2 -> 1,8, etwas mehr Zugkraft; Kletterhilfe hebt die Front an, wenn der Wagen mit Gas festhängt (Config.Vehicle.ClimbLiftG/ClimbPushG).
- Nicht in Studio getestet.

## Großes Update: längere Strecke, See, Geisterdorf, Belagerung, Regen (11.12.2026)
- Strecke von 6,0 auf 8,8 km verlängert. Zwei neue Regionen: „Schwarzer See“ (-6100 bis -7400) und „Alt-Hollen“ (-7400 bis -8900).
- See links der Straße (-6900): Wasser, Schilfufer, Steg mit Ruderboot, Bootshaus, Laterne.
- Geisterdorf Alt-Hollen (-8300): Häuserreihen beidseits (teils eingestürzt, manche Fenster leuchten), Gehwege, Laternen, Kirche mit rotem Licht im Turm, Friedhof, Ortsschild.
- Neu: 6. Tankstelle (-6700, „letzte vor der Sperre“), 5. Werkstatt (-7700, verlassen), 2 neue Passagier-Haltepunkte (-6350, -8050).
- Neu: Systems/Siege.luau – nachts (20:30–5:00) kommen Wesen, wenn das Wohnmobil > 25 s abseits von Tankstellen/Werkstätten steht. Erst hämmern sie an die Tür, nach 9 s brechen sie ein (Schaden innen), draußen greifen sie sofort an. Losfahren (> 10 Studs/s) vertreibt sie, Scheinwerfer bremsen die vorderen. Werte in Config.Siege.
- Neu: Wetter – Server würfelt alle 2–4 min Regen (Lighting.Rain 0/0,5/1), Client-Controller Weather zeigt Tropfen, Nebelschwaden, Blitze bei Starkregen.
- Nicht in Studio getestet.

## Flüsse, Regen-Fahrphysik, Straßendetails (11.12.2026)
- Graben entfernt.
- 4 Bäche quer unter der Straße (-1450, -3100, -4450, -5750): Rinne im Boden, Böschungen, knietiefes Wasser zum Durchwaten, Steine und Schilf, Brücke (Blender: assets/Props/Bridge.fbx, sonst Ersatz aus Teilen), Schild „Bach“.
- Unsichtbare Grenze bei x = ±170: Gelände begehbar, aber nicht beliebig weit.
- Regen: Straße wird langsam nass (ca. 20 s), dann weniger Reifenhaftung, längere Bremswege, Räder drehen leichter durch, Lenkung träger (Config.Vehicle.RainGripLoss 0,4).
- Straße: Reifenspuren in beiden Spuren, Flickstellen, Risse, Schlaglöcher, ausgebrochene Kanten – alles auf eigenen Höhenstufen (kein Flackern).
- Nicht in Studio getestet.

## Endlose Strecke, Verfolger, Spielende (11.12.2026)
- Straße hat kein Ende mehr: feste Welt bis -8900, danach Chunks à 1200 Studs (3000 Studs voraus gebaut, hinter allen Spielern + Wohnmobil abgebaut). Inhalt je Chunk fest aus seiner Nummer: Tankstelle / Werkstatt / Lager / Hochsitz im Wechsel, meist Passagier-Haltepunkt, oft Bach mit Brücke, alle 6 Chunks See oder Geisterdorf. Region wechselt alle 2 Chunks (Shared/Regions.luau: chunkAt, forChunk).
- Straßensperre entfernt. Systeme hängen sich per `World.watch` an neue Zapfsäulen, Shops, Werkstätten, Telefone, NPC- und Passagierpunkte.
- Verfolger (Systems/Pursuers.luau): ab 90 s schwarze Autos hinter dem Wohnmobil, max. 3, langsamer (52 statt 85), fallen nie mehr als 1400 Studs zurück, schießen ab 160 Studs (Motor -2 %, Spieler draußen -18). Zu nah (22 Studs) = Spielende „Eingeholt“. HUD zeigt „VERFOLGER x m“.
- Falscher Passagier = Spielende: greift ein Gefährlicher an und wird nicht binnen 6 s rausgeworfen, ist die Runde vorbei. Gefährliche verraten sich jetzt immer auf der Türkamera (fair).
- Game-Over-Bildschirm zeigt den Grund.
- Nicht in Studio getestet.

## Endlose Route mit Sinn (11.12.2026)
- Hinter der festen Welt folgt eine Reiseroute aus Etappen: je Landschaft 4–8 Chunks (4800–9600 Studs ≈ 1,3–2,7 km). Nächste Landschaft nur als plausibler Nachbar (Regions.NEIGHBORS, z. B. Moor → See/Geisterdorf, Wald → Brandgebiet), nie direkt zurück.
- Erster Chunk jeder Etappe = Übergang (Bäume der alten Gegend gemischt, Bodenfarbe halb). Ortsschild am Etappenbeginn.
- Jeder Chunk etwas anders: Dichte ±25 %, Baummix variiert, in Wäldern ab und zu Lichtungen.
- Orte passen zur Gegend: See nur am See, Dorf nur im Geisterdorf, Bäche häufig im Moor/am See, selten im Brandgebiet; Hochsitze im Hochland, Lager im Wald; Tankstellen in armen Gegenden heruntergekommen, Werkstätten dort öfter verlassen; Wracks/Pannen statt Bushaltestellen im Brandgebiet.
- Versorgung im festen Takt: Tankstelle alle 3 Chunks, Werkstatt alle 5.
- Nicht in Studio getestet.

## Grafik: neue Blender-Modelle + Wolken (11.12.2026)
- Neue Blender-Props (assets/Props, Vorschau assets/previews/props_town.png, props_cars2.png): Pursuer (schwarzer Verfolger mit Rammbügel), House_A/B, House_Ruin, Church, Boat. Eingebunden per placeProp mit Ersatz aus Teilen (Dorf, Kirche, Boot am See, Verfolger).
- Sichtbar erst nach Upload (tools/roblox/upload_assets.py, dann ModelIds.luau + assets/asset_ids.json pushen).
- Sofort sichtbar: Wolkendecke (bei Regen dichter und dunkler), leichte Tiefenunschärfe in der Ferne.
- Nicht in Studio getestet.

## Häuser neu, 3D-Gras, helleres Wohnmobil (11.12.2026)
- Häuser in Blender neu: House_A Fachwerk mit Ziegeldach, House_B Holzhaus mit Veranda, House_Ruin (halbes Dach, Bretter vor Fenstern, Schutt). Echte Giebel (neues prism() in rbxlib), Fensterläden, Dachrinnen, Kamin. Neue Farben Roof_Tile, Wood_Siding, Shutter, Trim_White (auch in AssetLook). Sichtbar erst nach Upload.
- 3D-Gras: Terrain-Gras mit Roblox-Dekoration in Regionen mit Grasboden (Darkwood, Birches, Autumn, Lakeside), Streifen neben der Straße bis 300 Studs, Orte (keepClear) ausgespart. Wird mit den Chunks gebaut und wieder entfernt. Roblox zeichnet Dekogras instanziert mit LOD, sollte kaum FPS kosten.
- Wohnmobil innen heller: Deckenlichter stärker und weiter, zusätzlich SurfaceLight nach unten, nur ein Licht mit Schatten; Ambient etwas heller.
- Nicht in Studio getestet (FPS, Gras unter Brücken/Flussufern, Gras durch Böden).

## Natürlichere Bäume (11.12.2026)
- Jeder Baum bekommt Neigung (±4°), eigene Farbtönung (heller/dunkler, wärmer/kühler), Größe 0.7–1.4, dazu Büsche daneben (45 %). Waldrand unregelmäßig: Abstand zur Straße schwankt per Rauschen (26–86 Studs) statt gleichmäßiger Wand.
- Fichte in Blender detaillierter (15 Etagen, 10 Zweigspitzen).
- Noch offen: Straße ist komplett gerade (Kurven/Hügel = großer Umbau von Chunks, Fahrzeug, Verfolger), echte Schatten-Prüfung in Studio.

## Blender-Gras und mehr Baumarten (11.12.2026)
- Neu in build_trees.py: Grass_A–D (Halmbüschel, 1 Material = 1 Mesh), Fern_A–C, Flowers_A–C (weiß/gelb/lila), Stump_A/B, Beech_A–C (Buche), Larch_A/B (Lärche), Cypress_A–C, Sapling_A–C (Jungbaum). Neue Farben in rbxlib + AssetLook; Gras/Farn/Blumen ohne Kollision und Schatten.
- World: Bodendecker Grass/Fern/Flower nehmen diese Modelle, sobald importiert (sonst die alten Teile). Regions: neue Arten je Biom gemischt (z. B. Buche/Lärche im Herbstwald, Zypresse im Dunkelwald, Stümpfe überall außer Hochland).
- Sichtbar erst nach upload_assets.py. Nicht in Studio getestet (FPS mit vielen Gras-Meshes prüfen; Anzahl steht in Regions.cover).

## Gras fast dauerhaft (11.12.2026)
- Terrain-Gras (3D-Dekoration) jetzt in allen Landschaften außer Brandgebiet (Hochland, Moor, Geisterstadt mit eingeschlossen), nicht mehr nur in Grasregionen.
- Gras-Büschel (Blender) in jeder Landschaft, Mengen verdoppelt bis verdreifacht (Regions.cover); Lichtungen reduzieren Gras kaum noch (mind. 90 %). Brandgebiet hat wenig Gras.
- Ungetestet; bei FPS-Problemen Regions.cover.Grass senken.

## Teiche und Landmarken (11.12.2026)
- Neu in World.luau: buildPond (Teich mit Schlamm, Schilf, Steinen, Seerosen, manchmal Steg) und buildLandmark (Windmühle, Brunnen, Heuhaufen, Vogelscheuche, Steinkreis). Pro Chunk: Teich 30 % (Seeland/Moor 60 %, Brandgebiet 5 %) wenn kein Fluss, Landmarke 45 %. Flüsse und See unverändert.
- Ungetestet, Luau-Syntax ungeprüft; Teichkante/Gras-Terrain in Studio prüfen.

## Brücken (11.12.2026)
- Blender: Bridge (Beton), Bridge_Stone (flacher Steinbogen), Bridge_Wood (Holz auf Jochen). World.buildRiver wählt je Landschaft (Birken/Herbst/Hochland = Stein, Dunkelwald/Seeland/Moor = Holz, sonst Beton), sonst Teile-Ersatz. Sichtbar erst nach upload_assets.py.
- Kurven/Hügel: NICHT gebaut. Erst Studio mit Rojo verbinden, damit man testen kann (großer Umbau: Straße als Segmente mit x-Versatz roadX(z), alle Orte mitschieben, Verfolger-Spur anpassen).

## Brücken detailliert (11.12.2026)
- Blender: 5 Brücken mit Pigmentvarianten (Stone_1–4, Brick_1–4, Plank_1–5, Stahl grün/blau/rot, Seil, Lampenglas, Mörtel, Flechten): Bridge (Beton, Markierung, Graffiti, Lampen), Bridge_Stone (Einzelblöcke, Schlussstein), Bridge_Brick (Backstein, Zuganker), Bridge_Wood (Bohlen in 5 Tönen, Seilgeländer, Laternen), Bridge_Truss (Stahlfachwerk, Nieten, Gitterrost). Neue Materialien in rbxlib.COLORS + AssetLook.
- World.buildRiver wählt je Landschaft zufällig aus 2–3 Typen. Nach upload_assets.py sichtbar; ungetestet.

## Straßen-Details (11.12.2026)
- buildRoadWear: je Chunk eigene Zufallsfolge (vorher überall gleiches Muster). Neu: Teerfugen quer, Asphaltfelder in anderen Grautönen, Rand-Schmutz/Sand, Kies, Risse mit Verzweigungen, Flicken mit Kante, Schlaglöcher mit Rand, Bremsspuren, Ölflecken, Kanaldeckel, Abflussgitter, Laub/Zweige, Pfützen, Leitnägel (Neon) in der Mittellinie.
- Ungetestet; ca. 600–900 Teile pro Chunk (Hänger beim Chunk-Bau und FPS prüfen, ggf. Abstände erhöhen).

## Mehr Umgebung (11.12.2026)
- Blender-Props: Barn (Scheune), Silo, WaterTower, Billboard, Tractor, Bale (Rundballen), Fence (Weidezaun), Mailbox. Neue Farben Barn_Red/Barn_RedDark/Roof_Metal.
- World.buildRoadsideProps: je Chunk alle 110–260 Studs ein Objekt je Landschaft (Tabelle ROADSIDE_BY_REGION), Zäune als Reihe, Ballen als Gruppe. Ersatzteile für Scheune/Silo/Wasserturm/Werbetafel, falls Modell fehlt; Zaun/Briefkasten/Ballen/Traktor nur mit Modell. Sichtbar nach upload_assets.py; ungetestet.

## Horror-Natur (11.12.2026)
- Blender: Gnarled (verdrehte bleiche Bäume mit Flechten), Swamp (tote Sumpfbäume auf Stelzwurzeln), Corn (Mais), Wheat (Weizen), Bones (Knochen), Scarecrow (Vogelscheuche).
- Regions: Felder (Raster 5x5 Pflanzen, 40% mit Vogelscheuche) in Birches/Autumn/Lakeside/Ghosttown; Gnarled/Bones in Darkwood, Moor, Burnt, Ghosttown. Teiche häufiger (50%, Moor/Lakeside 85%).
- Ersatzteile ohne Modell vorhanden. Ungetestet, Blender-Modelle sichtbar erst nach upload_assets.py.

## Bauernhöfe (11.12.2026)
- World.buildFarm: Hof mit Zufahrt, Scheune, Silo, Haus (50% Ruine), Traktor, Ballen, ggf. Wasserturm, Briefkasten, Hoflampe, Gnarled-Baum; 3 Felder (Mais/Weizen/Rüben/verdorrt) mit Furchen, Pflanzen, Vogelscheuche, Knochen, Zaun. Ersatzteile für Scheune/Silo/Vogelscheuche.
- Kommt pro Chunk bei z = top-720, Chance je Region (Birches 70%, Autumn 75%, Lakeside 60%, Ghosttown 45%, Highlands 30%, Darkwood 20%, Moor 15%); ersetzt dann den Teich. Ungetestet, Syntax ungeprüft.

## Wohnmobil-Innenraum besser (11.12.2026)
- RV.fbx: Wohnzimmerteppich (3 Lagen), Fußmatte, Regale mit Büchern/Gläsern an der Trennwand, Pflanzen (Tisch, Küche, Bett, hängend), Hängelampe über dem Tisch, Lichterkette, Dachluke mit Gitter, Dunstabzug + Gewürzregal, Kühlbox + Thermoskanne zwischen Fahrersitzen, Teddy auf dem Bett (ein Auge fehlt), Kinderzeichnung.
- Horror-Spuren: Handabdruck an der Trennwand, Kratzer am Kopfteil.
- Im Spiel: 3 warme Zusatzlichter (Hängelampe, Nachttisch, Lichterkette) in RVBuilder. Neue Farben Plant_Green, Rug_Red/Cream, Book_Red/Green.
- Ungetestet; Modell im Spiel erst nach upload_assets.py. Dreiecke gesamt 37.7k, jedes Mesh < 20k.

## Lebens-Anzeige (11.12.2026)
- Neu: src/client/Controllers/NeedsHud.luau, Panel unten links (226x182): Leben, Hunger, Durst, Müdigkeit (Energy), Geld.
- Alles aus UI-Formen (Herz, Apfel, Tropfen, Muenze), laeuft ohne Bild-Upload.
- Animation: weiche Balken, Schleppbalken bei Schaden, Aufblitzen+Zittern, Puls unter 25 %, Geld zaehlt hoch, "+10 $"-Popup, drehende Muenze.
- Hud.luau: Geld- und Hunger/Durst-Textzeilen entfernt, Panel kleiner.
- Ungetestet in Studio. Blender-Icons nicht gebaut (Upload noetig).

## Beduerfnisse toedlich (11.12.2026)
- Hunger, Durst oder Muedigkeit = 0: Spieler stirbt, Run endet fuer alle (GameState.requestGameOver). Geld ausgenommen.
- Needs.luau: alter Hungerschaden entfernt. Ungetestet.

## Stand 2026-12-12: Leistung und Kollision

- Blender-Modelle laden (Upload per GitHub Action unter dem Spielbesitzer).
- Startfehler in Vehicle/GameOver behoben.
- Leistung: Teile 43283 -> 29875, Schattenwerfer 30089 -> 2752, Schattenlichter 31 -> 3, Strecke 1800/600 statt 3000/900 (in Studio gezaehlt, FPS nicht gemessen).
- Unsichtbare Sperren an Front und Heck des Wohnmobils. Nicht zu Fuss getestet.

- 2026-12-12, zweite Runde ohne Aenderung am Aussehen: CanTouch aus bei festen Teilen, Kleinteile ohne Kollision/Abfrage, Pflanzen neuer Abschnitte ueber mehrere Frames eingehaengt. Spielstart ohne Skriptfehler (30 s), FPS nicht gemessen, Nachladen beim Fahren nicht getestet.

- 2026-12-12: Durchlaufen behoben (man kam unter dem Boden durch): unsichtbare Schuerze, Wohnmobil-Modell Persistent. Lauftest von 6 Seiten im Studio bestanden. Fahren mit Schuerze nicht getestet. Studio auf starke Grafikkarte gestellt, FPS danach noch nicht gemessen.

- 2026-12-12: Lenken direkter, Start 15 Uhr, Pflanzen bis an den Strassenrand, Innenlicht/Bloom schwaecher, Scheinwerfer ohne Schatten. Spielstart ohne Fehler; Aussehen und Fahrgefuehl nicht vom Nutzer geprueft. "Auto verschwindet beim Start": nicht nachgestellt, Modell ist jetzt Persistent.

- 2026-12-12: Lenkung nur bei A/D mit Geradeauslauf, Unfall-Trudeln begrenzt, Fahrbahnschichten getrennt, Gras am Start, neue Hotbar. Studio: Spielstart ohne Fehler, Hotbar und Gras geprueft; Lenken, Flackern, Unfall nicht gefahren.
- Offen: Kamerabild am Armaturenbrett teilweise verdeckt (Vollbild mit C).

- 2026-12-12: Fahren neu (direktes Fahrmodell ohne Seitwaertsziehen, Handbremse driftet), Hotbar mit Symbolen und bei Dialog ausgeblendet, Felgen ergaenzt. Studio: Geradeausfahrt stabil geprueft; A/D, Handbremse, Fahrgefuehl und Aussehen der Felgen nicht geprueft.

- 2026-12-12: Verfolgerwagen mit 3 Schuetzen (Blender), Start weit hinten, etwas langsamer, Dauerfeuer aus der Naehe zerschiesst das Wohnmobil bis zum Spielende. Studio-Servertest (Wohnmobil stehend): erscheint, holt auf, Teile verschwinden, Spielende. Waehrend der Fahrt und Optik im Spiel nicht geprueft.

- 2026-12-12: Schutz gegen Physik-Ausreisser (Wohnmobil wurde weggeschleudert, Motor sofort 0 %). Studio: erzwungenes Schleudern abgefangen; Ursache beim Spieler nicht nachgestellt.

- 2026-12-12: Neues Fahrmodell (starrer Wagen ohne Federn/Gelenke, Tempo/Lenkung direkt, max. 55, Verfolger 42). Studio: Gas, Geradeaus, Bremse, Rueckwaerts getestet; Lenken A/D und Wegfliegen beim Spieler noch nicht geprueft. Raeder drehen sich nicht sichtbar.

- 2026-12-12: Halt-Szene an Bushaltestellen (Kamera in Spielwelt, Fenster faehrt runter), Leute nur noch an Bushaltestellen, Tuerkamera zeigt Person nah, Verfolger langsamer (33) und weiter weg. UNGETESTET.

## Passagiere und Anomalien neu (12.12.2026, Branch `claude/anomalien`, Valentin/Claude)
Aufteilung: Nils macht Wohnmobil, Strecke, Bäume und Map. Valentin macht Passagiere und Anomalien.
- **25 Figuren** (`shared/PassengerTypes.luau`), jede als Mensch **und** als Anomalie, die gleich aussieht und gleich heißt. Festes Aussehen je Figur (Haut, Kleidung, Mütze, Haare, Brille, Schal, Bart, Größe).
- **Merkmale** (`server/Anomalies/Tells.luau`): 3 sichere Beweise (Türkamera, kein Schatten, kennt eure Namen), 10 weiche Zeichen (u. a. Kopfzucken, leuchtende Augen, kein Atem, starrt, Fliegen, falsche Uhrzeit, Echo, falscher Name, Lampen flackern, kommt wieder), 5 harmlose Eigenarten als falsche Fährte.
- **Kamera**: 7 neue Kamera-Merkmale (schwarze Augen, Bluttränen, gesichtslos, umgedreht, langer Hals, Störsignal, zuckender Kopf).
- **Gestalten** (`server/Anomalies/Gestalten.luau`): Doppelgänger, Zehrer, Schläfer, Klette, Irrlicht, Saboteur, Blutsauger, Flüsterer. Stufen Ruhig → Unruhe → Wirkung → Ausbruch.
- Anomalie-Chance 30 %, nachts 48 % (`Config.Anomaly`). Neuer Perk „Essen“.
- **Handbuch** (Taste H, `client/Controllers/Handbook.luau`) erklärt die Regeln.
- Game Over zeigt Anomalie-Statistik; Grund z. B. „Anomalie mitgenommen: Mara war ein Doppelgaenger.“
- `Vehicle.setHeadlights(on)` neu (für das Irrlicht). Fehler in `GameOver.luau` behoben (T-36).
- **Nicht in Studio getestet.** Nur Klammern/`end`-Paare per Skript geprüft. Testliste: BUGS_AND_TASKS T-35.
- 13.12.2026: Branch `claude/anomalien` auf Nils' neuesten Stand gebracht (Halt-Szene am Fenster, Stauraum, Hotbar). Anomalien passen dazu: Zehrer nimmt erst aus den Schraenken (StoredFood/StoredWater), Perk "Essen" nutzt `Storage.addSupply`, am Fenster (AtWindow) drehen sich Figuren nicht mehr, zucken aber weiter. "Kein Schatten" wird nur tagsueber gewuerfelt, weil Scheinwerfer und Lampen keine Schatten werfen. Weiter ungetestet.

## Innenlicht-Schalter und Fenster (12.12.2026, Freebuff)

- `RVBuilder`: neue Felder `windows`, `interiorLights`, `interiorPanels`, `lightSwitch`.
- Lichtschalter an der Wand neben der Tuer (`LightSwitch`, Platte und Lampe bleiben auch
  mit Blender-Modell sichtbar). Prompt „Licht aus“/„Licht an“ schaltet Deckenlampen und
  die drei warmen Lampen; die Lampe am Schalter zeigt den Zustand.
- Fenster: jede der 6 Seitenscheiben einzeln per Prompt (E) auf und zu. Die Scheibe
  faehrt in 0,4 s in die Wand. Dafuer haengen die Scheiben an einem `Weld` statt an
  `WeldConstraint`, damit der Server die Lage aendern kann. Das Blender-Glas wird in
  `attachVisual` an die Greybox-Scheibe gehaengt und faehrt mit.
- Nur der Server schaltet Licht und Fenster (Attribute `InteriorLights`, `Open`).
- **Kein Spiel-Effekt** bei offenem Fenster (Regen, Kampf, Tuerkamera unveraendert).
- **Ungetestet in Studio.** Pruefen: ruckelt die Scheibe beim Fahren (Netzwerkbesitzer
  ist der Fahrer)? Sitzt der Prompt neben der Tuer und nicht in der Tuer? Faehrt das
  Blender-Glas mit? Ist der Lichtschalter mit Blender-Modell zu sehen?
- Luau-Syntax mit `luau-compile` geprueft (alle Dateien ohne Fehler). Keine Pruefung in
  Roblox Studio, keine Typpruefung mit Roblox-Typen.

- 15.12.2026: Tuerkamera ueberarbeitet (echte Umgebung, Himmel, naeher am Gesicht, schaerfer, mehr Stoerungen). Siehe BUGS_AND_TASKS T-38. UNGETESTET in Studio.

## Stimmen (16.12.2026)

- Alle 25 Figuren sprechen per Roblox Text-to-Speech (kostenlos, kein Upload): `src/shared/Voices.luau` (Stimme, Tonhöhe, Tempo, Sätze DE/EN), `src/client/Controllers/Voice.luau` (räumlich aus dem Kopf), Remote `Voice`.
- Sätze beim Mitnehmen und Stehenlassen pro Figur, Mensch und Anomalie, Deutsch und Englisch.
- Anomalien: vor der Entscheidung kaum hörbar anders ("subtle"), beim Stehenlassen und ab Unruhe-Stufe "creepy" (tiefer, Verzerrung, Hall, zweite tiefe Stimme).
- Getestet in Studio (Play): Rocco (normal) und Kowalski als Anomalie (creepy, 2 Stimmen) wurden erzeugt und abgespielt. Mitnehmen-Satz und Begrüßung noch nicht im Spiel getestet.
- Begrüßung und Fahrtsätze werden nur auf Deutsch gesprochen, bis die Spieltexte übersetzt sind.

## Strecke verdoppelt, mehr freie Landschaft (19.12.2026)
- Feste Strecke von 8,9 auf 17,8 km (z 200 bis -17800). Regionen doppelt so lang; `count`/`cover`/`puddles`/`smoke` ×1,6 (`Regions.COUNT_SCALE`), Chunks rechnen das zurück. `RoadShape.FIXED_END` = `Regions.ENDLESS_START` = -17800.
- Bushaltestellen -1100, -4700, -8600, -12000, -15300 (Abstand 3300–3900). Tankstellen -3500, -9300, -17400; Werkstätten -7200, -14100; Camp -5400; Hochsitz -10700; Flüsse -2700, -5800, -9900, -12500, -15700; See -13200; Dorf -16600. „Heruntergekommen“ ab -7400, „verlassen“ ab -8000 (`World.SHABBY_Z`, `World.ABANDONED_Z`).
- Dazwischen Höfe, Teiche, Landmarken (`World.FILLERS`) und seltenere Straßenrand-Props (Abstand 200–420 statt 110–260).
- Endlos: Tankstelle alle 5 Chunks, Werkstatt alle 7, Haltestelle nur jeder 3. Chunk, Camp/Hochsitz seltener.
- Bodenteile werden auf höchstens 1500 Studs geteilt (Limit 2048).
- Prüfung: `python tools/check_layout.py` (Lückenlosigkeit, Abstände, Tankreichweite), alle `src/*.luau` kompilieren, `rojo build` läuft.
- NICHT in Studio getestet (Optik, FPS, Ladezeit, Kurven/Hügel auf der neuen Länge ungeprüft). Neue Blender-Landmarken noch offen.
- Straßenbreite 28 → 38 Studs (`World.ROAD_WIDTH`); Orte mit festen x-Werten (Camp, Hochsitz) nicht in Studio geprüft.
- Wald: Hain/Normal/Lichtung per Rauschen (Flecken ~400 Studs), Waldrand an Straßenbreite gekoppelt; Fluss-Ufer 170 statt 70 Steine/Schilf; Blender-Brücken quer auf 38 Studs gedehnt (ungeprüft).
- Neu: Schilf mit Rohrkolben (`Reed_A..C`, Blender `build_trees.py`, Material `Wheat_Cattail`) an Flussufern; erscheint erst nach Upload-Action (IDs). Ohne IDs bleiben die alten Schilf-Teile.
- Fix: Orte (Tankstelle, Werkstatt, Camp, Hochsitz, Dorf, Haltestellen) hatten feste x-Werte für 28 Studs Fahrbahn und standen auf der 38er Straße; `outward()` schiebt sie um 5 Studs nach außen. Lokal in Studio (Datei aus `rojo build`) getestet: Welt und Endlos-Chunks bauen ohne Warnung. Keine Bildprüfung möglich (Screenshot-Timeout).
- Neu: Grafik-Einstellungen (`Settings.luau`, Knopf "GFX" rechts am Rand oder Taste O): Hoch / Mittel / Niedrig. Niedrig schaltet Schatten (global, Teile, Lichter), Bloom/SunRays/DepthOfField und Partikel herunter und setzt die Roblox-Qualitätsstufe. Touch-Geräte ohne Tastatur starten auf Niedrig. Getestet in Studio: Knopf und Menü werden gebaut, Hoch ist Standard am PC; das Umschalten per Klick und die Wirkung auf Teile konnte ich nicht testen (kein Klick möglich). Wird nicht gespeichert.
- Niedrig/Mittel blenden zusätzlich ferne Kleinteile (Gras, Getreide, Beeren, Moos, Farn, Blumen) aus (Mittel ab 260, Niedrig ab 130 Studs Abstand in z). Test mit erzwungenem Niedrig in Studio: 15245 von 15399 Kleinteilen ausgeblendet, 0 Teile mit Schatten. Hoch bleibt unverändert.
- DoorCam (Monitor-Kamera) rendert bei Mittel/Niedrig seltener (Faktor 1,5 / 2) und holt weniger Umgebung (75 % / 50 % Reichweite). Getestet: Start ohne Fehler, GfxLevel=1 am PC; Wirkung auf Bildrate nicht gemessen. In Studio erscheint "Insufficient permissions to set SavedQualityLevel" (abgefangen, im echten Spiel nicht geprüft).
- DoorCam zeichnet Monitore nur noch, wenn sie im Blickfeld liegen (Winkel ca. 75 Grad, nah dran immer). Nur kompiliert, nicht in Studio gelaufen.
- Neu: Routenleiste oben in der Mitte (`RouteBar.luau`): Fortschritt auf der festen Strecke mit Tankstellen, Werkstätten, Haltestellen, Flüssen, Camp, Hochsitz, See, Dorf plus "Nächstes: ... in x km". Server setzt Workspace-Attribute `RouteMarks`/`RouteEnd` in `World.init`. Getestet in Studio (Play): Attribute kommen am Client an, 6 Icons gebaut, keine neuen Konsolenfehler. Position des Markers beim Fahren und Aussehen nicht gesehen (kein Screenshot).
