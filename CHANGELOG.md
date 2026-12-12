# Changelog

Alle wesentlichen Änderungen an **MacWindow** werden in dieser Datei dokumentiert.
Das Format basiert auf [Keep a Changelog](https://keepachangelog.com/de/1.0.0/),
und dieses Projekt folgt [Semantic Versioning](https://semver.org/lang/de/).

## [1.4.0] - 2026-12-12

### Hinzugefügt
- Toggle **„Beim Anmelden starten“** in *Profil einrichten* ergänzt (macOS Autostart über `SMAppService.mainApp`).

## [1.3.0] - 2026-12-12

### Hinzugefügt
- Toggle **„Bezeichnungen in der Leiste anzeigen“** in *Profil einrichten* ergänzt. Bei deaktivierter Option blendet die schwebende Layout-Leiste die Textbezeichnungen aus und stellt die Vorschaubilder entsprechend größer und zentriert dar.

## [1.2.0] - 2026-12-12

### Behoben & Verbessert
- **Drag-&-Drop-Leiste am oberen Rand:** Fensterziehen wird nun über `NSWindow.windowNumber(at:)`, `CGWindowListCopyWindowInfo` und `.defaultTap` `CGEventTap` inkl. aktivem Polling zuverlässig erkannt; die Leiste dockt bündig unter der Menüleiste an (inkl. Trefferzone bis zur oberen Bildschirmkante).
- **Überlappungsfreie Ausrichtung auf Multi-Monitor-Setups & Office/Electron-Apps:** Menüleisten-Abzug auf Zweitmonitoren korrigiert sowie 2-Pass-Verifikation und Mindestgrößen-Ausrichtung ergänzt, damit Fenster ohne Überlappung sauber aneinandergrenzen.

## [1.1.0] - 2026-12-12

### Hinzugefügt
- Neue Fenster-Layouts **Linke Hälfte** (1/2 links, volle Höhe) und **Rechte Hälfte** (1/2 rechts, volle Höhe) ohne Abstand und ohne Überlappung (insgesamt nun 12 Layouts im Profil).

## [1.0.0] - 2026-12-12

### Hinzugefügt
- Native macOS-Menüleisten-App (`LSUIElement`) in Swift (AppKit, SwiftUI, ApplicationServices, CoreGraphics).
- Ein konfigurierbares Profil mit allen 10 nahtlos aneinander angrenzenden Fenster-Layouts (0 px Abstand, 0 px Überlappung):
  - **Linkes Drittel**, **Mittleres Drittel**, **Rechtes Drittel** (3 gleiche vertikale Teile)
  - **Links oben**, **Rechts oben**, **Links unten**, **Rechts unten** (4 Quadranten)
  - **Ganzer Bildschirm**
  - **Obere Hälfte**, **Untere Hälfte**
- Automatische Drag-Erkennung beim Verschieben von Fenstern mit schwebender Layout-Leiste und Live-Zielvorschau.
- Direkte Layout-Auswahl über das Menüleisten-Symbol für das aktive Fenster.
- Profil-Editor zum Ein-/Ausschalten und Umsortieren der Layouts sowie Zurücksetzen auf Standard.
- Vollständige Multi-Monitor-Unterstützung inklusive mehrstufiger Positionierungs-/Größenanpassung für Apps mit Größenbeschränkungen.
- Integrierte Ansicht für Version, Changelog, Autor und Impressum sowie Lizenzhinweise (CC BY-NC 4.0).
- Native Build- und DMG-Paketierungsskripte (`scripts/build_app.sh`, `scripts/build_dmg.sh`).
