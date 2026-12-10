# Kartenplan

Grundsatz: Die Geografie ist fest und nachvollziehbar. Pro Runde ändern sich
nur Passagiere, Gegenstände, kleinere Ereignisse und Gefahren.

## Gesamtkarte (Ziel, Phase 4)

```text
                         [Leuchtturm / Küste ?]   <- mögliches Ende, offen
                                   |
                         (Tunnel durch den Berg)
                                   |
   [Verlassene Stadt] ---- B9 ---- [Industriegebiet] ---- [Abgelegene Werkstatt]
            |                              |
       (Nebelmoor)                  Tankstelle "Ost"
            |                              |
   [Kleines Dorf Hollen] ------- B4 ------ +
            |
     Rastplatz "Am Forst"  (Tankstelle + Laden)        <- im Prototyp gebaut
            |
     Nordstraße (Wald beidseitig)                       <- im Prototyp gebaut
            |
     Bushaltestelle (erste Begegnung)                  <- im Prototyp gebaut
            |
     [Startplatz]                                       <- im Prototyp gebaut
```

Regeln für den Ausbau:

- Tankstellen nur an Hauptstraßen (B4, B9, Nordstraße), Abstand etwa 1 bis 1,5 km.
- Zwischen Siedlungen liegen Wald, Felder oder Moor, keine zufälligen Häuser.
- Jede Abzweigung hat ein Schild, damit die Gruppe planen kann.
- Jedes Gebiet hat eigene Beleuchtung, eigenen Nebel und eigene Geräusche.

## Prototyp-Abschnitt (jetzt im Code, `World.luau`)

Die Straße verläuft nach Norden (−Z). 1 Stud ≈ 0,28 m.

Die Strecke ist 6 km lang (ca. 1,7 km echte Länge bei 1 Stud ≈ 0,28 m) und
führt durch sechs Regionen. Jede hat eigenen Boden, eigene Bäume und eigenen
Nebel (`src/shared/Regions.luau`). Beim Betreten erscheint der Name groß im
Bild, und Nebel und Farben blenden in 6 Sekunden um.

| Region | Z von bis | Bäume und Besonderes |
| --- | --- | --- |
| Dunkelwald | +200 bis −1000 | Fichten, Tannen, dichter Nadelwald |
| Birkenhain | −1000 bis −2000 | Birken, Pappeln, Sträucher, heller |
| Herbstwald | −2000 bis −3000 | Ahorn mit Herbstlaub, Eichen, Stämme |
| Moor | −3000 bis −4000 | Trauerweiden, tote Bäume, Pfützen, dichter grüner Nebel |
| Brandgebiet | −4000 bis −5000 | Verbrannte Bäume, Rauch, einzelne Glutfeuer |
| Kiefernhöhen | −5000 bis −6000 | Kiefern, viele Felsen, kühles Licht |

| Ort | Position (Z) | Inhalt |
| --- | --- | --- |
| Startplatz | 0 bis +80 | Spawn, Schotterplatz, Laterne, Wegweiser, Wohnmobil |
| Bushaltestelle | −500 | Begegnung 1 |
| Rastplatz „Am Forst“ | −1200 | Tankstelle, Laden (Kulisse), Begegnung 2 |
| Autopanne | −2600 | Auto mit offener Haube und Warnblinker, Begegnung 3 |
| Verlassene Tankstelle | −3800 | Tanken möglich, flackerndes Licht, vernagelter Laden, Begegnung 4 |
| Autowrack | −4600 | Ausgebranntes Auto mit Rauch, Begegnung 5 |
| Straßensperre | −6000 | Ende des Abschnitts |

Vegetation: etwa 1 900 Objekte mit festem Zufallswert (jede Runde gleich).
Haltepunkte, Rastplätze und Startplatz bleiben frei. Straße mit Randlinien,
Schotterstreifen und Leitpfosten.

Benzin: 6 000 Studs kosten etwa 72 Liter. Mit 60 Litern Start muss die Gruppe
an einer der beiden Tankstellen tanken.
