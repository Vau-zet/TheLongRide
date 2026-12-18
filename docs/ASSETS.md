# 3D-Modelle: Blender → Roblox

Wohnmobil und Bäume werden **per Python-Skript in Blender** gebaut. So sind sie
reproduzierbar, versioniert und lassen sich durch Ändern des Skripts anpassen.

| Datei | Inhalt |
| --- | --- |
| `tools/blender/build_rv.py` | Wohnmobil: Karosserie, Alkoven, Motorhaube, Grill, Scheinwerfer, Spiegel, Wischer, Zierstreifen, Rost, Staukästen, Markise, Dachträger mit Gepäck, Klimaanlage, Leiter, Ersatzrad, Unterboden, Auspuff, Treppe, Tür, Räder mit Profil und Felgen, Innenraum (Armaturenbrett mit Instrumenten, Lenkrad, Schalthebel, Kapitänssitze, Sitzecke mit Tisch, Vorhänge, Küche mit Spüle, Herd und Töpfen, Kühlschrank, Schränke, Trennwand, Bett mit Decke und Kissen, Deckenlampen) |
| `tools/blender/build_trees.py` | 33 Objekte für den Wald: je 3 Fichten, Kiefern, Birken, Tannen und verbrannte Bäume; je 2 Eichen, Ahorne (Herbstlaub), Trauerweiden, Pappeln und tote Bäume; 3 Sträucher (teils mit Beeren), 3 Felsen mit Moos, 2 umgestürzte Stämme mit Baumstumpf |
| `tools/blender/rbxlib.py` | Gemeinsame Helfer (Formen, Farben, Export, Vorschau) |
| `assets/RV.fbx` | Fertiges Wohnmobil (ca. 27 000 Dreiecke in 44 Teilen) |
| `assets/Trees/*.fbx` | Fertige Bäume und Kleinteile (je 100 bis 6 500 Dreiecke) |
| `assets/previews/*.png` | Vorschaubilder |

## Neu erzeugen

Mit installiertem Blender (4.2 oder neuer):

```bash
blender -b -P tools/blender/build_rv.py -- assets
blender -b -P tools/blender/build_trees.py -- assets
blender -b -P tools/blender/build_props.py -- assets
```

Oder mit dem Python-Modul `bpy` (`pip install bpy`): `python tools/blender/build_rv.py assets`.

## Automatisch: einmal hochladen, dann lädt das Spiel selbst

Der Server holt die Modelle beim Start von Roblox (`AssetLoader`, per
`InsertService:LoadAsset`). Dafür müssen sie einmal hochgeladen werden, mit dem
Skript `tools/roblox/upload_assets.py` über die Roblox Open Cloud API:

1. create.roblox.com → **Open Cloud → API Keys → Create**, Berechtigung **Assets**
   (Read und Write). Den Schlüssel nie in Chat oder Git schreiben.
2. Auf dem eigenen PC (Python 3 reicht): `ROBLOX_API_KEY` und `ROBLOX_USER_ID`
   (oder `ROBLOX_GROUP_ID`) als Umgebungsvariablen setzen.
3. `python3 tools/roblox/upload_assets.py` (mit `--dry-run` erst nur ansehen).
4. `src/shared/ModelIds.luau` und `assets/asset_ids.json` committen und pushen.
   Ab jetzt bringt `rojo serve` die IDs nach Studio und das Spiel lädt die Modelle.

Der Besitzer der Modelle muss derselbe sein wie der Besitzer des Spiels. Nach
Änderungen an den Blender-Skripten das Skript einfach noch einmal ausführen:
Es lädt nur geänderte Dateien hoch. **Nicht getestet** gegen die echte API und in
Studio. Falls Roblox den Upload ablehnt oder die Teilnamen anders ankommen,
bleibt der manuelle Weg unten.

## Kommen die Modelle automatisch nach Studio?

**Nein.** Rojo (und damit GitHub) bringt nur den Code nach Studio. Rojo kann
`.fbx`-Dateien nicht übertragen, nur `.rbxm`/`.rbxmx`. Außerdem müssen Meshes auf
das Roblox-Konto hochgeladen werden, das geht nur über den Import in Studio. Nach
`rojo serve` ist also der Code da, die Modelle nicht. Das Spiel läuft trotzdem und
nimmt bis dahin einfache Blöcke (`Blender-Modell: false` im Output).

