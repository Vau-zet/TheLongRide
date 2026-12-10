# 3D-Modelle: Blender → Roblox

Wohnmobil und Bäume werden **per Python-Skript in Blender** gebaut. So sind sie
reproduzierbar, versioniert und lassen sich durch Ändern des Skripts anpassen.

| Datei | Inhalt |
| --- | --- |
| `tools/blender/build_rv.py` | Wohnmobil: Karosserie, Alkoven, Motorhaube, Grill, Scheinwerfer, Spiegel, Wischer, Zierstreifen, Rost, Staukästen, Markise, Dachträger mit Gepäck, Klimaanlage, Leiter, Ersatzrad, Unterboden, Auspuff, Treppe, Tür, Räder mit Profil und Felgen, Innenraum (Armaturenbrett mit Instrumenten, Lenkrad, Schalthebel, Kapitänssitze, Sitzecke mit Tisch, Vorhänge, Küche mit Spüle, Herd und Töpfen, Kühlschrank, Schränke, Trennwand, Bett mit Decke und Kissen, Deckenlampen) |
| `tools/blender/build_trees.py` | 10 Bäume: 2 Fichten, 2 Kiefern, 2 Eichen, 2 Birken, 2 tote Bäume |
| `tools/blender/rbxlib.py` | Gemeinsame Helfer (Formen, Farben, Export, Vorschau) |
| `assets/RV.fbx` | Fertiges Wohnmobil (ca. 27 000 Dreiecke in 44 Teilen) |
| `assets/Trees/*.fbx` | Fertige Bäume (je 300 bis 5 500 Dreiecke) |
| `assets/previews/*.png` | Vorschaubilder |

## Neu erzeugen

Mit installiertem Blender (4.2 oder neuer):

```bash
blender -b -P tools/blender/build_rv.py -- assets
blender -b -P tools/blender/build_trees.py -- assets
```

Oder mit dem Python-Modul `bpy` (`pip install bpy`): `python tools/blender/build_rv.py assets`.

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
5. **Play** drücken. Im Output steht `Blender-Modell: true`.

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
- **Bäume:** Teile mit `Bark*` haben Kollision, `Leaves*` nicht. Jeder Baum wird
  zufällig gedreht und um ±20 % skaliert. Häufigkeit: Fichte 4, Kiefer 3,
  Birke 2, Eiche 2, tot 1.

## Grenzen

- Roblox erlaubt höchstens 20 000 Dreiecke pro MeshPart. Die Skripte prüfen das.
- Die Modelle haben Farben, aber keine Bild-Texturen (Low-Poly-Stil).
