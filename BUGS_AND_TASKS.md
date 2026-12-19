# Fehler und Aufgaben

Format: ID · Titel · Priorität (hoch/mittel/niedrig) · Status · zuständig

## Offene Risiken (noch nicht getestet, bitte zuerst prüfen)

### T-39 · Wohnmobil-Innenraum neu gebaut (15.12.2026) · hoch · offen (in Studio ungetestet) · Claude

`tools/blender/rv_interior.py` (neu, wird von `build_rv.py` aufgerufen) ersetzt `interior()` und `interior_extra()`.
- **Gegen Flackern:** keine fast-gleichen Ebenen mehr. Bodenbrett-Rillen, Teppichlagen, Wandpaneele, Bilder,
  Schilder, Zeiger und Fliesen haben echte Dicke (>= 0.04) und stecken im Untergrund. Teppiche liegen
  >= 0.04 uebereinander. Die alten 0.01-0.04 dicken Lagen sind weg.
- **Neu/besser:** Dielenboden mit Fugen, Teppiche mit Fransen, Wandpaneele mit Leisten, Fensterrahmen + Fensterbaenke,
  Vorhaenge mit Stange und Ringen, Deckenbalken, Armaturenbrett mit Instrumenten/Lenkrad/Spiegel/Sonnenblenden,
  Sitze mit Kopfstuetze, Armlehnen, Gurt; Sitzecke (Sitzbank-Position korrigiert: Baenke ragten in die Fahrersitze),
  Tisch mit Einlage, Kueche mit Spuelbecken, Wasserhahn, Herd mit Rosten, Fliesen, Dunstabzug, Kuehlschrank,
  Schraenke mit Fuellungstueren, Bett mit Bettkasten, Kopfteil, Wandlampen, Nachttisch, Feuerloescher, Rauchmelder.
- **Namen unveraendert:** `CabDoor_<R|L><n>`, `CabHandle_<R|L><n>`, `Light_Amber*`, `Light_Ceiling`, `Glass`.
  Neues Material `Brass` (in `rbxlib.py` und `AssetLook.luau`).
- **Geprueft:** Blender-Build laeuft, 87.6k Dreiecke gesamt, jede Gruppe < 20000 (Wood ca. 10k). Vorschaubilder in `assets/previews/rv_interior_*.png`.
- **NICHT geprueft:** Flackern in Studio (Blender-Vorschau zeigt kein Z-Fighting), FPS, ob Schranktueren/Fenster/Licht-Schalter weiter
  funktionieren, ob die Kueche (z -1..7.8) noch zu den Spielerwegen passt. Nach Upload bitte in Studio durchlaufen.

### T-40 · Neue realistische Bäume (15.12.2026) · hoch · offen (in Studio ungetestet) · Claude

`tools/blender/trees_real.py` (neu, von `build_trees.py` eingebunden) ersetzt Eiche, Buche, Ahorn, Birke, Fichte, Tanne, Kiefer (19 Modelle, gleiche Namen).
- Stämme mit Längsrillen, Wurzelanlauf, Borkenplatten und Moos; echte Verzweigung; einzelne Blätter/Nadelfedern statt Kugeln, nach Licht getönt (oben hell, innen dunkel, vereinzelt welk).
- Je Material-Gruppe max. 16.3k Dreiecke (Grenze 20k); gesamt je Baum 10-29k (Eiche am schwersten, vorher 35k). Alte Dreiecks-Werte: Fichte 17k, Birke 26-32k.
- **Nicht geprüft:** Aussehen/FPS im Wald in Studio, ob 74 Modelle + dichte Wälder noch flüssig laufen. Bei Ruckeln: Eiche/Tanne zuerst abspecken (weniger `tuft`/`twigs` in `trees_real.py`).
- Andere Bäume (Tot, Verbrannt, Weide, Pappel, Gnarled...) sind unverändert.
- Hinweis an Nils: `build_trees.py` hat nur 2 Zeilen Änderung (Import + Ersetzen der Funktionen); sonst unberührt.

### T-36 · Neue Bäume in Studio prüfen · mittel · offen · Claude

Neue Fichte/Tanne/Kiefer/Eiche/Birke/Tot-Modelle: nach Upload Dreiecke, Optik im Nebel und FPS im Wald prüfen. Parkplatz-Kante an der Straße prüfen.

### T-35 · Schranktüren und Dachladung · mittel · offen · Claude
- **Betroffen:** `Storage.luau`, `build_rv.py` (CabDoor_*, RoofTire_*, RoofCan_*)
- **Prüfen:** Schrank per E öffnen: Türen schwenken zur Gangmitte, nicht in die Wand.
  R/Q verschieben Essen/Wasser. Reifen/Kanister auf dem Dach passen zum Vorrat.
  Tür während der Fahrt öffnen: Wohnmobil darf nicht ruckeln.

### T-01 · Gesamter Code ungetestet · hoch · offen · beide
- **Beschreibung:** Der Prototyp wurde ohne Roblox Studio geschrieben. Es kann
  Tippfehler, Laufzeitfehler oder falsche Werte geben.
- **Prüfen:** Output-Fenster in Studio nach Fehlern durchsuchen und hier eintragen.

### T-02 · Fahrtrichtung der Räder · hoch · offen · Claude
- **Betroffen:** `DriveController.luau`, `Config.Vehicle.DriveSign`
- **Reproduktion:** Fahrersitz, W drücken.
- **Erwartet:** Wohnmobil fährt vorwärts. **Falls rückwärts:** `DriveSign = -1` setzen.

### T-03 · Lenkrichtung · mittel · offen · Claude
- **Betroffen:** `DriveController.luau`, `Config.Vehicle.SteerSign`
- **Reproduktion:** Während der Fahrt D drücken. Erwartet: Kurve nach rechts.
  Falls verkehrt: `Config.Vehicle.SteerSign = -1`.

