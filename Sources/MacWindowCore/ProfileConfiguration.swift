import Combine
import Foundation

/// One layout entry inside MacWindow's single configurable profile.
public struct ProfileItem: Codable, Equatable, Identifiable, Sendable {
    public let layout: WindowLayout
    public var isEnabled: Bool

    public var id: WindowLayout { layout }

    public init(layout: WindowLayout, isEnabled: Bool = true) {
        self.layout = layout
        self.isEnabled = isEnabled
    }
}

/// The single profile storing layout ordering, visibility, and overlay label preference.
public struct ProfileConfiguration: Codable, Equatable, Sendable {
    public var items: [ProfileItem]
    public var showOverlayLabels: Bool

    public init(items: [ProfileItem], showOverlayLabels: Bool = true) {
        self.items = Self.normalized(items)
        self.showOverlayLabels = showOverlayLabels
    }

    public static var defaultProfile: ProfileConfiguration {
        ProfileConfiguration(
            items: WindowLayout.defaultOrder.map { ProfileItem(layout: $0, isEnabled: true) },
            showOverlayLabels: true
        )
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try container.decode([ProfileItem].self, forKey: .items)
        self.items = Self.normalized(decoded)
        self.showOverlayLabels = try container.decodeIfPresent(Bool.self, forKey: .showOverlayLabels) ?? true
    }

    /// Ordered list of layouts currently enabled in the profile.
    public var enabledLayouts: [WindowLayout] {
        items.filter(\.isEnabled).map(\.layout)
    }

    /// Toggles `layout`, ensuring at least one layout always remains enabled.
    @discardableResult
    public mutating func setEnabled(_ enabled: Bool, for layout: WindowLayout) -> Bool {
        guard let index = items.firstIndex(where: { $0.layout == layout }) else {
            return false
        }
        if !enabled {
            let enabledCount = items.reduce(0) { $0 + ($1.isEnabled ? 1 : 0) }
            if enabledCount <= 1 && items[index].isEnabled {
                return false
            }
        }
        items[index].isEnabled = enabled
        return true
    }

    /// Moves an item from `sourceIndex` to `destinationIndex` (SwiftUI/IndexSet style).
    public mutating func moveItem(from sourceIndex: Int, to destinationIndex: Int) {
        guard items.indices.contains(sourceIndex),
              destinationIndex >= 0,
              destinationIndex <= items.count,
              sourceIndex != destinationIndex else {
            return
        }
        let item = items.remove(at: sourceIndex)
        let targetIndex = destinationIndex > sourceIndex ? destinationIndex - 1 : destinationIndex
        items.insert(item, at: targetIndex)
    }

    /// Moves a layout one step earlier in the profile list.
    public mutating func moveUp(_ layout: WindowLayout) {
        guard let index = items.firstIndex(where: { $0.layout == layout }), index > 0 else {
            return
        }
        items.swapAt(index, index - 1)
    }

    /// Moves a layout one step later in the profile list.
    public mutating func moveDown(_ layout: WindowLayout) {
        guard let index = items.firstIndex(where: { $0.layout == layout }), index < items.count - 1 else {
            return
        }
        items.swapAt(index, index + 1)
    }

    private static func normalized(_ rawItems: [ProfileItem]) -> [ProfileItem] {
        var seen = Set<WindowLayout>()
        var result: [ProfileItem] = []

        for item in rawItems where !seen.contains(item.layout) {
            seen.insert(item.layout)
            result.append(item)
        }

        for layout in WindowLayout.defaultOrder where !seen.contains(layout) {
            seen.insert(layout)
            result.append(ProfileItem(layout: layout, isEnabled: true))
        }

        if !result.contains(where: \.isEnabled), let first = result.indices.first {
            result[first].isEnabled = true
        }

        return result
    }
}

/// Observable store persisting the single profile configuration in `UserDefaults`.
public final class ProfileStore: ObservableObject {
    public static let storageKey = "work.mrgoldsmitt.MacWindow.profile.v1"

    @Published public var configuration: ProfileConfiguration {
        didSet {
            save()
        }
    }

    private let userDefaults: UserDefaults
    private let key: String

    public init(userDefaults: UserDefaults = .standard, key: String = ProfileStore.storageKey) {
        self.userDefaults = userDefaults
        self.key = key
        if let data = userDefaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(ProfileConfiguration.self, from: data) {
            self.configuration = decoded
        } else {
            self.configuration = .defaultProfile
        }
    }

    public func setEnabled(_ enabled: Bool, for layout: WindowLayout) {
        var copy = configuration
        if copy.setEnabled(enabled, for: layout) {
            configuration = copy
        }
    }

    public func moveUp(_ layout: WindowLayout) {
        var copy = configuration
        copy.moveUp(layout)
        configuration = copy
    }

    public func moveDown(_ layout: WindowLayout) {
        var copy = configuration
        copy.moveDown(layout)
        configuration = copy
    }

    public func setShowOverlayLabels(_ show: Bool) {
        guard configuration.showOverlayLabels != show else { return }
        var copy = configuration
        copy.showOverlayLabels = show
        configuration = copy
    }

    public func resetToDefaults() {
        configuration = .defaultProfile
    }

    private func save() {
        guard let encoded = try? JSONEncoder().encode(configuration) else {
            return
        }
        userDefaults.set(encoded, forKey: key)
    }
}
