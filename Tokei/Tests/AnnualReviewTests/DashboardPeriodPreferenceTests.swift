import XCTest
@testable import Tokei

final class DashboardPeriodPreferenceTests: XCTestCase {
    func testPersistedSelectionSurvivesViewRecreation() throws {
        let suiteName = "DashboardPeriodPreferenceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(WrappedPeriod.week.rawValue, forKey: WrappedPeriod.defaultsKey)
        let restoredRawValue = defaults.string(forKey: WrappedPeriod.defaultsKey)
        XCTAssertEqual(WrappedPeriod.resolved(rawValue: restoredRawValue), .week)

        defaults.set(WrappedPeriod.month.rawValue, forKey: WrappedPeriod.defaultsKey)
        XCTAssertEqual(
            WrappedPeriod.resolved(rawValue: defaults.string(forKey: WrappedPeriod.defaultsKey)),
            .month
        )
    }

    func testMissingOrInvalidSelectionFallsBackToAll() {
        XCTAssertEqual(WrappedPeriod.resolved(rawValue: nil), .all)
        XCTAssertEqual(WrappedPeriod.resolved(rawValue: "invalid"), .all)
        for period in WrappedPeriod.allCases {
            XCTAssertEqual(WrappedPeriod.resolved(rawValue: period.rawValue), period)
        }
    }
}
