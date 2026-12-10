# Fehler und Aufgaben

Format: ID · Titel · Priorität (hoch/mittel/niedrig) · Status · zuständig

## Offene Risiken (noch nicht getestet, bitte zuerst prüfen)

### T-01 · Gesamter Code ungetestet · hoch · offen · beide
- **Beschreibung:** Der Prototyp wurde ohne Roblox Studio geschrieben. Es kann
  Tippfehler, Laufzeitfehler oder falsche Werte geben.
- **Prüfen:** Output-Fenster in Studio nach Fehlern durchsuchen und hier eintragen.

### T-02 · Fahrtrichtung der Räder · hoch · offen · Claude
- **Betroffen:** `Vehicle.luau` (drive), `Config.Vehicle.DriveSign`
- **Reproduktion:** Fahrersitz, W drücken.
- **Erwartet:** Wohnmobil fährt vorwärts. **Falls rückwärts:** `DriveSign = -1` setzen.

### T-03 · Lenkrichtung · mittel · offen · Claude
- **Betroffen:** `Vehicle.luau` (steerAngle)
- **Reproduktion:** Während der Fahrt D drücken. Erwartet: Kurve nach rechts.
  Falls verkehrt: Vorzeichen bei `steerAngle` umdrehen.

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

## Aufgaben

| ID | Aufgabe | Priorität | Status | Zuständig |
| --- | --- | --- | --- | --- |
| A-01 | Studio-Test nach Testplan in PROJECT_STATUS.md | hoch | offen | beide |
| A-02 | `MaxPlayers = 4` in den Spieleinstellungen setzen | hoch | offen | Besitzer des Spiels |
| A-03 | Blender-Modelle importieren (`docs/ASSETS.md`) | hoch | offen | Entwickler 2 |
| A-04 | Sounds: Motor, Wald, Passagiere | mittel | offen | Entwickler 2 |
| A-05 | Phase 3: Inventar und Vorräte | mittel | offen | Claude |
| A-06 | Licht-Schalter im Wohnmobil | niedrig | offen | Claude |
