# MacWindow

Schlichtes, natives Fenster-Management für macOS in Swift — mit nahtlos aneinander angrenzenden Fenstern (ohne Abstand und ohne Überlappung) sowie genau einem konfigurierbaren Profil.

**Version:** `1.1.0` · **Autor:** Sebastian Schmidt ([MrGoldsmitt](https://mrgoldsmitt.work)) · **Lizenz:** CC BY-NC 4.0

---

## Funktionen

- **Reine Menüleisten-App** (`LSUIElement`, kein Dock-Symbol) mit nativer macOS-Oberfläche.
- **Drag-&-Drop-Layout-Leiste:** Beim Ziehen eines Fensters erscheint am oberen Rand des aktiven Bildschirms eine schwebende Layout-Leiste samt Live-Zielvorschau. Zum Ausrichten einfach auf die gewünschte Kachel ziehen und loslassen.
- **Menüleisten-Steuerung:** Alternativ jedes Layout direkt über das Menüleisten-Symbol auf das aktive Fenster anwenden.
- **Nahtlose Geometrie (0 px Abstand, 0 px Überlappung):** Alle Fenster schließen bündig ohne Lücken oder Überlappung direkt aneinander an.
- **Keine Tastenkürzel, kein Ballast:** Bewusst minimalistisch gehalten — ein einziges Profil zum Aktivieren, Deaktivieren und Sortieren der Layouts.
- **Multi-Monitor-fähig:** Exakte Koordinatenumrechnung zwischen AppKit- und macOS-Accessibility-Koordinaten sowie mehrstufige Größen-/Positionsanpassung für bildschirmübergreifendes Verschieben.

## Die 12 verfügbaren Layouts

1. **Linkes Drittel** — 1/3 links, volle Höhe
2. **Mittleres Drittel** — 1/3 Mitte, volle Höhe
3. **Rechtes Drittel** — 1/3 rechts, volle Höhe
4. **Links oben** — 1/4 oben links
5. **Rechts oben** — 1/4 oben rechts
6. **Links unten** — 1/4 unten links
7. **Rechts unten** — 1/4 unten rechts
8. **Ganzer Bildschirm** — voller sichtbarer Bereich (ohne Menüleiste/Dock)
9. **Obere Hälfte** — 1/2 oben, volle Breite
10. **Untere Hälfte** — 1/2 unten, volle Breite
11. **Linke Hälfte** — 1/2 links, volle Höhe
12. **Rechte Hälfte** — 1/2 rechts, volle Höhe

---

## Installation (DMG)

1. Lade die aktuelle `MacWindow-1.1.0.dmg` aus den [GitHub Releases](https://github.com/mrgoldsmitt/MacWindow/releases) herunter.
2. Öffne die `.dmg`-Datei und ziehe **MacWindow.app** in den Ordner **Programme** (`/Applications`).
3. Starte **MacWindow** (beim ersten Start ggf. über Rechtsklick → *Öffnen*, falls macOS auf das unsignierte Ad-hoc-Build hinweist).
4. Erteile einmalig die macOS-Berechtigung unter:
   **Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen → MacWindow aktivieren**.

---

## Aus dem Quellcode bauen & DMG erzeugen

Voraussetzung: macOS 13+ und Xcode / Swift Command Line Tools (`swift` 5.9+).

```bash
# Tests ausführen
swift test

# Native .app und .dmg erstellen (Ergebnis in build/MacWindow.app und dist/MacWindow-1.1.0.dmg)
./scripts/build_dmg.sh
```

---

## Version & Changelog

- Aktuelle Version: [`VERSION`](VERSION) (`1.1.0`)
- Änderungshistorie: [`CHANGELOG.md`](CHANGELOG.md)

## Autor & Impressum

- **Sebastian Schmidt** (MrGoldsmitt)
- Website: [https://mrgoldsmitt.work](https://mrgoldsmitt.work)
- Telegram: [@MrGoldsmitt](https://t.me/MrGoldsmitt)
- GitHub: [@mrgoldsmitt](https://github.com/mrgoldsmitt)
- Vollständiges Impressum: [`IMPRESSUM.md`](IMPRESSUM.md)

## Lizenz

Veröffentlicht unter **CC BY-NC 4.0** (Creative Commons Namensnennung – Nicht-kommerziell 4.0 International).  
Kopieren und Abändern unter Nennung des Autors gestattet; keine kommerzielle Nutzung. Siehe [`LICENSE`](LICENSE).
