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

## T-38 Tuerkamera besser (15.12.2026, `claude/tuerkamera`)
Nur Code geprueft (Syntax), **nicht in Studio gesehen**. Bitte pruefen:
- Echte Umgebung im Monitor: Baeume, Haeuser, Schilder aus Workspace werden in die Kamera kopiert (`refreshScenery`, Radius 110, max. 600 Teile, 70 neue Teile je Durchgang alle 2 s). Ruckelt es beim Anhalten? Sieht man Teile doppelt/falsch (Terrain wird NICHT kopiert, es bleibt der einfache Boden)?
- Himmel-Verlauf hinter dem Bild und Licht nach `Lighting.ClockTime` (Tag/Nacht).
- Naeher am Gesicht: Kamera 5 Studs (am Fenster 3,8) vor der Figur, FOV 42, Blick auf Kopf/Brust. Sind Arme (Tell NoArm/LongArms) noch zu sehen?
- Schaerfer: 150 Pixel/Stud, 30 FPS, 1-px-Scanlines, weniger Gruenstich.
- Mehr Grusel: Rauschen-Ausfall, Einfrieren, heller Blitz, Kamera-Ruckeln. Zufaellig (nachts oefter), verraten nichts ueber die Person. Zu viel/zu wenig? Werte in `render` (`chance`, `freezeUntil`, `flashUntil`).
- Leistung: 2 Monitore + Vollbild rendern je eigene Kopie der Umgebung. Bei Rucklern SCENE_RANGE/SCENE_MAX senken.

## T-39 Studio-Test 15.12.2026 + neue Figuren (Valentin/Claude)
- **Getestet (Studio, Solo, per MCP):** Spiel startet, Passagiere stehen an den Haltestellen, jede Figur hat ihre eigene Haut- und Kleidungsfarbe (T-37 behoben).
- **Bug (Nils):** Alle Blender-Modelle laden nicht („User is not authorized to access Asset“). Sie gehören Nils' Account, das Spiel gehört Valentin. Lösung: Spiel in die Gruppe „TheLongRide“ übertragen und die Modelle mit der Gruppe als Besitzer neu hochladen. Gruppe ist angelegt, Nils ist Mitglied, Übertragung noch offen.
- **Katalog-Figuren (Avatars.luau):** gebaut und in Studio angesehen, Valentin fand sie zu kindlich → ausgeschaltet (Option `catalog`), Code bleibt.
- **KI-Figuren:** Mit dem Roblox-KI-Tool erzeugt und im Ort unter `ServerStorage.PassengerAvatars` gespeichert (nicht auf GitHub, Rojo verwaltet ServerStorage nicht). Fertig: Mara, Lenz. Das Tool brach danach mehrfach mit „Failed to download 3D result“ ab. Offen: die anderen 23 Menschen und alle 25 Anomalien (`<Id>_Anomalie`).
- **Ungetestet:** KI-Figur im Spiel (Skalierung 0.88, Sitzen, Laufen), Türkamera mit KI-Anomalie-Gestalt, ob die KI-Teile nach der Gruppen-Übertragung noch laden.
- **Animationen (15.12., ungetestet):** Neu `src/server/Builders/NpcAnimate.luau`: Stehen, Gehen, Rennen, Sitzen, Fallen mit den Roblox-Standard-Animationen (R15). Anomalien: kein Atmen im Stehen/Sitzen, ruckartiges Gehen. Eingebaut in Passengers (alle Passagiere) und Npcs (Tankwart usw.). Noch in Studio prüfen: laufen die Animationen auf KI-Figuren und Klotzfiguren, sitzt die Figur richtig im Sitz, stört das Kopfzucken (Neck C0) nicht.
- **16.12.: Spiel gehört jetzt der Gruppe TheLongRide-Studio (920408312).** Nils lädt alle Blender-Modelle neu hoch: `tools/roblox/gruppe_upload.ps1` (Anleitung `docs/GRUPPE_UPLOAD.md`). `upload_assets.py` merkt sich den Besitzer und lädt Modelle eines anderen Besitzers automatisch neu hoch. Offen: prüfen, ob die KI-Figuren (Valentins Account) im Gruppen-Spiel noch laden.
- **16.12.: Umlaute.** Alle Spieltexte (String-Literale in `src/`) nutzen jetzt ä, ö, ü und ß statt ae/oe/ue/ss (214 Texte). Schlüssel wie Gestalt-Ids (`Doppelgaenger`, `Schlaefer`, `Fluesterer`) bleiben ASCII. Kommentare unverändert. Ab jetzt bitte direkt mit Umlauten schreiben.

- T-40 Stimmen: Englische Fassungen für Begrüßungen, Bitten und Fahrtsätze fehlen (englische Spieler hören bisher nur Mitnehmen/Stehenlassen). Tonhöhen ggf. nachjustieren (`PITCH_SCALE` in Voice.luau).
- T-41 KI-Figuren: Geh-, Sitz- und gebückte Alten-Animationen fehlen noch (generate_animation scheitert, weil Laufwerk C: beim Nutzer voll ist).