### T-04 · Spieler im fahrenden Wohnmobil · hoch · offen · beide
- **Betroffen:** Fahrphysik, Innenraum
- **Reproduktion:** 2 Spieler, einer fährt mit 50+ km/h, der andere läuft herum.
- **Risiko:** Spieler rutschen, ruckeln oder fallen durch Wände.
  Mögliche Lösungen: niedrigere Höchstgeschwindigkeit, dickere Wände,
  Innenraum-Spieler relativ zum Fahrzeug bewegen.

### T-05 · Federung zu weich / zu hart · mittel · offen · Claude
- **Betroffen:** `RVBuilder.tuneSuspension`, `Config.Vehicle.SuspensionSag`
- **Prüfen:** Wippt das Fahrzeug stark oder springt es? Dann Sag/Dämpfung anpassen.

### T-06 · Einstiegsstufen zu hoch · niedrig · offen · Entwickler 2
- **Betroffen:** `RVBuilder.luau` (Steps)
- **Prüfen:** Kommt man ohne Springen ins Wohnmobil? Sonst Stufen niedriger
  oder Rampe.

### T-07 · Passagier fällt vom Sitz · mittel · offen · Claude
- **Betroffen:** `Passengers.luau` (board, updateRiding)
- **Prüfen:** Bleibt der Passagier während der Fahrt sitzen?

### T-08 · Angriff im fahrenden Wohnmobil · mittel · offen · Claude
- **Betroffen:** `Passengers.luau` (updateHostile)
- **Prüfen:** Läuft der feindliche Passagier sinnvoll durch den Innenraum?

### T-09 · Blender-Modell sitzt falsch · mittel · offen · Claude
- **Betroffen:** `RVBuilder.attachVisual`, `assets/RV.fbx`
- **Prüfen:** Passt die sichtbare Hülle genau auf die Greybox (Tür, Sitze,
  Räder)? Warnungen im Output beachten (`Marker`, `Unbekannte Teilnamen`).

### T-10 · Bäume schweben oder stecken im Boden · niedrig · offen · Claude
- **Betroffen:** `World.luau` (importedTree)

### T-11 · Maus in der Ego-Perspektive · mittel · offen · Claude
- **Prüfen:** Kann man im Dialog und im Game-Over-Bildschirm klicken?
  (Lösung über `Modal = true` an den Buttons, ungetestet.)

### T-12 · Fahrgefühl einstellen · mittel · offen · Claude
- **Betroffen:** `Config.Vehicle` (AccelG, BrakeG, Gears, FinalDrive, AntiRoll)
- **Prüfen:** Beschleunigt es zu schwach/stark? Bremst es zu hart? Schaltet die
  Automatik sinnvoll? Drehen die Räder beim Anfahren durch?
- Alle Werte sind geschätzt, nichts davon wurde in Studio gefahren.

### T-13 · Stabilisator schwingt · mittel · offen · Claude
- **Betroffen:** `DriveController.luau` (AntiRoll-Torque)
- **Risiko:** Der Wert wird einmal pro Bild gesetzt, die Physik rechnet öfter.
  Wackelt der Aufbau in Kurven, `Config.Vehicle.AntiRoll` senken (z. B. 8) oder 0.

### T-14 · Leistung mit vielen Bäumen · mittel · offen · beide
- **Betroffen:** `World.luau` (Vegetation, ca. 1 900 Objekte), `Regions.luau` (`count`)
- **Prüfen:** Bildrate in Studio und auf dem Handy. Bei Problemen `count` je
  Region senken oder in Studio `Workspace.StreamingEnabled` einschalten.

### T-15 · Neue Remote „VehicleControl“ · niedrig · offen · Claude
- **Prüfen:** L schaltet die Scheinwerfer für alle Spieler um, nur der Fahrer darf.

### T-16 · Verfolgerkamera · mittel · offen · Claude
- **Risiko:** Kamera ruckelt, steckt in Bäumen, oder die Maus bleibt nach dem
  Zurückschalten nicht in der Mitte.
- **Prüfen:** Am Steuer V drücken, fahren, rechte Maustaste drehen, V wieder,
  aussteigen. Werte: `CHASE_DISTANCE`/`CHASE_HEIGHT` in `CameraController.luau`.

### T-18 · Türkamera verrät zu viel · niedrig · offen · beide
- **Risiko:** Die Kamera-Doppel liegen in `ReplicatedStorage.CameraDoubles`. Wer
  Exploits benutzt, kann sie auslesen. Für ein Koop-Spiel unter Freunden in Ordnung.

### T-19 · Kamerabild falsch · mittel · offen · Claude
- **Risiko:** Monitor bleibt schwarz, Figuren stehen im Bild an falscher Stelle oder
  bewegen sich nicht, Bild steht auf dem Kopf oder ist gespiegelt, Leistung sinkt.
- **Prüfen:** Testplan 7b. Werte in `client/Controllers/DoorCam.luau`, Kamera-Position
  in `RVBuilder.luau` (`camPos`, `camTarget`).

### T-20 · Kleidungsfarben der Figuren · niedrig · offen · Claude
- **Risiko:** Roblox überschreibt die Teilfarben aus `Characters.build` wieder mit den
  Farben der HumanoidDescription. Dann sehen alle Figuren einfarbig aus.

### T-21 · Blender-Kulisse wurde nie benutzt (behoben) · mittel · erledigt · Claude
- Die Modelle wurden erst nach dem Bau der Orte geladen, deshalb standen überall
  Grauboxen. Jetzt lädt `World.init` sie zuerst. Noch nicht in Studio getestet.

### T-22 · Client-Fehler DevCameraOcclusionMode (behoben) · mittel · erledigt · Claude
- `CameraController` setzte `player.DevCameraOcclusionMode`, das darf nur der Server/Studio.
  Fehler stoppte alle folgenden Controller. Jetzt in `default.project.json` gesetzt,
  `init.client.luau` startet jeden Controller mit `pcall`. Im Studio-Start geprüft: kein Fehler mehr.

