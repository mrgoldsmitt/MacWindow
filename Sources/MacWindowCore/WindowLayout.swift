import CoreGraphics
import Foundation

/// All window placement layouts supported in MacWindow's single configurable profile.
public enum WindowLayout: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case leftThird
    case centerThird
    case rightThird
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case fullScreen
    case topHalf
    case bottomHalf
    case leftHalf
    case rightHalf

    public var id: String { rawValue }

    /// Default ordering for the profile.
    public static let defaultOrder: [WindowLayout] = [
        .leftThird,
        .centerThird,
        .rightThird,
        .topLeft,
        .topRight,
        .bottomLeft,
        .bottomRight,
        .fullScreen,
        .topHalf,
        .bottomHalf,
        .leftHalf,
        .rightHalf
    ]

    /// Full German display name used in menus and settings.
    public var displayName: String {
        switch self {
        case .leftThird: return "Linkes Drittel"
        case .centerThird: return "Mittleres Drittel"
        case .rightThird: return "Rechtes Drittel"
        case .topLeft: return "Links oben"
        case .topRight: return "Rechts oben"
        case .bottomLeft: return "Links unten"
        case .bottomRight: return "Rechts unten"
        case .fullScreen: return "Ganzer Bildschirm"
        case .topHalf: return "Obere Hälfte"
        case .bottomHalf: return "Untere Hälfte"
        case .leftHalf: return "Linke Hälfte"
        case .rightHalf: return "Rechte Hälfte"
        }
    }

    /// Compact German label displayed inside the floating drag-overlay bar.
    public var shortLabel: String {
        switch self {
        case .leftThird: return "1/3 Links"
        case .centerThird: return "1/3 Mitte"
        case .rightThird: return "1/3 Rechts"
        case .topLeft: return "Links oben"
        case .topRight: return "Rechts oben"
        case .bottomLeft: return "Links unten"
        case .bottomRight: return "Rechts unten"
        case .fullScreen: return "Vollbild"
        case .topHalf: return "Oben 1/2"
        case .bottomHalf: return "Unten 1/2"
        case .leftHalf: return "Links 1/2"
        case .rightHalf: return "Rechts 1/2"
        }
    }

    /// Descriptive subtitle shown in the profile configuration list.
    public var subtitle: String {
        switch self {
        case .leftThird: return "1/3 links · volle Höhe"
        case .centerThird: return "1/3 Mitte · volle Höhe"
        case .rightThird: return "1/3 rechts · volle Höhe"
        case .topLeft: return "1/4 oben links"
        case .topRight: return "1/4 oben rechts"
        case .bottomLeft: return "1/4 unten links"
        case .bottomRight: return "1/4 unten rechts"
        case .fullScreen: return "Voller sichtbarer Bereich"
        case .topHalf: return "1/2 oben · volle Breite"
        case .bottomHalf: return "1/2 unten · volle Breite"
        case .leftHalf: return "1/2 links · volle Höhe"
        case .rightHalf: return "1/2 rechts · volle Höhe"
        }
    }

    /// Normalized rectangle in `[0, 1] x [0, 1]` using top-left origin coordinates
    /// for rendering crisp miniature wireframe icons.
    public var normalizedTopLeftRect: CGRect {
        switch self {
        case .leftThird:
            return CGRect(x: 0.0, y: 0.0, width: 1.0 / 3.0, height: 1.0)
        case .centerThird:
            return CGRect(x: 1.0 / 3.0, y: 0.0, width: 1.0 / 3.0, height: 1.0)
        case .rightThird:
            return CGRect(x: 2.0 / 3.0, y: 0.0, width: 1.0 / 3.0, height: 1.0)
        case .topLeft:
            return CGRect(x: 0.0, y: 0.0, width: 0.5, height: 0.5)
        case .topRight:
            return CGRect(x: 0.5, y: 0.0, width: 0.5, height: 0.5)
        case .bottomLeft:
            return CGRect(x: 0.0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight:
            return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .fullScreen:
            return CGRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0)
        case .topHalf:
            return CGRect(x: 0.0, y: 0.0, width: 1.0, height: 0.5)
        case .bottomHalf:
            return CGRect(x: 0.0, y: 0.5, width: 1.0, height: 0.5)
        case .leftHalf:
            return CGRect(x: 0.0, y: 0.0, width: 0.5, height: 1.0)
        case .rightHalf:
            return CGRect(x: 0.5, y: 0.0, width: 0.5, height: 1.0)
        }
    }
}
