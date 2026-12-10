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

| Ort | Position (Z) | Inhalt |
| --- | --- | --- |
| Startplatz | 0 bis +80 | Spawn, Schotterplatz, Laterne, Wegweiser, Wohnmobil |
| Bushaltestelle | −500 | Erste Begegnung, rechte Straßenseite |
| Rastplatz mit Tankstelle | −1200 | Zapfsäule (Tanken), Laden (Kulisse), zweite Begegnung |
| Straßensperre | −1900 | Ende des Prototyp-Abschnitts |

Wald: 320 Bäume mit festem Zufallswert (jede Runde gleich), Haltestelle und
Rastplatz bleiben frei.
