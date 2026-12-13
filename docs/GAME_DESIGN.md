# Game-Design-Dokument: The Long Ride (Arbeitstitel „Horror Roadtrip“)

Stand: Phase 1 (Planung) und Beginn von Phase 2 (spielbarer Kern).

## 1. Kurzbeschreibung

Kooperatives Horror-Survival-Roadtrip-Spiel für 1 bis 4 Spieler in Roblox.
Die Gruppe reist in einem alten, begehbaren Wohnmobil durch eine
zusammenhängende, unheimliche Welt. Unterwegs stehen Fremde am Straßenrand.

**Kernfrage:** Wen lassen wir in unser Wohnmobil, und wem vertrauen wir nicht?

Ziel einer Runde: so lange wie möglich überleben und so weit wie möglich
reisen. Ein festes Reiseziel oder Ende ist bewusst **noch nicht** festgelegt
(siehe Abschnitt 9).

## 2. Spielablauf einer Runde

1. Alle Spieler erscheinen am Startplatz neben dem Wohnmobil.
2. Ein Spieler setzt sich ans Steuer, die anderen steigen ein oder laufen mit.
3. Unterwegs: Fremde ansprechen und entscheiden (mitnehmen / stehen lassen).
4. Mit dem verdienten Geld tanken und später Vorräte und Ersatzteile kaufen.
5. Ereignisse und gefährliche Passagiere bedrohen die Gruppe.
6. Stirbt ein Spieler, schaut er den anderen zu (keine Wiederbelebung).
7. Sind alle tot: Game Over mit Statistik, danach gemeinsam neue Runde.

## 3. Rollen (spontan, nicht fest)

| Rolle | Tätigkeit |
| --- | --- |
| Fahrer | Fährt, entscheidet über Anhalten |
| Beifahrer / Navigator | Hält Ausschau, liest Schilder |
| Versorger | Verwaltet Vorräte, kauft ein (ab Phase 3) |
| Mechaniker | Repariert Reifen und Motor (ab Phase 3) |

## 4. Wohnmobil

Echtes, begehbares Physik-Fahrzeug. Das Aussehen kommt aus einem detaillierten
Blender-Modell (siehe `docs/ASSETS.md`), Kollision und Physik aus einer
unsichtbaren Greybox. Inhalt: Fahrerkabine mit Lenkrad und
Armaturenbrett, Beifahrersitz, Sitzecke mit Tisch, Küche, Kühlschrank,
Schränke, Trennwand, Doppelbett, Fenster, Seitentür mit Stufen, Scheinwerfer
und Innenlicht.

Mechaniken nach Phasen:

| Mechanik | Phase | Stand |
| --- | --- | --- |
| Fahren, Lenken, Federung, Räder | 2 | Umgesetzt (ungetestet): Motor mit Drehmomentkurve, 4-Gang-Automatik, Rückwärtsgang, Bremsen, Handbremse, Motorbremse, Ackermann-Lenkung, Stabilisator |
| Tür öffnen/schließen | 2 | Umgesetzt (ungetestet) |
| Benzinverbrauch, Tankanzeige, Tanken | 2/3 | Umgesetzt (ungetestet) |
| Licht (Scheinwerfer, Innenlicht) | 2 | Scheinwerfer schaltbar (L), Brems- und Rückfahrlicht; Innenlicht schaltbar am Schalter neben der Tür (ungetestet) |
| Motorzustand, Schäden, optische Schäden | 3 | Offen |
| Reifenschaden, Reifenwechsel | 3 | Offen |
| Fenster öffnen | 3 | Umgesetzt (ungetestet): jede Seitenscheibe per Prompt öffnen und schließen, ohne Spiel-Effekt |
| Stauraum für Gegenstände | 3 | Offen |
| Verbesserungen | später | Offen |

## 5. Passagiere

> Neu (12.12.2026): 25 Figuren, jede als Mensch und als Anomalie. Merkmale, Gestalten und die Liste aller Figuren stehen in `docs/ANOMALIES.md`.

Typ wird pro Begegnung zufällig gewählt, nur der Server kennt ihn.
Spieler bekommen nur Sätze, Aussehen und Verhalten als Hinweise.