### T-23 · Wohnmobil zerfällt mit Studio-Vorlage (behoben) · hoch · erledigt · Claude
- Place aus der Vorlage „Baseplate“: Bodenplatte und SpawnLocation am Ursprung
  zerlegten das Wohnmobil, Spieler erschien am falschen Ort. `World.init` löscht
  `Workspace.Baseplate` und `Workspace.SpawnLocation`. Geprüft: Wohnmobil steht ruhig.

### T-17 · Blender-Kulisse sitzt falsch · niedrig · offen · Claude
- **Risiko:** Auto, Zapfsäule oder Haltestelle zeigen in die falsche Richtung
  oder schweben. Ausrichtung in `World.luau` (`placeProp`-Aufrufe).

## Aufgaben

| ID | Aufgabe | Priorität | Status | Zuständig |
| --- | --- | --- | --- | --- |
| A-01 | Studio-Test nach Testplan in PROJECT_STATUS.md | hoch | offen | beide |
| A-02 | `MaxPlayers = 4` in den Spieleinstellungen setzen | hoch | offen | Besitzer des Spiels |
| A-03 | Blender-Modelle importieren (`docs/ASSETS.md`) | hoch | offen | Entwickler 2 |
| A-04 | Sounds: Motor, Wald, Passagiere | mittel | offen | Entwickler 2 |
| A-05 | Phase 3: Inventar und Vorräte | mittel | offen | Claude |
| A-06 | Licht-Schalter im Wohnmobil (Innenlicht) | niedrig | erledigt (ungetestet, siehe T-35) | Claude |
| A-07 | Motorgeräusch (Sound-ID nötig, Tonhöhe nach Drehzahl) | mittel | offen | Entwickler 2 |
| A-08 | Neue Blender-Bäume importieren (23 neue Dateien) | hoch | offen | Entwickler 2 |
| A-12 | Upload per Open Cloud (`tools/roblox/upload_assets.py`) und `AssetLoader` testen | mittel | offen | Besitzer des Spiels |
| A-11 | `tools/studio/OrganizeImports.luau` in Studio testen (sortiert importierte Modelle) | mittel | offen | Entwickler 2 |
| A-09 | Blender-Kulisse importieren (`assets/Props/`, 11 Dateien) | mittel | offen | Entwickler 2 |
| A-10 | Sounds: klingelndes Telefon, Lagerfeuer, Rauschen der Kamera | niedrig | offen | Entwickler 2 |

## T-24 Optik verbessern (11.12.2026)
- Erledigt: Baumkronen dichter (mehr, feinere Laubballen), max. 5580 Dreiecke/Mesh. Neu gebaut mit Blender 5.3.1.
- Erledigt: Licht (Mondlicht-Farbe, Bloom, Sterne, Technology=Future per Projektdatei).
- Offen: Modelle sind NICHT in Studio importiert/getestet – manueller Import laut docs/ASSETS.md nötig.

## T-25 Grundbedürfnisse (11.12.2026)
- Umgesetzt (Needs.luau, HUD, Remote UseSupply, Shop-Prompt). Test in Studio offen.
- Offen: Reifen-/Motorschäden, Reparaturen, Inventar pro Spieler.

## T-26 Motorschaden und Reparatur (11.12.2026)
- Umgesetzt, Test in Studio offen. Risiko: Unfall-Schwelle (20 Studs/s pro Frame) evtl. zu empfindlich/zu träge – beim Test anpassen (Config.Engine).
- Offen: Reifenschäden, Mechaniker-Passagier repariert Motor.

## T-27 Reifen, mehr Orte, Innenraum (11.12.2026)
- Umgesetzt, Test in Studio offen. Prüfen: Lage des Reifenwechsel-Prompts (Offset 18 Studs hinter Chassis-Mitte), Panne-Häufigkeit (Config.Tires).
- Prüfen: neue Orte überschneiden keine Passagier-Haltepunkte (-500, -2600, -4600).

## T-28 Schaltung + Kameras (11.12.2026)
- Umgesetzt, Test offen: manuelles Schalten (Shift kollidiert evtl. mit Shift-Lock), Schulterkamera zu Fuß, Vollbild-Türkamera mit C.

## T-29 Biome (11.12.2026)
- Test offen: FPS mit mehr Bäumen + Bodendecker, Hügel ragen nicht auf die Straße.
- Offen: Motor-/Reifengeräusche (braucht Sound-Asset-IDs), Monster-Angriff aufs stehende Wohnmobil nachts.

## T-30 Straßenrand + Kletterhilfe (11.12.2026)
- Test offen: Flackern weg? Kletterhilfe zu stark/schwach (ClimbLiftG)? Aufbau schleift bei 1,8 Federweg?

## T-31 Großes Update (11.12.2026)
- Test offen: Siege-Balance (Config.Siege), Wesen laufen durch Bäume (kein Pathfinding, absichtlich unheimlich), Regen fällt durchs Wohnmobildach, See-Hügel-Überschneidung, Haus-Abstände im Geisterdorf zur Straße/Stromleitung.

## T-32 Flüsse + Regen-Haftung (11.12.2026)
- Test offen: Brücke sitzt bündig (Modell-Unterseite = Flussbett y -3, Platte oben y 0)? Wohnmobil fährt sauber über die Brückenkante? Reifen-Reibung per Client gesetzt wirkt (Netzwerkbesitzer = Fahrer)? Wesen (Siege) laufen über Bäche hinweg.

## T-33 Endlos-Strecke + Verfolger (11.12.2026)
- Test offen: Ruckler beim Chunk-Bau (Server baut einen Chunk am Stück)? Übergang -8900 sauber? Stromleitung hat an Chunk-Grenzen kleine Lücken im Kabel (bekannt).
- Risiko: sehr große Z-Werte (> 100.000 Studs) → Physik-/Bildzittern möglich; dann Ursprung verschieben (Floating Origin).
- Balance: Verfolger-Tempo, MaxGap und Tankdauer zusammen prüfen (Config.Pursuit). Verfolger fahren durch alles hindurch (verankert, ohne Kollision).
- Fehlt: Motor-/Schusssounds (echte Sound-IDs nötig).

