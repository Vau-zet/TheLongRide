# Passagiere und Anomalien

Stand: 12.12.2026 · zuständig: Valentin (mit Claude) · Branch `claude/anomalien`

> **Achtung, Spoiler.** Diese Datei verrät, wer wer ist. Nur für Entwickler.

## Idee in einem Satz

Am Straßenrand stehen 25 Figuren. Jede gibt es zweimal: **als Mensch** und **als
Anomalie**, die genau gleich aussieht und gleich heißt. Die Spieler müssen an
kleinen Merkmalen erkennen, wen sie vor sich haben.

## Grundregel für die Spieler

> **Ein komisches Detail kann Zufall sein. Zwei sind keiner.**

- Echte Menschen haben **höchstens eine** harmlose Eigenart.
- Anomalien haben **immer mindestens zwei** Merkmale: genau **einen sicheren
  Beweis** und **ein bis zwei weiche Zeichen**. Manchmal kommt noch eine harmlose
  Eigenart dazu, damit man nicht nur danach gehen kann.
- Das Handbuch im Spiel (Taste **H**) erklärt die Regeln. Freundliche Figuren
  (Försterin Haas, Jonas, Dr. Lenz, Hannes, Kalle …) geben unterwegs Tipps.

## Merkmale (`src/server/Anomalies/Tells.luau`)

| Merkmal | Art | Wie es aussieht |
| --- | --- | --- |
| `Camera` | sicher | Auf der Türkamera anders als durchs Fenster (siehe Kamera-Merkmale) |
| `NoShadow` | sicher | Wirft bei Tageslicht keinen Schatten. Wird nur tagsüber gewürfelt, weil Scheinwerfer und Lampen aus Leistungsgründen keine Schatten werfen |
| `KnowsNames` | sicher | Begrüßt den Spieler mit Namen, nennt euch auch während der Fahrt beim Namen |
| `HeadTwitch` | weich | Kopf zuckt ruckartig zur Seite (Nacken-Motor), in der Unruhe-Phase öfter. Ab der Unruhe zucken alle Anomalien ab und zu |
| `GlowEyes` | weich | Augen leuchten schwach grünlich (wie Tieraugen im Licht) |
| `Staring` | weich | Steht stocksteif und dreht sich immer zum Wohnmobil |
| `NoBreath` | weich | Kein Atem in der Kälte. Menschen atmen nachts und bei Regen sichtbar |
| `Flies` | weich | Fliegen schwirren um den Kopf |
| `WrongTime` | weich | „Guten Morgen“ mitten in der Nacht, „Gute Nacht“ am Tag |
| `Echo` | weich | Sagt Sätze doppelt, Wort für Wort |
| `WrongName` | weich | Stellt sich mit einem anderen Namen vor, als über dem Kopf steht |
| `Flicker` | weich | Lampen in der Nähe flackern (auch die Scheinwerfer) |
| `Returns` | weich | Wer sie stehen lässt, trifft sie weiter vorne wieder („Da seid ihr ja wieder.“) |
| `Pale`, `Wet`, `Barefoot`, `Dirty`, `Nervous` | harmlos | Haben auch Menschen (falsche Fährten) |

Menschen stellen sich manchmal (30 %) mit ihrem richtigen Namen vor, damit „stellt
sich vor“ allein kein Hinweis ist.

### Kamera-Merkmale (`src/server/Builders/Characters.luau`)

Nur auf der Türkamera sichtbar. Ist `Camera` der Beweis, bekommt die Anomalie ein
oder zwei davon aus ihrer Liste:

`Eyes` (rote, leuchtende Augen) · `BlackEyes` · `BloodTears` · `Grin` · `Faceless` ·
`NoArm` · `NoHead` · `HeadBackwards` · `Turned` (steht mit dem Rücken zur Kamera) ·
`Tall` (langer Hals) · `LongArms` · `Floating` · `Silhouette` · `Stranger` (ganz
anderer Mensch) · `Jitter` (zittert wie ein Störsignal) · `TwitchHead` (Kopf zuckt
ständig, nur auf dem Bildschirm). `Jitter` und `TwitchHead` rechnet der Client in
`DoorCam.luau`.

## Was passiert, wenn man eine Anomalie mitnimmt (`src/server/Anomalies/Gestalten.luau`)

Die Mitfahrt läuft in Stufen:

1. **Ruhig:** redet normal (mit seinen Merkmalen). Anomalien zahlen nie.
2. **Unruhe:** erste Vorwarnung im Chat. Jetzt rauswerfen (anhalten, **F** halten)!
3. **Wirkung:** die Gestalt richtet Schaden an (siehe Tabelle).
4. **Ausbruch:** greift an. Wer sie nicht in 6 s rauswirft, verliert die Runde
   („Anomalie mitgenommen: Mara war ein Doppelgaenger.“).

| Gestalt | Unruhe / Wirkung / Ausbruch (s) | Was sie tut |
| --- | --- | --- |
| Doppelgänger | 35 / – / 50 | Kopiert einen Menschen perfekt, greift früh an |
| Zehrer | 20 / 40 / 240 | Hunger + Durst doppelt so schnell, alle 35 s verschwindet Essen/Wasser. Vorräte leer = Ausbruch |
| Schläfer | 30 / 50 / – | Macht alle müde. Wer sich 4 s auf einen Sitz setzt (ausruht), wird angegriffen |
| Klette | 25 / 60 / 210 | Greift in die Kasse. Nach dem Rauswurf sitzt sie 10 s später wieder da. Nur in der Nähe einer Tankstelle wird man sie los |
| Irrlicht | 20 / 40 / 200 | Licht flackert, alle 30 s: Sprit weg, Scheinwerfer aus oder Strecke springt zurück |
| Saboteur | 25 / 45 / 220 | Alle 35 s: Motor −12 % oder ein Platten |
| Blutsauger | 20 / 35 / 200 | Alle 25 s −12 Leben beim Schwächsten im Wohnmobil |
| Flüsterer | 15 / 30 / 230 | Flüstert einzelnen Spielern Lügen über die anderen zu, macht müde |