**Schnellster Weg (einmalig, ca. 2 Minuten):**

1. Studio: **Home → Import 3D**, alle `.fbx` aus `assets/` auf einmal wählen
   (`RV.fbx`, alle in `Trees/`, alle in `Props/`) und importieren.
2. **Ansicht → Command Bar**, den Inhalt von `tools/studio/OrganizeImports.luau`
   hineinkopieren, Enter. Das Skript legt `ServerStorage → Assets → Trees/Props`
   an, schiebt jedes Modell an die richtige Stelle und meldet, was fehlt.
3. Play drücken: im Output muss `Blender-Modell: true` stehen.

Das Skript wurde noch nicht in Studio getestet. Falls der Importer die Modelle
anders benennt oder in einen Ordner legt, meldet es „Fehlt noch“. Dann von Hand
verschieben (Abschnitt unten).

## Import in Roblox Studio

Das muss ein Mensch in Studio machen, weil die Meshes dabei auf das
Roblox-Konto hochgeladen werden.

1. In Studio: **Home → Import 3D** (3D-Importer), `assets/RV.fbx` wählen.
2. Einstellungen: alles Standard lassen. Wichtig ist nur, dass die Teilnamen
   erhalten bleiben (z. B. `Body_Paint`, `Marker_Origin`).
3. Das importierte Modell im Explorer nach **ServerStorage → Assets** schieben
   (Ordner `Assets` anlegen, falls er fehlt) und in **`RV`** umbenennen.
4. Für jede Datei in `assets/Trees/` dasselbe: importieren und als Modell
   nach **ServerStorage → Assets → Trees** schieben. Name bleibt z. B. `Oak_A`.
   Wichtig ist nur der Teil vor dem Unterstrich (`Oak`, `Fir`, `Rock` …):
   Er bestimmt, in welcher Region das Objekt wächst. Man muss nicht alle
   33 importieren; fehlende Arten werden übersprungen.
5. Für jede Datei in `assets/Props/` (`Sedan`, `Wreck`, `GasPump`, `BusStop`,
   `Workshop`, `Trailer`, `Camp`, `HuntingStand`, `PowerPole`, `PhoneBooth`, `Bridge`, `Pursuer`, `House_A`, `House_B`, `House_Ruin`, `Church`, `Boat`,
   `Canister`) dasselbe nach **ServerStorage → Assets → Props**. Der Name muss genau so
   bleiben. Fehlt eines, baut das Spiel an der Stelle die alte Graubox.
6. **Play** drücken. Im Output steht `Blender-Modell: true`.

Fehlen die Modelle, nutzt das Spiel automatisch die einfachen Greybox-Formen.

## Wie der Code die Modelle benutzt

- **Wohnmobil:** Das Modell ist nur die sichtbare Hülle. Kollision und Physik
  bleiben bei der unsichtbaren Greybox (`RVBuilder.luau`). Der Code richtet das
  Modell über die Teile `Marker_Origin`, `Marker_Front` und `Marker_Right` aus
  und skaliert es passend. Darum ist die Import-Einstellung für Maßstab und
  Achsen egal. Die Marker werden danach gelöscht.
- **Räder** (`WheelTire_*`, `WheelRim_*`) hängen an den Physik-Rädern und drehen sich mit.
- **Tür** (`Door_*`) verschwindet beim Öffnen und erscheint beim Schließen.
- **Scheinwerfer:** Die Lichtquellen wandern an `Marker_HeadlightL/R`.
- **Farben und Materialien** setzt `src/shared/AssetLook.luau` anhand der Namen.
  Neue Teilgruppe in Blender = neuer Eintrag in `AssetLook.luau` und in `COLORS`
  in `rbxlib.py`.
- **Bäume und Kleinteile:** `Leaves*`, `Moss`, `Berry` und `Ember` haben keine
  Kollision, Stämme und Felsen schon. Jedes Objekt wird zufällig gedreht und
  zwischen 80 und 125 % skaliert. Welche Arten wie oft vorkommen, steht je
  Region in `src/shared/Regions.luau`.

## Grenzen

- Roblox erlaubt höchstens 20 000 Dreiecke pro MeshPart. Die Skripte prüfen das.
- Die Modelle haben Farben, aber keine Bild-Texturen (Low-Poly-Stil).
- Trees neu: Beech, Larch, Cypress, Sapling, Stump, Grass, Fern, Flowers (A–D)