## T-34 Gras/Häuser/Innenlicht prüfen (offen, ungetestet)
- In Studio: FPS mit Terrain-Gras messen; falls zu teuer GRASS_OUTER (World.luau) kleiner.
- Prüfen ob Gras durch Böden von Orten ohne keepClear oder durch Uferböschungen wächst.
- Terrain.Decoration per Script gesetzt (pcall) – falls ohne Wirkung in Studio unter Workspace.Terrain einschalten.
- Häuser/Verfolger/Kirche/Boot erst nach upload_assets.py sichtbar.

- Offen (2026-12-12): FPS auf dem Zielrechner pruefen; Durchlaufen am Wohnmobil zu Fuss testen; bei weiterem Ruckeln Weltaufbau auf mehrere Frames verteilen.

## T-35 Passagiere + Anomalien neu (12.12.2026, Valentin/Claude, Branch `claude/anomalien`)
Alles **ungetestet** (kein Studio). Beschreibung in `docs/ANOMALIES.md`. Bitte prüfen:
- Server-Output: Fehler aus `Anomalies/Tells.luau`, `Anomalies/Gestalten.luau`, `Systems/Passengers.luau`?
- Sehen Mensch und Anomalie derselben Figur wirklich gleich aus (fester Startwert je Figur)?
- Neue Kleidung/Zubehör (Haare, Brille, Schal, Bart) sitzt richtig am Kopf/Hals?
- Kopfzucken (`HeadTwitch`, Neck.C0 am Server): sichtbar? Wird es von Animationen überschrieben?
- `NoShadow`: Unterschied unter Scheinwerfern nachts erkennbar?
- Atem (`Breath`-Partikel, `smoke_main.dds`) nachts sichtbar, bei `NoBreath` nicht?
- `Staring`: dreht sich die Figur ruhig zum Wohnmobil oder ruckelt/kippt sie?
- `Flicker`: flackern Lampen (nur Brightness) und gehen danach wieder auf ihre Helligkeit?
- Neue Kamera-Merkmale (`BlackEyes`, `BloodTears`, `Faceless`, `Turned`, `Tall`, `Jitter`, `TwitchHead`) auf dem Monitor.
- Gestalten: Zehrer leert Vorräte, Schläfer greift Ausruhende an, Klette kommt zurück (und verschwindet an der Tankstelle), Irrlicht schaltet Scheinwerfer aus (`Vehicle.setHeadlights` neu), Saboteur, Blutsauger, Flüsterer (Nachricht nur an einen Spieler).
- Dialog mit 3–5 Zeilen: passt der Text (TextScaled)?
- Handbuch (Taste H): öffnet/schließt, Maus frei?
- Game-Over-Bildschirm zeigt Anomalie-Statistik.

