import Foundation
import XCTest
@testable import MacWindowCore

final class ProfileConfigurationTests: XCTestCase {
    func testDefaultProfileContainsAllTenLayoutsEnabled() {
        let profile = ProfileConfiguration.defaultProfile
        XCTAssertEqual(profile.items.count, 10)
        XCTAssertEqual(profile.enabledLayouts, WindowLayout.defaultOrder)
    }

    func testCannotDisableLastEnabledLayout() {
        var profile = ProfileConfiguration.defaultProfile
        let allLayouts = WindowLayout.defaultOrder

        for layout in allLayouts.dropLast() {
            XCTAssertTrue(profile.setEnabled(false, for: layout))
        }
        XCTAssertEqual(profile.enabledLayouts, [allLayouts.last!])

        // Attempting to disable the final layout must be rejected.
        XCTAssertFalse(profile.setEnabled(false, for: allLayouts.last!))
        XCTAssertEqual(profile.enabledLayouts, [allLayouts.last!])
    }

    func testMoveUpAndDownUpdatesOrder() {
        var profile = ProfileConfiguration.defaultProfile
        profile.moveUp(.centerThird)
        XCTAssertEqual(profile.items[0].layout, .centerThird)
        XCTAssertEqual(profile.items[1].layout, .leftThird)

        profile.moveDown(.centerThird)
        XCTAssertEqual(profile.items[0].layout, .leftThird)
        XCTAssertEqual(profile.items[1].layout, .centerThird)
    }

    func testProfileStorePersistsAndRestoresConfiguration() {
        let suiteName = "work.mrgoldsmitt.MacWindow.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ProfileStore(userDefaults: defaults)
        store.setEnabled(false, for: .fullScreen)
        store.moveUp(.bottomHalf)

        let reloaded = ProfileStore(userDefaults: defaults)
        XCTAssertEqual(reloaded.configuration, store.configuration)
        XCTAssertFalse(reloaded.configuration.enabledLayouts.contains(.fullScreen))

        reloaded.resetToDefaults()
        XCTAssertEqual(reloaded.configuration, .defaultProfile)
    }
}
