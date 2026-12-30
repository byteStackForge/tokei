import XCTest
@testable import Tokei

final class PersonalReleaseMetadataTests: XCTestCase {
    func testPersonalIdentityAndIndependentVersion() {
        XCTAssertEqual(AppMetadata.displayName, "Tokei Pulse")
        XCTAssertEqual(AppMetadata.version, "1.0.4")
        XCTAssertEqual(Updater.releaseTag, AppMetadata.version)
        XCTAssertEqual(AppMetadata.syncedUpstreamVersion, "v1.0.68")
        XCTAssertEqual(AppMetadata.githubRepositorySlug, "byteStackForge/tokei")
        XCTAssertEqual(AppMetadata.giteeRepositorySlug, "Engineer-Shuaishuai/tokei")
    }

    func testReleaseAssetsUseTheSameNameOnBothPlatforms() {
        XCTAssertEqual(
            AppMetadata.githubDownloadURL(for: "1.0.4")?.absoluteString,
            "https://github.com/byteStackForge/tokei/releases/download/1.0.4/TokeiPulse-1.0.4.dmg"
        )
        XCTAssertEqual(
            AppMetadata.giteeDownloadURL(for: "1.0.4")?.absoluteString,
            "https://gitee.com/Engineer-Shuaishuai/tokei/releases/download/1.0.4/TokeiPulse-1.0.4.dmg"
        )
        XCTAssertEqual(
            AppMetadata.githubChecksumURL(for: "1.0.4")?.lastPathComponent,
            "TokeiPulse-1.0.4.dmg.sha256"
        )
        XCTAssertEqual(AppMetadata.skillURL.host, "raw.githubusercontent.com")
        XCTAssertTrue(AppMetadata.skillURL.path.contains("personal/dev"))
    }

    func testAutomaticUpdatePreferenceAndInstallGate() throws {
        let suiteName = "AutomaticUpdatePreferenceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertFalse(Updater.automaticUpdatesEnabled(in: defaults))
        defaults.set(true, forKey: Updater.automaticUpdateDefaultsKey)
        XCTAssertTrue(Updater.automaticUpdatesEnabled(in: defaults))

        XCTAssertTrue(Updater.shouldInstallAutomatically(
            userInitiated: false,
            isLocalBuild: false,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldInstallAutomatically(
            userInitiated: true,
            isLocalBuild: false,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldInstallAutomatically(
            userInitiated: false,
            isLocalBuild: true,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldInstallAutomatically(
            userInitiated: false,
            isLocalBuild: false,
            enabled: false
        ))
    }

    func testCancelDownloadWithoutPendingReleaseReturnsIdle() {
        let updater = Updater()
        updater.state = .downloading(0.5)
        updater.cancelDownload()
        XCTAssertEqual(updater.state, .idle)

        updater.cancelDownload()
        XCTAssertEqual(updater.state, .idle)
    }
}
