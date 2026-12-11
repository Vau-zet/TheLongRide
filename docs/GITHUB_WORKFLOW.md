# So kommt die Arbeit von Claude auf GitHub (und zu allen anderen)

Kurz: Claude arbeitet in der Cloud an einer Kopie des Repos, speichert jeden
Schritt als Commit und lädt ihn auf GitHub hoch. Alle anderen holen sich den
Stand von dort.

## 1. Wo Claude arbeitet

- Claude Code läuft **in der Cloud** (claude.ai/code oder Claude-App), nicht auf
  deinem PC. Beim Start einer Sitzung wird das Repo
  `Vau-zet/TheLongRide` in einen Cloud-Container kopiert (geklont).
- Dort ändert Claude die Dateien, baut Blender-Modelle per Skript und prüft den
  Code auf Schreibfehler. Roblox Studio gibt es dort nicht. Deshalb ist nichts
  im Spiel getestet, bis es jemand in Studio ausprobiert.
- Der Container ist vorübergehend. Was nicht hochgeladen ist, geht verloren,
  wenn die Sitzung endet.

## 2. Wie Claude hochlädt

1. Claude arbeitet auf dem Branch **`claude/prototyp-wohnmobil`**, nicht direkt
   auf `main`.
2. Nach einer fertigen Aufgabe macht Claude einen **Commit** mit einer kurzen
   Beschreibung, was sich geändert hat.
3. Dann lädt Claude mit **`git push`** auf GitHub hoch.
4. Danach ist alles hier zu sehen:
   https://github.com/Vau-zet/TheLongRide/tree/claude/prototyp-wohnmobil

## 3. Was dafür einmal eingerichtet sein muss

Claude darf nur hochladen, wenn GitHub es erlaubt:

1. **Claude GitHub App installieren.** Das macht der Besitzer des Repos
   (Vau-zet): https://github.com/apps/claude/installations/select_target. Dort
   das Konto Vau-zet wählen und bei „Repository access“ **TheLongRide**
   auswählen.
2. **GitHub in claude.ai verbinden.** Das macht die Person, die mit Claude
   arbeitet: https://claude.ai/connect-github (oder unter Einstellungen →
   Connectors → GitHub neu verbinden).

Fehlt eines davon, lehnt GitHub das Hochladen ab (Fehler **403**). Die Arbeit
bleibt dann nur in der Cloud-Sitzung, bis der Zugriff steht.

## 4. Wie andere den Stand bekommen

**Mit Git:**

```bash
git clone https://github.com/Vau-zet/TheLongRide.git
cd TheLongRide
git checkout claude/prototyp-wohnmobil
# später neue Änderungen holen:
git pull
```

**Ohne Git:** Auf GitHub den Branch `claude/prototyp-wohnmobil` auswählen, dann
**Code → Download ZIP**.

Das Repo ist privat: Man braucht ein GitHub-Konto, das Vau-zet unter
**Settings → Collaborators** eingeladen hat.

## 5. Vom Repo ins Spiel

GitHub allein bringt nichts in Roblox. Dafür:

1. **Code:** Mit Rojo verbinden (`rojo serve`, dann in Studio im Rojo-Plugin
   auf **Connect** klicken). Siehe `README.md`.
2. **3D-Modelle:** Einmal von Hand in Studio importieren, siehe `docs/ASSETS.md`.
3. **Veröffentlichen:** In Studio **File → Publish to Roblox**.

## 6. Andere KI-Agenten (z. B. Freebuff)

- Sie lesen zuerst `AGENTS.md`. Dort stehen die Regeln für das Projekt.
- Sie laufen meist auf dem eigenen PC und benutzen dessen Git. Der PC muss also
  bei GitHub angemeldet sein (z. B. `gh auth login`), mit einem Konto, das ins
  Repo schreiben darf.
- Arbeiten Claude und ein anderer Agent gleichzeitig auf demselben Branch, vor
  jeder Arbeit `git pull` machen, sonst gibt es Konflikte. Besser: Jeder bekommt
  einen eigenen Branch und die Änderungen kommen per **Pull Request** zusammen.

## 7. Von Branch nach main

Wenn ein Stand in Studio getestet ist: Auf GitHub einen **Pull Request** von
`claude/prototyp-wohnmobil` nach `main` öffnen, ansehen und zusammenführen
(„Merge“). Claude kann den Pull Request auf Wunsch auch selbst anlegen.