| Figur | Art | Verhalten | Hinweise |
| --- | --- | --- | --- |
| Anhalter (Mara, Jonas …) | Gut | Zahlt 40 $ bei Ankunft | Rucksack, dankbar |
| Mechanikerin/Mechaniker | Gut | Füllt beim Aussteigen 20 Liter nach | Mütze, redet über den Motor |
| Sanitäterin/Sanitäter | Gut | Heilt alle im Wohnmobil (alle 20 s +20) | Fragt nach Verletzten |
| Förster | Gut | Zahlt 60 $, erklärt die Kamera-Regel | Weiß viel über den Wald |
| Mann im Mantel | Zwielichtig | Zahlt 25 $ oder stiehlt Geld (50 %) | Fragt nach Geld |
| Schmuggler | Zwielichtig | Zahlt 60 $ oder klaut 15 Liter Sprit (60 %) | Hat es eilig, fragt nach dem Tank |
| Wanderer | Böse | Vorwarnung nach 35 s, Angriff 15 s später | Kein Gepäck, oft blass; Kamera: Arm fehlt, Augen leuchten oder Kopf verkehrt |
| Nachbarin/Nachbar | Böse | Vorwarnung nach 25 s | „Kennt“ euch angeblich; Kamera: schwarzer Schatten, schwebt oder zu lange Arme |
| Doppelgänger | Böse | Vorwarnung nach 40 s | Sieht aus und redet wie ein Anhalter; Kamera: kein Kopf, Grinsen oder ein ganz anderer Mensch |
| Hilfsbedürftig | Braucht Essen, Wasser, Schutz | – | Offen (Phase 3) |
| Übernatürlich | Getarnt, verändert sich | – | Offen (Phase 4) |

**Türkamera (wichtigste Erkennung):** Über der Tür des Wohnmobils hängt eine
Kamera. Ihr Bild sieht man auf zwei Monitoren (neben der Tür und am Armaturenbrett).
Menschen sehen auf der Kamera genauso aus wie durchs Fenster. Böse Wesen meist nicht
(in 90 % der Fälle, der Doppelgänger immer). Wer vergleicht, erkennt sie, bevor er die
Tür aufmacht. Das Bild rauscht und hat Störstreifen, damit man genau hinsehen muss.
Ein Zettel neben dem Monitor erklärt die Regel. Gegenbeispiel: Der alte Tankwart an
der letzten Tankstelle ist blass und unheimlich, auf der Kamera aber ganz normal.

**Leute an festen Orten:** Tankwarte an jeder Tankstelle, Mechaniker Brandt in der
Werkstatt (verkauft Reservekanister: 25 $ für 20 Liter). In der verlassenen Werkstatt
steht ein Mechaniker ohne Kopf (nur auf der Kamera) und verschwindet, wenn man
näherkommt. Dort klingelt auch eine Telefonzelle.

**Fairness-Regel:** Jede Gefahr hat eine Vorwarnung und eine Reaktionsmöglichkeit.
Gefährliche Passagiere können vor und während des Angriffs rausgeworfen werden
(Taste F gedrückt halten). Normale Passagiere nur bei stehendem Fahrzeug.

## 6. Geld und Überleben

- Gemeinsame Kasse, Start: 50 $. Nur der Server ändert sie.
- Einnahmen: Passagiere. Ausgaben: Benzin (1 $/Liter), später Essen, Teile, Medizin.
- Bedürfnisse (Phase 3): Hunger, Durst, Müdigkeit. Schlafen im Bett ist eine
  bewusste Entscheidung; nachts und an unsicheren Rastplätzen können
  Ereignisse auftreten.

## 7. Tod und Game Over

- Jeder Spieler kann sterben. Keine Wiederbelebung in derselben Runde.
- Tote Spieler schauen lebenden Mitreisenden zu.
- Erst wenn alle tot sind, endet die Runde für alle.
- Neue Runde startet, wenn alle anwesenden Spieler „bereit“ sind.
- Wer während einer laufenden Runde beitritt, steigt lebend ein.

## 8. Perspektive

Das Spiel läuft **immer in der Ego-Perspektive** (Entscheidung vom 10.12.2026,
ersetzt den ursprünglich geplanten Wechsel zu Third Person). Tote Spieler sehen
aus dem Kopf eines lebenden Mitreisenden zu. Bei offenen Dialogen wird die Maus
freigegeben.

Ausnahme (Wunsch vom 10.12.2026): Wer **fährt**, kann mit **V** auf eine
Verfolgerkamera hinter dem Wohnmobil umschalten (rechte Maustaste dreht die
Kamera). Beim Aussteigen oder Sterben springt die Kamera sofort zurück in die
Ego-Perspektive. Beifahrer und Mitfahrer bleiben immer in der Ego-Perspektive.

## 9. Offene Konzeptfragen (nicht eigenmächtig entscheiden)

- Gibt es ein Reiseziel / Ende? Vorschläge: „Die Küste“, ein Leuchtturm, oder
  endlos mit Highscore. Entscheidung durch das Team.
- Sollen Spieler Waffen oder nur Werkzeuge haben? (Bisher: keine Waffen.)
- Fortschritt zwischen Runden speichern (Freischaltungen) oder nicht?
