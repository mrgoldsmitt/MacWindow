import Foundation
import XCTest
@testable import MacWindowCore

final class ProfileConfigurationTests: XCTestCase {
    func testDefaultProfileContainsAllTwelveLayoutsEnabled() {
        let profile = ProfileConfiguration.defaultProfile
        XCTAssertEqual(profile.items.count, 12)
        XCTAssertEqual(profile.enabledLayouts, WindowLayout.defaultOrder)
    }

    func testLegacyTenLayoutProfileAutomaticallyMigratesNewLayouts() throws {
        let legacyLayouts: [WindowLayout] = [
            .leftThird, .centerThird, .rightThird,
            .topLeft, .topRight, .bottomLeft, .bottomRight,
            .fullScreen, .topHalf, .bottomHalf
        ]
        let legacyPayload = ["items": legacyLayouts.map { ["layout": $0.rawValue, "isEnabled": true] }]
        let data = try JSONEncoder().encode(
            ProfileConfiguration(items: legacyLayouts.map { ProfileItem(layout: $0, isEnabled: true) })
        )
        _ = legacyPayload

        // Strip leftHalf and rightHalf from raw JSON to simulate a v1.0.0 saved profile.
        let jsonObject = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let rawItems = (jsonObject["items"] as! [[String: Any]]).filter {
            let layout = $0["layout"] as? String
            return layout != WindowLayout.leftHalf.rawValue && layout != WindowLayout.rightHalf.rawValue
        }
        let legacyData = try JSONSerialization.data(withJSONObject: ["items": rawItems])

        let decoded = try JSONDecoder().decode(ProfileConfiguration.self, from: legacyData)
        XCTAssertEqual(decoded.items.count, 12)
        XCTAssertTrue(decoded.enabledLayouts.contains(.leftHalf))
        XCTAssertTrue(decoded.enabledLayouts.contains(.rightHalf))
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
        XCTAssertTrue(store.configuration.showOverlayLabels)
        store.setEnabled(false, for: .fullScreen)
        store.moveUp(.bottomHalf)
        store.setShowOverlayLabels(false)

        let reloaded = ProfileStore(userDefaults: defaults)
        XCTAssertEqual(reloaded.configuration, store.configuration)
        XCTAssertFalse(reloaded.configuration.enabledLayouts.contains(.fullScreen))
        XCTAssertFalse(reloaded.configuration.showOverlayLabels)

        reloaded.resetToDefaults()
        XCTAssertEqual(reloaded.configuration, .defaultProfile)
        XCTAssertTrue(reloaded.configuration.showOverlayLabels)
    }

    func testLegacyProfileWithoutShowOverlayLabelsDefaultsToTrue() throws {
        let raw = ["items": [["layout": "leftThird", "isEnabled": true]]]
        let data = try JSONSerialization.data(withJSONObject: raw)
        let decoded = try JSONDecoder().decode(ProfileConfiguration.self, from: data)
        XCTAssertTrue(decoded.showOverlayLabels)
    }
}