Alle Zahlen stehen in `Config.Anomaly`.

**Wie oft?** `Config.Anomaly.Chance` = 30 % pro Figur, nachts × 1,6 (≈ 48 %).
Dieselbe Figur steht nie zweimal gleichzeitig an der Strecke, und die letzten acht
werden möglichst nicht wiederholt.

## Die 25 Figuren

| # | Name | Mensch | Perk | $ | Anomalie | Erkennungszeichen | Kamera |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Mara | Anhalterin | – | 40 | Doppelgänger | Kopfzucken | Eyes, Grin, NoHead |
| 2 | Jonas | Student | – | 35 | Flüsterer | Echo | Faceless, TwitchHead, BlackEyes |
| 3 | Rosi | Mechanikerin | Sprit + Motor | 10 | Saboteur | Starrt | LongArms, Eyes |
| 4 | Dr. Lenz | Arzt | Heilen | 20 | Blutsauger | Kein Atem | BloodTears, Grin |
| 5 | Försterin Haas | Försterin | – | 60 | Irrlicht | Flackern | Floating, Silhouette |
| 6 | Oma Hilde | Rentnerin | Essen | 15 | Zehrer | Falsche Uhrzeit | Grin, LongArms, BlackEyes |
| 7 | Pfarrer Brandt | Pfarrer | – | 25 | Klette | Kommt wieder | HeadBackwards, Silhouette |
| 8 | Kalle | Lkw-Fahrer | – | 50 | Schläfer | Leuchtende Augen | Eyes, Tall |
| 9 | Elif | Fotografin | – | 35 | Doppelgänger | Kopfzucken, falscher Name | Stranger, Jitter |
| 10 | Tobias | Feuerwehrmann | – | 45 | Irrlicht | Flackern, Fliegen | Silhouette, NoArm |
| 11 | Greta | Bäuerin | Essen | 15 | Zehrer | Fliegen | Grin, Eyes |
| 12 | Herr Kowalski | Jäger | – | 40 | Blutsauger | Leuchtende Augen, starrt | Eyes, Floating |
| 13 | Ayla | Sanitäterin | Heilen | 20 | Schläfer | Kein Atem | BlackEyes, TwitchHead |
| 14 | Bernd | Tankwart | Sprit + Motor | 10 | Saboteur | Falsche Uhrzeit | NoHead, Jitter |
| 15 | Lena | Musikerin | – | 30 | Flüsterer | Echo, Kopfzucken | Grin, Faceless |
| 16 | Hannes | Postbote | – | 35 | Klette | Starrt | LongArms, Turned |
| 17 | Svea | Läuferin | – | 25 | Doppelgänger | Kein Atem | Turned, Eyes |
| 18 | Matteo | Koch | Essen | 20 | Zehrer | Starrt | Grin, BloodTears |
| 19 | Ines | Polizistin | – | 50 | Flüsterer | Falscher Name | Stranger, HeadBackwards |
| 20 | Herr Wendt | zwielichtig (Geld) | – | 25 | Klette | Leuchtende Augen | Silhouette, Tall |
| 21 | Dima | zwielichtig (Sprit) | – | 60 | Irrlicht | Echo | Jitter, NoArm |
| 22 | Lore | zwielichtig (Geld) | – | 30 | Flüsterer | Falsche Uhrzeit | Eyes, Floating |
| 23 | Rocco | zwielichtig (Geld) | – | 40 | Saboteur | Kopfzucken | Grin, TwitchHead |
| 24 | Frau Roth | zwielichtig (Sprit) | – | 50 | Blutsauger | Echo, starrt | BlackEyes, LongArms |
| 25 | Kai | zwielichtig (Geld) | – | 45 | Schläfer | Flackern | NoHead, Eyes |

Perk „Essen“ (neu): legt beim Aussteigen 1 Essen + 1 Wasser in den Kühlschrank.

Zu jedem Weich-Erkennungszeichen kommen per Zufall noch ein sicherer Beweis und
eventuell ein weiteres weiches Zeichen dazu. Mara ist also nicht jedes Mal gleich zu
erkennen, zuckt aber als Anomalie immer mit dem Kopf.

## Statistik

Am Rundenende zeigt der Game-Over-Bildschirm: Anomalien stehen gelassen,
mitgenommen, rausgeworfen (Attribute `AnomaliesAvoided`, `AnomaliesBoarded`,
`AnomaliesRemoved` an `ReplicatedStorage.GameState`).

## Neue Figur hinzufügen

1. In `src/shared/PassengerTypes.luau` einen Block kopieren, `Id` muss eindeutig sein.
2. `Look` festlegen (Mensch und Anomalie teilen es), `Anomaly.Gestalt` wählen.
3. `Signature` aus den weichen Merkmalen, `CameraTells` aus den Kamera-Merkmalen.
4. Tabelle hier ergänzen.

## Ideen für später

- Echte Sounds: Kopfzucken knackt, Flüsterer hörbar nur für einen Spieler, Atemgeräusch.
- Animationen: Anomalien gehen ruckartiger, Kopf folgt dem Spieler beim Laufen.
- Mehr Gestalten: „Rufer“ lockt nachts Wesen an (Verbindung zu `Siege.luau`).
- Spiegel im Wohnmobil, in dem Anomalien fehlen.
