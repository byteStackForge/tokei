import XCTest
@testable import Tokei
import TokeiUpdateSecurity

final class PersonalReleaseMetadataTests: XCTestCase {
    func testPersonalIdentityAndIndependentVersion() {
        XCTAssertEqual(AppMetadata.displayName, "Tokei Pulse")
        XCTAssertEqual(AppMetadata.version, "1.0.11")
        XCTAssertEqual(Updater.releaseTag, AppMetadata.version)
        XCTAssertEqual(AppMetadata.syncedUpstreamVersion, "v1.0.69")
        XCTAssertEqual(AppMetadata.githubRepositorySlug, "byteStackForge/tokei")
        XCTAssertEqual(AppMetadata.giteeRepositorySlug, "Engineer-Shuaishuai/tokei")
    }

    func testReleaseAssetsUseTheSameNameOnBothPlatforms() {
        XCTAssertEqual(
            AppMetadata.githubDownloadURL(for: "1.0.11")?.absoluteString,
            "https://github.com/byteStackForge/tokei/releases/download/1.0.11/TokeiPulse-1.0.11.dmg"
        )
        XCTAssertEqual(
            AppMetadata.giteeDownloadURL(for: "1.0.11")?.absoluteString,
            "https://gitee.com/Engineer-Shuaishuai/tokei/releases/download/1.0.11/TokeiPulse-1.0.11.dmg"
        )
        XCTAssertEqual(
            AppMetadata.githubChecksumURL(for: "1.0.11")?.lastPathComponent,
            "TokeiPulse-1.0.11.dmg.sha256"
        )
        XCTAssertEqual(AppMetadata.skillURL.host, "raw.githubusercontent.com")
        XCTAssertTrue(AppMetadata.skillURL.path.contains("personal/dev"))
    }

    func testAutomaticCheckPreferenceReminderGateAndSkipVersion() throws {
        let suiteName = "AutomaticUpdatePreferenceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertTrue(Updater.automaticChecksEnabled(in: defaults))
        defaults.set(false, forKey: Updater.automaticChecksDefaultsKey)
        XCTAssertFalse(Updater.automaticChecksEnabled(in: defaults))
        defaults.set(true, forKey: Updater.automaticChecksDefaultsKey)
        XCTAssertTrue(Updater.automaticChecksEnabled(in: defaults))

        XCTAssertTrue(Updater.shouldPresentAutomaticReminder(
            for: "1.0.6",
            skippedVersion: nil,
            userInitiated: false,
            isLocalBuild: false,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldPresentAutomaticReminder(
            for: "1.0.6",
            skippedVersion: "1.0.6",
            userInitiated: false,
            isLocalBuild: false,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldPresentAutomaticReminder(
            for: "1.0.6",
            skippedVersion: nil,
            userInitiated: true,
            isLocalBuild: false,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldPresentAutomaticReminder(
            for: "1.0.6",
            skippedVersion: nil,
            userInitiated: false,
            isLocalBuild: true,
            enabled: true
        ))
        XCTAssertFalse(Updater.shouldPresentAutomaticReminder(
            for: "1.0.6",
            skippedVersion: nil,
            userInitiated: false,
            isLocalBuild: false,
            enabled: false
        ))

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(Updater.isAutomaticCheckDue(lastCheckDate: nil, now: now))
        XCTAssertFalse(Updater.isAutomaticCheckDue(
            lastCheckDate: now.addingTimeInterval(-3600),
            now: now
        ))
        XCTAssertTrue(Updater.isAutomaticCheckDue(
            lastCheckDate: now.addingTimeInterval(-Updater.automaticCheckInterval),
            now: now
        ))

        let updater = Updater(defaults: defaults)
        XCTAssertNil(Updater.skippedReleaseVersion(in: defaults))
        updater.skipVersion("1.0.6")
        XCTAssertEqual(Updater.skippedReleaseVersion(in: defaults), "1.0.6")
    }

    func testFullScreenActivityDetectionAndPostponedCheck() throws {
        let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let fullScreenWindow = FullScreenWindowInfo(
            ownerPID: 200,
            ownerName: "Keynote",
            layer: 0,
            alpha: 1,
            bounds: display
        )
        XCTAssertTrue(FullScreenActivity.isActive(
            windows: [fullScreenWindow],
            displayBounds: [display],
            ownPID: 100,
            frontmostPID: 200
        ))
        XCTAssertFalse(FullScreenActivity.isActive(
            windows: [fullScreenWindow],
            displayBounds: [display],
            ownPID: 100,
            frontmostPID: 300
        ))

        let suiteName = "FullScreenDeferralTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let updater = Updater(defaults: defaults)
        updater.isFullScreenActive = { true }
        updater.performAutomaticCheckIfDue()
        XCTAssertTrue(updater.didPostponeScheduledCheckForFullScreen)
        XCTAssertEqual(updater.state, .idle)
    }

    func testCancelDownloadWithoutPendingReleaseReturnsIdle() {
        let updater = Updater()
        updater.state = .downloading(0.5)
        updater.cancelDownload()
        XCTAssertEqual(updater.state, .idle)

        updater.cancelDownload()
        XCTAssertEqual(updater.state, .idle)
    }

    func testPreferredChannelSelectsGiteeFirstAndFallsBackToGitHub() throws {
        let digest = String(repeating: "a", count: 64)
        let giteeRelease = try XCTUnwrap(UpdateSecurity.validatedRelease(
            tag: "1.0.12",
            downloadURL: try XCTUnwrap(AppMetadata.giteeDownloadURL(for: "1.0.12")),
            sha256: digest
        ))
        let githubRelease = try XCTUnwrap(UpdateSecurity.validatedRelease(
            tag: "1.0.12",
            downloadURL: try XCTUnwrap(AppMetadata.githubDownloadURL(for: "1.0.12")),
            sha256: digest
        ))

        let bothHaveUpdate = [
            Updater.ChannelCheckStatus(channel: .gitee, release: giteeRelease, latestTag: "1.0.12", hasUpdate: true, errorMessage: nil),
            Updater.ChannelCheckStatus(channel: .github, release: githubRelease, latestTag: "1.0.12", hasUpdate: true, errorMessage: nil),
        ]
        XCTAssertEqual(Updater.preferredChannel(from: bothHaveUpdate), .gitee)

        let onlyGitHubHasUpdate = [
            Updater.ChannelCheckStatus(channel: .gitee, release: nil, latestTag: "1.0.11", hasUpdate: false, errorMessage: nil),
            Updater.ChannelCheckStatus(channel: .github, release: githubRelease, latestTag: "1.0.12", hasUpdate: true, errorMessage: nil),
        ]
        XCTAssertEqual(Updater.preferredChannel(from: onlyGitHubHasUpdate), .github)

        let noneHaveUpdate = [
            Updater.ChannelCheckStatus(channel: .gitee, release: nil, latestTag: "1.0.11", hasUpdate: false, errorMessage: nil),
            Updater.ChannelCheckStatus(channel: .github, release: nil, latestTag: "1.0.11", hasUpdate: false, errorMessage: nil),
        ]
        XCTAssertNil(Updater.preferredChannel(from: noneHaveUpdate))
    }
}