## T-36 GameOver.luau: Zeilenumbruch im String (behoben, 12.12.2026)
- `reason .. "<Zeilenumbruch>"` war ein echter Zeilenumbruch in einem normalen String = Luau-Syntaxfehler.
  Der ganze GameOver-Controller lud dadurch vermutlich nicht. Jetzt `"\n\n"` (hat Nils' Claude parallel auch behoben).

| ID | Aufgabe | Priorität | Status | Zuständig |
| --- | --- | --- | --- | --- |
| A-13 | Sounds für Anomalien (Kopfknacken, Flüstern, Atem) | mittel | offen | Valentin |
| A-14 | Anomalien in Studio durchtesten (T-35), Werte in `Config.Anomaly` anpassen | hoch | offen | Valentin |

## T-37 Innenlicht-Schalter und Fenster (12.12.2026, Freebuff)
- Umgesetzt, Test in Studio offen. Betroffen: `Builders/RVBuilder.luau`,
  `Systems/Vehicle.luau`.
- **Risiko Weld-Animation:** Die Scheiben haengen jetzt an einem `Weld`
  (nicht `WeldConstraint`), weil der Server `Weld.C0` weich verschiebt. Beim
  Fahren ist der Fahrer Netzwerkbesitzer: pruefen, ob die Scheibe ruckelt oder
  kurz nachspringt. Falls ja: `WINDOW_SLIDE` in `Vehicle.luau` verkleinern oder
  das Fenster nur im Stand oeffnen lassen.
- **Risiko Blender-Glas:** `attachVisual` haengt Blender-Teile namens `Glass` im
  Umkreis von 2,5 Studs an die Greybox-Scheibe. Wenn das Modell anders benannt
  oder verschoben ist, fahren Glas und Scheibe getrennt. Im Output pruefen.
- **Risiko Prompts:** 6 Fenster-Prompts + Lichtschalter + Tuer liegen nah
  beieinander. Pruefen, ob E das Richtige trifft (Halter sitzt auf der Scheibe,
  Schalter bei z = -7,7 an der Tuerwand).
- **Risiko Optik:** Die Scheibe faehrt 3 Studs nach unten in die Wand. Pruefen,
  ob sie dort sauber verschwindet und nicht durch die Wand schaut.
- Kein Spiel-Effekt: offene Fenster ändern Regen, Kampf und Tuerkamera nicht.
  Gewuenscht oder nicht, bitte entscheiden.
- Geprueft: nur Luau-Syntax (`luau-compile`, alle Dateien). Nicht in Studio,
  keine Roblox-Typpruefung.

## T-37 Passagiere sahen alle wie der Roblox-Standard aus (14.12.2026, Valentin gemeldet)
- Ursache (vermutlich): `CreateHumanoidModelFromDescription` legt ein `Body Colors`-Objekt mit Standardfarben an, das die Farben aus `paint()` beim Einfuegen in den Workspace ueberschreibt.
- Loesung in `Characters.build`: Farben schon in der HumanoidDescription setzen und das `BodyColors`-Objekt entfernen. Ungetestet.

## T-35 Controller-Steuerung prüfen (13.12.2026, offen, ungetestet)

- Mit Xbox/PS-Controller fahren, Totzone 0.15, Kamera-Stick, Prompts X/Y/B in Studio testen.


## T-42 Fixes: Benzin, leuchtende Straße, Runterfallen/Verschwinden (16.12.2026)
- Benzin: `FuelPerStud` 0.012 → 0.003 (Tank = 20000 Studs ≈ 6 Min Vollgas statt 90 s).
- Leuchtende Straße: Leitnägel und Leitpfosten-Reflektoren waren `Neon` → SmoothPlastic; Rand-/Mittellinien dunkler.
- Runterfallen/Wohnmobil verschwindet: `Vehicle.drive` merkt sich eine sichere Pose und setzt das Wohnmobil bei Y < -12, NaN oder X > 120 dorthin zurück; Spieler unter Y -25 werden zum Wohnmobil geholt (sonst Tod/„Todesscreen“ durch Void).
- NICHT getestet (kein Studio, kein Luau-Analyzer verfügbar): alles oben ist nur per Code-Review geprüft. Ursache für „Todesscreen“ ist vermutet (Void-Tod → Round.checkGameOver), nicht reproduziert.
- Offen: Küche/Laufwege (Gang rechnerisch ~6 Studs), Flackern (Straßenschichten waren schon gestaffelt; Innenraum nach Regeln gebaut) – beides braucht einen Studio-Test.

## T-43 Fehlersuche per Code-Review (16.12.2026)
- `init.server.luau`: `start()` jedes Systems läuft jetzt in pcall mit Neustart (max. 50×). Vorher beendete ein einziger Fehler die Endlosschleife (Passagiere, Verfolger, Bedürfnisse, Welt-Streaming) dauerhaft.
- `Round.luau`: Verlässt im Game-Over-Bild der letzte noch nicht bereite Spieler den Server, startet die neue Runde jetzt (vorher hing sie, weil alle übrigen schon warteten).
- Geprüft, ohne Fund: Brücke/Fluss (Straße läuft durchgehend darüber), Tank-leer-Logik, Rundenwechsel.
- NICHT getestet: kein Studio/Analyzer; nur Lesen des Codes. Nicht gelesen: Passengers/PassengerTypes/Pursuers/Siege/Storage im Detail.

## T-44 Fehlersuche Runde 2 (16.12.2026)
- Gelesen ohne Fund: Pursuers, Siege, Storage (Schleifen modifizieren Tabellen nur erlaubt, Nil-Zugriffe abgesichert).
- Client: `start()` der Controller (Region, GameOver, ...) läuft jetzt wie auf dem Server mit Neustart bei Fehler.
- NICHT getestet (kein Studio/Analyzer). Passengers/PassengerTypes weiter nur stichprobenartig gelesen.

## T-45 Fahrten: Reichweite im HUD (16.12.2026)
- `Hud.luau`: Benzinanzeige zeigt jetzt die Reichweite in km (aus `FuelPerStud`), damit man Tankstellen planen kann.
- Straßenoptik (T-42: Leitnägel/Reflektoren nicht mehr Neon) und Fahrverhalten unverändert; weitere Fahrwerk-/Straßenänderungen ohne Studio-Test wären Raten. Bitte konkret sagen, was sich schlecht anfühlt (Lenkung, Tempo, Kurven, Optik).

## T-46 Kurven und Hügel (16.12.2026) – Branch `claude/strasse-kurven-huegel`
- **Flacher (15.12. Feedback):** weniger und sanftere Kurven (max. Versatz 14, Steigung der Kurve 0,08), Zwischenpunkte nur in Abschnitten ab 400 Studs, nur ca. 40 % davon mit Hügel (2–4 Studs hoch). Nur Syntax geprüft, Kurvenplot nicht neu erzeugt.
- NEU `src/server/Systems/RoadShape.luau`: Streckenverlauf der festen Welt (0 … -8900). Orte (Tankstellen, Werkstätten, Brücken, Haltestellen, Camp, See, Dorf, Start) liegen auf geraden, flachen Plateaus; dazwischen S-Kurven (Versatz bis ±22 Studs, Kurvensteigung ≤ 0,18) und Hügel (bis ~8 Studs hoch, Steigung ≤ ~6°). Vorschau: `assets/previews/strecke_verlauf.png`. Endlose Strecke (ab -8900) bleibt gerade.
- `World.luau`: Fahrbahn/Schotter/Randlinien in 10-Stud-Segmenten entlang der Kurve; Hügelrücken (Platte + Keile) unter der Straße; `bendWorld` verschiebt alles andere (Bäume, Props, Orte, Marker) um den Versatz, Fahrbahn-Details werden mitgekippt; Stromleitung folgt der Straße; Gras-Terrain wird unter Kurven/Hügeln ausgeschnitten; Warnschilder („ACHTUNG Kurven/Steigung“) vor den Abschnitten.
- Folgeänderungen: Verfolger fahren der Kurve nach (Pursuers), Belagerer stehen auf Hügeln richtig (Siege), Wohnmobil nickt mit der Fahrbahn (DriveController), Absturz-Wächter akzeptiert Höhe bis 30 (Vehicle).
- Geprüft: Syntax aller geänderten Dateien mit luau-analyze (keine Syntaxfehler); RoadShape-Mathematik unter dem Luau-Interpreter (Steigungen, Plateaus, Start/Ende = 0).
- NICHT getestet (kein Studio!): ob Orte/Brücken/Häuser nach der Verschiebung sauber sitzen, ob Kurven-/Hügelkanten sichtbar abstufen (Keile sind je 10 Studs), Gras am Hügelrand, Performance (mehr Teile), Wohnmobil-Nicken, Verfolger-Autos, ob Warnschild-Text lesbar ist. Bei Problemen Branch nicht mergen und mir die Beobachtung schicken.

## T-47 Wildwechsel: Rehe queren die Straße (16.12.2026)
- **Reh v8:** kurzes anliegendes Sommerfell: ~11k flache Haar-Dreiecke in Fellrichtung (Rumpf nach hinten, Beine nach unten) in zufällig gemischtem Rotbraun/Hellbraun/Dunkel = gesprenkelte Rehdecke statt langer Büschel. 34k Tris in 51 Teilen. Nur Blender-Vorschau geprüft.
- **Reh v7 (Feedback: Fell schlecht, "wie andere Modelle"):** Fellbüschel entfernt. Sauberes, glattes Spiel-Modell: nahtlose Haut aus Skelett-Hüllen (Unterteilung Stufe 3), weißer Spiegel, dunkle Nasenlinie, helles Kinn als eng anliegende Farbfelder. 26k Tris in 27 Teilen. Nur Blender-Vorschau geprüft.
- **Reh v6:** Beine mit echter Anatomie (Hinterbein: Oberschenkel nach vorn zum Knie, Unterschenkel zurück zum Sprunggelenk, dünner Röhrenknochen, Fesselgelenk; Vorderbein: Oberarm, Unterarm, Vorderfusswurzelgelenk), Kopf mit Wangen/Augen/Ohren feiner, Geweih kürzer, Fell: Rumpf ~6k Büschel in 4 Fellfarben mit Flecken-Wellen, Kopf- und Oberschenkelfell. 37k Tris in 40 Teilen (Wildlife.luau erkennt jetzt auch `LowFur`/`UpFur`-Teile). Nur Blender-Vorschau geprüft. Vorschau `wildlife_head.png`.
- **Reh v5 (Plan: echte Anatomie statt Kugeln):** Recherche (Reh: Kopf-Rumpf 107–127 cm, Schulterhöhe 65–84 cm, Hinterteil höher als Schulter, großer Ohren 12–14 cm, dunkle Schnauze mit weißem Kinn, kurzes Geweih). Rumpf+Hals, Kopf, Schwanz und alle Beine sind jetzt Skelett-Hüllen (Blender Skin-Modifier + Unterteilung): keine Nähte, Keilkopf mit Unterkiefer, kürzere Schnauze, größere Ohren. Fellbüschel (kürzer, dichter) für Farbverlauf. 28k Tris in 30 Teilen. Vorschau `assets/previews/wildlife.png` und `wildlife_front.png`. Nur Blender-Vorschau geprüft; noch stilisiert.
- **Reh v4 (Feedback: "kein Fell, zusammengesteckt"):** Rumpf und Kopf werden per Voxel-Remesh zu je einer nahtlosen Hülle verschmolzen (keine sichtbaren Ellipsoid-Nähte mehr); darauf liegen ~4k Fellbüschel (nach hinten gelegte Spitzen) in vier Fellfarben (dunkler Rückenstreifen, heller Bauch, Flanke gemischt), die Hufe laufen spitz zu. 23k Tris in 27 Teilen. Nur Blender-Vorschau geprüft.
- **Reh v3 (nach Foto-Vorlage Rehbock):** längere schlankere Beine (heller, Material `Fur_Leg`), schlanker Keil-Rumpf mit hochgezogenem Bauch, kräftiger schräger Hals, dunkleres Gesicht, höheres schlankes Geweih, auch seitlich sichtbarer weißer Spiegel, orangeres Fell. Nur Blender-Vorschau geprüft.
- NEU `tools/blender/build_wildlife.py` → `assets/Props/Deer.fbx` (2,7k Tris, Vorschau `assets/previews/wildlife.png`); Materialien `Fur_Deer`, `Fur_Light`, `Antler`, `Hoof`, `Eye_Dark` in `rbxlib.py` und `AssetLook.luau`.
- NEU `src/server/Systems/Wildlife.luau` (in ORDER eingetragen): alle ~55–105 s Fahrzeit läuft ein Reh vor dem Wohnmobil über die Straße (nicht an Tankstellen, Werkstätten, Flüssen, See, Dorf). Wer nicht bremst: Motor −12 %, 25 % Reifenpanne, Tier fliegt weg. Werte in `Config.Wildlife`.
- Bis das Modell hochgeladen ist (Workflow vergibt die ID), nimmt das Spiel ein einfaches Reh aus Teilen.
- NICHT getestet (kein Studio): Timing (ob das Reh wirklich zur Ankunft auf der Fahrbahn ist), Trefferbox, Optik des Rehs im Spiel, ob die Kollision zu hart/zu leicht ist. Nur Syntax per luau-analyze geprüft.
- **Reh v2 (überarbeitet):** Rehbock nach Vorbild des Europäischen Rehs (Rücken höher als Schulter, schlanker Hals, kleiner Kopf, große Ohren mit hellem Innen, kurzes Sechser-Geweih, weißer Spiegel, dunkler Rückensattel, heller Bauch, gespaltene Hufe mit Afterklauen). 29 Einzelteile, 7,6k Tris (`Fur_Dark` neu in `rbxlib.py`/`AssetLook.luau`).
- Animation: `Wildlife.luau` bewegt die Teile über die Gelenke aus `DeerRig.luau` (vom Blender-Skript erzeugt): Springgalopp mit Flugphase, Beine schwingen + Knie knicken, Körper nickt, Kopf wippt, Schwanz wedelt, weicher Start Stand→Lauf. Fehlen die Einzelteile (altes Modell/Fallback), wird das Tier wie vorher als Ganzes bewegt.
- NICHT getestet (kein Studio): ob Roblox die Teile des FBX mit den erwarteten Namen/Positionen importiert (Annahme: MeshPart-Mittelpunkt = Mittelpunkt der Teil-Box), Gelenkwinkel, Optik der Animation. Nur Blender-Vorschau und Syntax geprüft.

## T-48 Tankstelle und Werkstatt überarbeitet (15.12.2026)
- NEU in `tools/blender/build_props.py` (Rest wie beim Wohnmobil-Innenraum: Skript, Materialien aus `rbxlib.py`): `GasCanopy` (Dach mit 4 Säulen, Warnstreifen, rot-weißer Blende, 15 Leuchtfeldern, 6,7k Tris), `GasShop` (Laden mit Ziegelsockel, Schaufenster samt Doppeltür und Innenraum mit Regalen/Theke/Kühlregal, rot-weißer Markise, Dachaufbauten, Seitenfenstern mit Läden, Bank/Truhe/Gasflaschenkäfig, 4,6k Tris), `GasSign` (beleuchteter Preismast, 0,8k Tris). `GasPump` (Bauchbinde, Chrom, Leuchtanzeigen) und `Workshop` (Ziegelsockel, Pilaster, Dachgesims, Torrahmen mit Warnstreifen, Fenster, Wandlampen, Werkzeugwagen, Reifenschild; 8,6k Tris) verfeinert. Vorschau: `assets/previews/props_station.png`, `props_places.png`.
- `World.luau` (`buildRestStop`): setzt Dach, Laden, zweite Zapfsäule und Preismast als Modelle; die alten Graubox-Teile bleiben unsichtbar für Kollision/Licht/Prompt. Verlassene Tankstellen werden mit `decay()` abgedunkelt. Ohne hochgeladene Modelle gilt weiter die alte Optik.
- Neu: `PROPS_ONLY=Name1,Name2 python build_props.py <out>` baut nur ausgewählte Modelle (und deren Vorschau).
- NICHT getestet (kein Studio): Passform im Spiel (Position/Größe von Dach, Laden, Preismast zur Straße und zu den Prompts), Kollision, Schildertext auf der Dachblende, Optik der verlassenen Variante. Nur Blender-Vorschau und Syntax geprüft. Neue Modelle bekommen ihre ID erst nach dem Push durch den Upload-Workflow.
- Reh v9 (Vorlage: Nutzer-GLB + Referenzbilder): Das mitgelieferte `Reh_Modell_Blender.glb` (63k Tris, aus Kugeln/Zylindern, keine Texturen, liegt auf der Seite) wurde geprueft und NICHT uebernommen, weil es genau das "zusammengesteckt"-Aussehen hat. Stattdessen Skin-Modifier-Reh nachgeschaerft: goldbraeunlicher Pelz (Fur_Deer/Dark/Leg), dickerer Rumpf, groesserer Kopf, kraeftigere Beine, groessere Ohren. 33.4k Tris, 51 Teile. NICHT in Studio getestet (FBX-Import, Rig, Animation).
- Reh v10: Nutzerwunsch "nimm das aus der Datei": Das Reh kommt jetzt aus `tools/blender/source/Reh_Modell_Blender.glb` (Skript `tools/blender/build_deer_glb.py`: Z-oben -> Roblox-Raum, Bodenplatte raus, Kugeln per Decimate ausgeduennt, 22 Teile nach Rig-Namensschema, Gelenke aus der Geometrie berechnet, DeerRig.luau neu). 44k Tris (Obergrenze je Teil geprueft). `build_wildlife.py` (altes Skin-Modifier-Reh) bleibt als Alternative. NICHT in Studio getestet (FBX-Import, Gelenkwinkel, Groesse SCALE=2.0). Das Modell ist stilisiert/Cartoon, nicht fotorealistisch.
- Reh v11 (Textur): `tools/blender/build_deer_tex.py` baut das Reh aus der Hautform von build_wildlife.py, malt Fellfarben (Ruecken dunkel, Bauch/Kehle creme, weisser Spiegel, Gesicht, Beine, Hufe) als Vertexfarben, ueberlagert Fell-Rauschen und backt alles in EINE 2048er-Textur (UV-Atlas): `assets/textures/Deer_Color.png`. Keine Haarbuendel mehr (ca. 6k Tris). Offen: Die PNG einmal in Studio hochladen (Asset Manager > Bilder) und die ID in `Wildlife.luau` bei `DEER_TEXTURE` eintragen. NICHT in Studio getestet (FBX-Import, UV-Sitz, Animation).
- Reh entfernt (Nutzerwunsch): `Wildlife` steht nicht mehr in ORDER (`src/server/init.server.luau`), im Spiel erscheinen keine Rehe mehr. Dateien (Wildlife.luau, DeerRig, Deer.fbx, Texturen, Blender-Skripte) bleiben im Repo; Reaktivieren = "Wildlife" vor "Round" in ORDER. Nicht in Studio getestet.
- Props verbessert (Blender): Wasserturm (Verstrebung, Dach, Leiter, Umlauf), Werbetafel (Poster, Steg, Strahler), Zaun, Briefkasten. Nur Blender-Vorschau geprüft, nicht in Studio getestet; Upload per Workflow steht aus.
- Props verbessert (Blender): Telefonzelle (Sprossenfenster, offene Tür, Tastenfeld, Dach) und Strommast (Trafo, Doppelquerträger, Isolatoren, Steigeisen; Drahtpunkte unverändert). Nur Blender-Vorschau geprüft, nicht in Studio getestet.
- Props verbessert (Blender): Verfolgerwagen (70er-Limousine mit Grill, Rundscheinwerfern, Fenstersäulen, Radläufen) samt Schützen (Hut, Maske, Arme, Gewehr mit Schaft); Ruderboot (Kiel, Spanten, Dollen, Bugring, Tau). Nur Blender-Vorschau geprüft, nicht in Studio getestet.
- Verfolger ist jetzt ein Panzer (Blender, 7,4k Tris; Kette, Turm, Kanone, Kommandant). Pursuers.luau: Muendung bei (0,4.4,-9.4), Kanonenschuss mit Muendungsfeuer, Rauch, dickem Geschoss und Einschlag-Explosion (ohne Druck). Boot mit Fracht (Kisten mit Latten, Faesser, Saecke, Netz, Plane, Laterne, Tauspule, Fische, Angelruten; 3,8k Tris). NICHT in Studio getestet: Kanonenposition, Effekte, Panzergroesse auf der Strasse, Asset-IDs fehlen bis zum Workflow.
- Props verbessert (Blender): Hochsitz (Kreuzstreben, Bretterwaende, Fensterluke mit Klappladen, Dach mit Ueberstand, Leiter mit Podest, Bank) und Kanister (Kreuzstege, Gummigriff, Deckel mit Kette, Etikett, Rost). Nur Blender-Vorschau, nicht in Studio getestet.
- Props verbessert (Blender): Scheune (Sockel, Kreuzstreben-Tor, Heuluke mit Flaschenzug, Dachreiter, Wellblechrippen, Fenster), Silo (Blechringe, Wellen, Leiter mit Rueckenschutz, Luken), Traktor (Grill, Stollenreifen, Sitz, Dachgestell), Rundballen (Folienspirale). Nur Blender-Vorschau, nicht in Studio getestet.
- Panzer v2 (nach Leopard-2-Foto): Flecktarn (Gruen/Braun/Schwarz, flach 2 cm), 7 Laufrollen + Antriebs-/Leitrad, Seitenschuerzen, Keilturm, Nebelwerfer, Kommandantenkuppel, Fracht (Tarnnetz, Seesaecke, Kanister, Kisten, Faesser, Sandsaecke). 70 Teile, 15,7k Tris. Neue Materialien Camo_Green/Brown/Black (rbxlib.py + AssetLook.luau). Pursuers.luau animiert: Turm dreht zum Ziel, Rohr-Rueckstoss, Wannen-Nicken, Mündungsfeuer/Rauch/Druckwelle, drehende Laufrollen, Auspuffrauch. NICHT in Studio getestet: Teilnamen/Pivot der importierten MeshParts, Animation, Performance mit mehreren Panzern, Masse auf der Strasse.
- Panzer v3: Flecktarn jetzt buendig in der Oberflaeche (Kachelflaechen mit 1,2 cm Abstand, Rauschmuster, keine Hoehenunterschiede), Rohr deutlich laenger (Muendung (0,3.7,-12.95)), Besatzung (Kommandant mit Fernglas, Lader am MG, 2 Mitfahrer, maskiert mit Helm/Brille/Headset), Richtschuetzen-Turm. Pursuers.luau: Feuerkegel, Funken, Bodenstaub, sichtbare Granate mit Spur, Einschlag mit Feuer/Rauch, Rueckstoss 2,4, Nicken 2,2 Grad. Grosse Effekte max. alle 0,6 s. NICHT in Studio getestet (Import-Teilnamen/Pivot, Effekte, Leistung).
- Panzer v4: Flecktarn als EINE Flaeche (Gruen, Braun, Schwarz sind Kacheln in derselben Ebene, Basisflaechen 3 cm darunter; keine aufgesetzten Teile, keine Rostbrocken auf dem Deck). Nur der Kommandant ist sichtbar, Lader/Fahrer/Richtschuetze und Mitfahrer entfernt, Luken zu. Neue Vorschauen props_tank_side.png / props_tank_close.png. Nicht in Studio getestet.
- Panzer v5: Tarnmuster runder (Marching Squares mit 45-Grad-Fasen statt Pixeltreppen), weiterhin buendig in einer Ebene. 25,4k Tris gesamt, jedes Teil unter 20k. Nicht in Studio getestet.

- Skins fuer alle 25 Figuren (Passagiere): Frisuren (Short, Buzz, Slick, Parted, Messy, Curly, Long, Wavy, Bob, Bun, Ponytail, Braid), Outfits (Hoodie, Jacket, Bomber, Cardigan, Blazer, Overalls, Labcoat, Coat, Cassock, Flannel, Uniform, Hivis, Vest, Apron, Runner, Skirt) und Zubehoer (Kamera, Gitarre, Stethoskop, Werkzeuggurt, Posttasche, Koffer, Kochmuetze ...) in `Characters.luau` (`dressUp`), je Figur festgelegt in `PassengerTypes.luau` (Look). Kopfteile tragen das Attribut `OnHead`, Zubehoer `Accessory`; die Merkmale (NoHead, HeadBackwards, Stranger, Tall, Jitter) nutzen jetzt diese Attribute. NICHT in Studio getestet: Sitz und Groesse der Teile, Tuerkamera-Doppel, Leistung. Die 9 offenen KI-Avatare (Studio-KI-Werkzeug) bleiben Aufgabe von VZ.

## T-41 RV-Vorhänge dünner/gefaltet (16.12.2026)
- `rv_interior.py curtains()`: 5 dünne Falten je Seite, 2 Abschnitte mit versetzter Welle statt dicker Balken. Fabric_Curtain 15,7k Tris (<20k), RV gesamt 96k.
- NICHT getestet: Studio (Optik/FPS). Küche vs. Laufwege weiterhin ungeprüft (Gang ~6 Studs rechnerisch).
- Bäume: Versuch, Tris weiter zu senken, machte Nadelbäume zu licht → verworfen; Stand T-40 (max 16,3k Tris/Objekt) bleibt.

## T-42 Strecke doppelt so lang (19.12.2026)
- Siehe PROJECT_STATUS.md. Validator `tools/check_layout.py` ist grün; Studio-Test steht aus (Ladezeit der doppelten Welt, Kurven/Hügel, Orte auf Plateaus).
- Offen: neue Blender-Landmarken für die langen leeren Abschnitte; Straßenfehler (Flackern, Lücken) weiter nur in Studio prüfbar.
