import Foundation

public struct ChangelogEntry: Identifiable, Equatable, Sendable {
    public let version: String
    public let date: String
    public let items: [String]

    public var id: String { version }

    public init(version: String, date: String, items: [String]) {
        self.version = version
        self.date = date
        self.items = items
    }
}

/// Central version, author, license, changelog, and imprint metadata for MacWindow.
public enum AppMetadata {
    public static let appName = "MacWindow"
    public static let bundleIdentifier = "work.mrgoldsmitt.MacWindow"
    public static let version = "1.4.0"
    public static let buildNumber = "5"
    public static let releaseDate = "2026-12-12"

    public static let authorName = "Sebastian Schmidt"
    public static let brandName = "MrGoldsmitt"
    public static let telegramHandle = "@MrGoldsmitt"
    public static let telegramURL = URL(string: "https://t.me/MrGoldsmitt")!
    public static let githubHandle = "@mrgoldsmitt"
    public static let githubURL = URL(string: "https://github.com/mrgoldsmitt")!
    public static let repositoryURL = URL(string: "https://github.com/mrgoldsmitt/MacWindow")!
    public static let websiteURL = URL(string: "https://mrgoldsmitt.work")!

    public static let licenseName = "CC BY-NC 4.0"
    public static let licenseTitle = "Creative Commons Namensnennung – Nicht-kommerziell 4.0 International"
    public static let licenseSummary = "Kopieren und Abändern unter Nennung des Autors (Sebastian Schmidt / MrGoldsmitt) erlaubt. Keine kommerzielle Nutzung."
    public static let licenseURL = URL(string: "https://creativecommons.org/licenses/by-nc/4.0/")!
    public static let copyrightNotice = "© 2026 Sebastian Schmidt (MrGoldsmitt)"

    public static let changelog: [ChangelogEntry] = [
        ChangelogEntry(
            version: "1.4.0",
            date: "2026-12-12",
            items: [
                "Neuer Schalter in „Profil einrichten“: „Beim Anmelden starten“ (macOS Autostart über ServiceManagement)."
            ]
        ),
        ChangelogEntry(
            version: "1.3.0",
            date: "2026-12-12",
            items: [
                "Neuer Schalter in „Profil einrichten“: „Bezeichnungen in der Leiste anzeigen“ (ein-/ausschaltbar).",
                "Wenn die Bezeichnungen ausgeblendet sind, werden die Vorschaubilder in der schwebenden Layout-Leiste vergrößert und mittig dargestellt."
            ]
        ),
        ChangelogEntry(
            version: "1.2.0",
            date: "2026-12-12",
            items: [
                "Drag-Erkennung grundlegend verbessert: Live-Erkennung gezogener Fenster über CGWindowList + passives/aktives Event-Tap und Maus-Polling wie bei Mosaic.",
                "Schwebende Layout-Leiste schließt nun direkt am oberen Bildschirmrand unter der Menüleiste an (inkl. Fitts's-Law-Trefferzone bis ganz oben).",
                "Multi-Monitor-Überlappungen behoben: Menüleisten-Höhe wird auch auf Zweitmonitoren exakt berücksichtigt; zweiter Verifikationsschritt + Mindestgrößen-Korrektur verhindert Überlappungen bei Apps wie Microsoft Word."
            ]
        ),
        ChangelogEntry(
            version: "1.1.0",
            date: "2026-12-12",
            items: [
                "Neue Layouts hinzugefügt: Linke Hälfte (1/2 links · volle Höhe) und Rechte Hälfte (1/2 rechts · volle Höhe).",
                "Das Profil umfasst nun 12 nahtlos aneinander angrenzende Layouts (0 px Abstand, 0 px Überlappung)."
            ]
        ),
        ChangelogEntry(
            version: "1.0.0",
            date: "2026-12-12",
            items: [
                "Initiale Veröffentlichung von MacWindow als native Swift-Menüleisten-App.",
                "Ein konfigurierbares Profil mit 10 nahtlos aneinander angrenzenden Layouts (0 px Abstand, 0 px Überlappung): 3 gleiche vertikale Teile, 4 Quadranten, Ganzer Bildschirm, Obere/Untere Hälfte.",
                "Schwebende Drag-&-Drop-Layout-Leiste mit Live-Zielvorschau beim Ziehen von Fenstern.",
                "Direkte Layout-Auswahl über das Menüleisten-Symbol sowie Multi-Monitor-Unterstützung.",
                "Integriertes Impressum, Versionierung, Changelog und DMG-Installer."
            ]
        )
    ]
}
