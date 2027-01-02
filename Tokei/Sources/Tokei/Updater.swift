import Foundation
import AppKit
import TokeiUpdateSecurity

final class Updater: NSObject, ObservableObject, URLSessionDownloadDelegate {
    enum ReleaseChannel: String, Equatable, CaseIterable, Identifiable {
        case gitee
        case github

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .gitee: return L("Gitee 国内镜像")
            case .github: return "GitHub"
            }
        }
    }

    struct ChannelCheckStatus: Equatable, Identifiable {
        let channel: ReleaseChannel
        let release: UpdateRelease?
        let latestTag: String?
        let hasUpdate: Bool
        let errorMessage: String?

        var id: ReleaseChannel { channel }
    }

    enum State: Equatable {
        case idle, checking, upToDate, available(String, URL, String), downloading(Double), installing, failed(String)
        static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.checking, .checking), (.upToDate, .upToDate), (.installing, .installing): return true
            case (.available(let a, let urlA, _), .available(let b, let urlB, _)): return a == b && urlA == urlB
            case (.downloading(let a), .downloading(let b)): return a == b
            case (.failed(let a), .failed(let b)): return a == b
            default: return false
            }
        }
    }

    static let releaseTag = AppMetadata.version
    static let automaticChecksDefaultsKey = "automaticallyChecksForUpdates"
    static let lastAutomaticCheckDefaultsKey = "lastAutomaticUpdateCheckDate"
    static let skippedReleaseVersionDefaultsKey = "skippedReleaseVersion"
    static let isLocalBuild = Bundle.main.object(forInfoDictionaryKey: "TokeiLocalBuild") as? Bool ?? false
    static let automaticCheckInterval: TimeInterval = 24 * 60 * 60
    static let automaticCheckPollInterval: TimeInterval = 60 * 60
    static let startupAutomaticCheckDelay: TimeInterval = 20
    @Published var state: State = .idle
    @Published private(set) var automaticallyChecksForUpdates: Bool = true
    @Published private(set) var channelStatuses: [ChannelCheckStatus] = []
    @Published var selectedChannel: ReleaseChannel = .gitee

    private enum MetadataStage {
        case githubWeb, githubAPI, giteeAPI

        var url: URL {
            switch self {
            case .githubWeb: return AppMetadata.githubLatestWebURL
            case .githubAPI: return AppMetadata.githubLatestAPIURL
            case .giteeAPI: return AppMetadata.giteeLatestAPIURL
            }
        }
    }

    private var downloadTask: URLSessionDownloadTask?
    private var checksumTaskIdentifiers = Set<Int>()
    private var expectedSHA256: String?
    private var availableRelease: UpdateRelease?
    private var downloadCandidates: [URL] = []
    private var activeCheckGeneration = 0
    private(set) var lastCheckUserInitiated = false
    private var automaticChecksStarted = false
    private var startupAutomaticCheckWorkItem: DispatchWorkItem?
    private var automaticCheckTimer: Timer?
    private var fullScreenMonitor: FullScreenActivityMonitor?
    private(set) var didPostponeScheduledCheckForFullScreen = false
    private(set) var didPostponeAutomaticReminderForFullScreen = false
    private let defaults: UserDefaults

    var isFullScreenActive: () -> Bool = { FullScreenActivity.isActive() }
    var onAutomaticUpdateAvailable: ((UpdateRelease) -> Void)?

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    static let shared = Updater()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.automaticallyChecksForUpdates = Self.automaticChecksEnabled(in: defaults)
        super.init()
        self.onAutomaticUpdateAvailable = { _ in
            Task { @MainActor in
                UpdateReminderWindowController.shared.presentAutomaticReminder()
            }
        }
    }

    static func automaticChecksEnabled(in defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: automaticChecksDefaultsKey) == nil {
            return true
        }
        return defaults.bool(forKey: automaticChecksDefaultsKey)
    }

    static func skippedReleaseVersion(in defaults: UserDefaults = .standard) -> String? {
        let raw = defaults.string(forKey: skippedReleaseVersionDefaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (raw?.isEmpty == false) ? raw : nil
    }

    static func isAutomaticCheckDue(
        lastCheckDate: Date?,
        now: Date = Date(),
        interval: TimeInterval = automaticCheckInterval
    ) -> Bool {
        guard let lastCheckDate else { return true }
        return now.timeIntervalSince(lastCheckDate) >= interval
    }

    static func shouldPresentAutomaticReminder(
        for releaseTag: String,
        skippedVersion: String?,
        userInitiated: Bool,
        isLocalBuild: Bool,
        enabled: Bool
    ) -> Bool {
        guard enabled, !userInitiated, !isLocalBuild else { return false }
        return skippedVersion != releaseTag
    }

    func setAutomaticChecksEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.automaticChecksDefaultsKey)
        automaticallyChecksForUpdates = enabled
        if !enabled {
            didPostponeScheduledCheckForFullScreen = false
            didPostponeAutomaticReminderForFullScreen = false
        }
        if automaticChecksStarted {
            configureAutomaticCheckSchedule()
        }
    }

    func skipVersion(_ tag: String) {
        defaults.set(tag, forKey: Self.skippedReleaseVersionDefaultsKey)
        didPostponeAutomaticReminderForFullScreen = false
    }

    func startAutomaticChecks() {
        guard !Self.isLocalBuild else { return }
        automaticChecksStarted = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.startFullScreenMonitorIfNeeded()
        }
        configureAutomaticCheckSchedule()
    }

    @MainActor
    private func startFullScreenMonitorIfNeeded() {
        guard fullScreenMonitor == nil else { return }
        let monitor = FullScreenActivityMonitor(
            probe: { [weak self] in self?.isFullScreenActive() ?? false }
        )
        monitor.onExitFullScreen = { [weak self] in
            self?.resumePostponedAutomaticUpdateWork()
        }
        monitor.start()
        fullScreenMonitor = monitor
    }

    private func configureAutomaticCheckSchedule() {
        startupAutomaticCheckWorkItem?.cancel()
        startupAutomaticCheckWorkItem = nil
        automaticCheckTimer?.invalidate()
        automaticCheckTimer = nil
        guard automaticallyChecksForUpdates, !Self.isLocalBuild else { return }

        let workItem = DispatchWorkItem { [weak self] in
            self?.performAutomaticCheckIfDue()
        }
        startupAutomaticCheckWorkItem = workItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Self.startupAutomaticCheckDelay,
            execute: workItem
        )

        let timer = Timer(timeInterval: Self.automaticCheckPollInterval, repeats: true) { [weak self] _ in
            self?.performAutomaticCheckIfDue()
        }
        timer.tolerance = 300
        RunLoop.main.add(timer, forMode: .common)
        automaticCheckTimer = timer
    }

    func performAutomaticCheckIfDue(now: Date = Date()) {
        guard automaticallyChecksForUpdates, !Self.isLocalBuild else { return }
        let lastCheck = defaults.object(forKey: Self.lastAutomaticCheckDefaultsKey) as? Date
        guard Self.isAutomaticCheckDue(lastCheckDate: lastCheck, now: now) else { return }
        if isFullScreenActive() {
            didPostponeScheduledCheckForFullScreen = true
            return
        }
        didPostponeScheduledCheckForFullScreen = false
        checkForUpdate(userInitiated: false)
    }

    func resumePostponedAutomaticUpdateWork(now: Date = Date()) {
        guard automaticallyChecksForUpdates, !Self.isLocalBuild, !isFullScreenActive() else { return }
        if didPostponeAutomaticReminderForFullScreen {
            didPostponeAutomaticReminderForFullScreen = false
            if let release = availableRelease,
               Self.skippedReleaseVersion(in: defaults) != release.tag {
                onAutomaticUpdateAvailable?(release)
                return
            }
        }
        if didPostponeScheduledCheckForFullScreen {
            didPostponeScheduledCheckForFullScreen = false
            performAutomaticCheckIfDue(now: now)
        }
    }

    static func preferredChannel(from statuses: [ChannelCheckStatus]) -> ReleaseChannel? {
        if statuses.first(where: { $0.channel == .gitee })?.hasUpdate == true {
            return .gitee
        }
        if statuses.first(where: { $0.channel == .github })?.hasUpdate == true {
            return .github
        }
        return nil
    }

    func status(for channel: ReleaseChannel) -> ChannelCheckStatus? {
        channelStatuses.first(where: { $0.channel == channel })
    }

    func selectChannel(_ channel: ReleaseChannel) {
        guard let target = status(for: channel),
              target.hasUpdate,
              let release = target.release else { return }
        selectedChannel = channel
        availableRelease = release
        if case .available = state {
            state = .available(release.tag, release.downloadURL, release.sha256)
        }
    }

    /// 自动检查（启动、定时）跳过本地验证包：它可能含有尚未发布的修复，不能被线上旧代码悄悄替换。
    /// 用户在设置里手动点「检查更新」时照常检查；查到新版也要再点一次「升级」才会安装。
    func checkForUpdate(userInitiated: Bool = false) {
        guard userInitiated || !Self.isLocalBuild else { return }
        if !userInitiated, !automaticallyChecksForUpdates { return }
        guard state == .idle || state == .upToDate || {
            if case .failed = state { return true }; return false
        }() else { return }
        lastCheckUserInitiated = userInitiated
        state = .checking
        availableRelease = nil
        downloadCandidates = []
        channelStatuses = []
        selectedChannel = .gitee
        activeCheckGeneration += 1
        let generation = activeCheckGeneration

        let group = DispatchGroup()
        var giteeStatus: ChannelCheckStatus?
        var githubStatus: ChannelCheckStatus?

        group.enter()
        probeGiteeChannel { status in
            giteeStatus = status
            group.leave()
        }

        group.enter()
        probeGitHubChannel { status in
            githubStatus = status
            group.leave()
        }

        group.notify(queue: .main) { [weak self] in
            guard let self, self.activeCheckGeneration == generation else { return }
            let statuses = [
                giteeStatus ?? ChannelCheckStatus(channel: .gitee, release: nil, latestTag: nil, hasUpdate: false, errorMessage: L("网络不可用")),
                githubStatus ?? ChannelCheckStatus(channel: .github, release: nil, latestTag: nil, hasUpdate: false, errorMessage: L("网络不可用")),
            ]
            self.finishDualChannelCheck(statuses: statuses)
        }
    }

    private func finishDualChannelCheck(statuses: [ChannelCheckStatus]) {
        channelStatuses = statuses
        if let preferred = Self.preferredChannel(from: statuses),
           let activeStatus = statuses.first(where: { $0.channel == preferred }),
           let release = activeStatus.release {
            selectedChannel = preferred
            availableRelease = release
            state = .available(release.tag, release.downloadURL, release.sha256)
            if !lastCheckUserInitiated {
                defaults.set(Date(), forKey: Self.lastAutomaticCheckDefaultsKey)
            }
            if Self.shouldPresentAutomaticReminder(
                for: release.tag,
                skippedVersion: Self.skippedReleaseVersion(in: defaults),
                userInitiated: lastCheckUserInitiated,
                isLocalBuild: Self.isLocalBuild,
                enabled: automaticallyChecksForUpdates
            ) {
                if isFullScreenActive() {
                    didPostponeAutomaticReminderForFullScreen = true
                } else {
                    onAutomaticUpdateAvailable?(release)
                }
            }
            return
        }

        if statuses.contains(where: { $0.latestTag != nil && $0.errorMessage == nil }) {
            if !lastCheckUserInitiated {
                defaults.set(Date(), forKey: Self.lastAutomaticCheckDefaultsKey)
            }
            setTransientState(.upToDate, delay: 3)
            return
        }

        if statuses.contains(where: { $0.latestTag != nil && $0.errorMessage != nil }) {
            setTransientState(.failed(L("更新信息不完整")), delay: 5)
            return
        }

        setTransientState(.failed(L("网络不可用")), delay: 5)
    }

    private func probeGiteeChannel(completion: @escaping (ChannelCheckStatus) -> Void) {
        let apiURL = MetadataStage.giteeAPI.url
        guard UpdateSecurity.isAllowedMetadataURL(apiURL) else {
            completion(ChannelCheckStatus(channel: .gitee, release: nil, latestTag: nil, hasUpdate: false, errorMessage: L("地址无效")))
            return
        }
        var req = URLRequest(url: apiURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(AppMetadata.displayName, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let http = response as? HTTPURLResponse,
                      (200..<400).contains(http.statusCode),
                      let responseURL = http.url,
                      UpdateSecurity.isAllowedMetadataURL(responseURL),
                      let data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = UpdateSecurity.releaseTag(from: json) else {
                    let msg = (response as? HTTPURLResponse).map { "HTTP \($0.statusCode)" }
                        ?? error?.localizedDescription
                        ?? L("网络不可用")
                    completion(ChannelCheckStatus(channel: .gitee, release: nil, latestTag: nil, hasUpdate: false, errorMessage: msg))
                    return
                }
                self.resolveChannelRelease(channel: .gitee, tag: tag, json: json, stage: .giteeAPI, completion: completion)
            }
        }.resume()
    }

    private func probeGitHubChannel(completion: @escaping (ChannelCheckStatus) -> Void) {
        let webURL = MetadataStage.githubWeb.url
        guard UpdateSecurity.isAllowedMetadataURL(webURL) else {
            probeGitHubAPI(completion: completion)
            return
        }
        var req = URLRequest(url: webURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue(AppMetadata.displayName, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { [weak self] _, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let http = response as? HTTPURLResponse,
                   (200..<400).contains(http.statusCode),
                   let responseURL = http.url,
                   UpdateSecurity.isAllowedMetadataURL(responseURL),
                   let tag = UpdateSecurity.releaseTag(fromResolvedLatestURL: responseURL) {
                    self.resolveChannelRelease(channel: .github, tag: tag, json: nil, stage: .githubWeb) { status in
                        if status.hasUpdate || (status.latestTag != nil && status.errorMessage == nil) {
                            completion(status)
                        } else {
                            self.probeGitHubAPI(completion: completion)
                        }
                    }
                    return
                }
                if error is URLError {
                    completion(ChannelCheckStatus(channel: .github, release: nil, latestTag: nil, hasUpdate: false, errorMessage: error?.localizedDescription ?? L("网络不可用")))
                    return
                }
                self.probeGitHubAPI(completion: completion)
            }
        }.resume()
    }

    private func probeGitHubAPI(completion: @escaping (ChannelCheckStatus) -> Void) {
        let apiURL = MetadataStage.githubAPI.url
        guard UpdateSecurity.isAllowedMetadataURL(apiURL) else {
            completion(ChannelCheckStatus(channel: .github, release: nil, latestTag: nil, hasUpdate: false, errorMessage: L("地址无效")))
            return
        }
        var req = URLRequest(url: apiURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue(AppMetadata.displayName, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let http = response as? HTTPURLResponse,
                      (200..<400).contains(http.statusCode),
                      let responseURL = http.url,
                      UpdateSecurity.isAllowedMetadataURL(responseURL),
                      let data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tag = UpdateSecurity.releaseTag(from: json) else {
                    let msg = (response as? HTTPURLResponse).map { "HTTP \($0.statusCode)" }
                        ?? error?.localizedDescription
                        ?? L("网络不可用")
                    completion(ChannelCheckStatus(channel: .github, release: nil, latestTag: nil, hasUpdate: false, errorMessage: msg))
                    return
                }
                self.resolveChannelRelease(channel: .github, tag: tag, json: json, stage: .githubAPI, completion: completion)
            }
        }.resume()
    }

    private func resolveChannelRelease(
        channel: ReleaseChannel,
        tag: String,
        json: [String: Any]?,
        stage: MetadataStage,
        completion: @escaping (ChannelCheckStatus) -> Void
    ) {
        guard UpdateSecurity.isNewerVersion(tag, than: Self.releaseTag) else {
            completion(ChannelCheckStatus(channel: channel, release: nil, latestTag: tag, hasUpdate: false, errorMessage: nil))
            return
        }
        if let json, let release = UpdateSecurity.validatedRelease(from: json) {
            completion(ChannelCheckStatus(channel: channel, release: release, latestTag: tag, hasUpdate: true, errorMessage: nil))
            return
        }

        let downloadURL = json.flatMap(UpdateSecurity.dmgAssetURL(from:)) ?? {
            switch stage {
            case .giteeAPI: return AppMetadata.giteeDownloadURL(for: tag)
            case .githubWeb, .githubAPI: return AppMetadata.githubDownloadURL(for: tag)
            }
        }()
        let checksumURL: URL?
        switch stage {
        case .giteeAPI: checksumURL = AppMetadata.giteeChecksumURL(for: tag)
        case .githubWeb, .githubAPI: checksumURL = AppMetadata.githubChecksumURL(for: tag)
        }
        guard let downloadURL, let checksumURL,
              UpdateSecurity.isAllowedDownloadSourceURL(checksumURL) else {
            completion(ChannelCheckStatus(channel: channel, release: nil, latestTag: tag, hasUpdate: false, errorMessage: L("缺少可安装附件")))
            return
        }

        var request = URLRequest(
            url: checksumURL,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 10
        )
        request.setValue(AppMetadata.displayName, forHTTPHeaderField: "User-Agent")
        var createdTask: URLSessionDataTask?
        createdTask = session.dataTask(with: request) { [weak self] data, response, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if let id = createdTask?.taskIdentifier {
                    self.checksumTaskIdentifiers.remove(id)
                }
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let responseURL = http.url,
                      UpdateSecurity.isAllowedDownloadResponseURL(responseURL),
                      let data,
                      data.count <= 4096,
                      let digest = UpdateSecurity.sha256(fromChecksumData: data),
                      let release = UpdateSecurity.validatedRelease(
                          tag: tag,
                          downloadURL: downloadURL,
                          sha256: digest
                      ) else {
                    completion(ChannelCheckStatus(channel: channel, release: nil, latestTag: tag, hasUpdate: false, errorMessage: L("缺少校验信息")))
                    return
                }
                completion(ChannelCheckStatus(channel: channel, release: release, latestTag: tag, hasUpdate: true, errorMessage: nil))
            }
        }
        if let task = createdTask {
            checksumTaskIdentifiers.insert(task.taskIdentifier)
            task.resume()
        }
    }

    private func setTransientState(_ nextState: State, delay: TimeInterval) {
        state = nextState
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            if self.state == nextState { self.state = .idle }
        }
    }

    func performUpdate() {
        guard !Self.isLocalBuild || lastCheckUserInitiated else { return }
        guard downloadTask == nil else { return }
        switch state {
        case .downloading, .installing, .checking: return
        default: break
        }
        guard case .available(_, let url, let sha256) = state,
              let release = availableRelease,
              UpdateSecurity.isAllowedDownloadSourceURL(url) else {
            state = .failed(L("更新地址不受信任"))
            return
        }
        lastCheckUserInitiated = true
        expectedSHA256 = sha256
        downloadCandidates = [release.downloadURL]
        state = .downloading(0)
        startNextDownload()
    }

    func cancelDownload() {
        guard case .downloading = state else { return }
        downloadTask?.cancel()
        downloadTask = nil
        expectedSHA256 = nil
        downloadCandidates = []
        if let release = availableRelease {
            state = .available(release.tag, release.downloadURL, release.sha256)
        } else {
            state = .idle
        }
    }

    private func startNextDownload() {
        guard !downloadCandidates.isEmpty else {
            failDownload(L("网络不可用"))
            return
        }
        let url = downloadCandidates.removeFirst()
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue(AppMetadata.displayName, forHTTPHeaderField: "User-Agent")
        downloadTask = session.downloadTask(with: request)
        downloadTask?.resume()
    }

    // MARK: - URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard downloadTask.taskIdentifier == self.downloadTask?.taskIdentifier else { return }
        let progress = totalBytesExpectedToWrite > 0
            ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            : 0
        state = .downloading(progress)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard downloadTask.taskIdentifier == self.downloadTask?.taskIdentifier else { return }
        guard let http = downloadTask.response as? HTTPURLResponse,
              http.statusCode == 200,
              let finalURL = http.url,
              UpdateSecurity.isAllowedDownloadResponseURL(finalURL) else {
            failDownload(L("更新地址不受信任"))
            return
        }
        guard let expectedSHA256 = expectedSHA256 else {
            failDownload(L("更新包缺少校验信息"))
            return
        }
        guard let release = availableRelease else {
            failDownload(L("更新信息不完整"))
            return
        }
        let actualSHA256: String
        do {
            actualSHA256 = try UpdateSecurity.sha256(of: location)
        } catch {
            retryDownloadOrFail(L("更新包校验失败"))
            return
        }
        guard actualSHA256 == expectedSHA256 else {
            retryDownloadOrFail(L("更新包校验失败"))
            return
        }

        let workspace: UpdateWorkspace
        do {
            workspace = try UpdateInstaller.createWorkspace()
        } catch {
            failDownload(L("创建更新目录失败"))
            return
        }
        do {
            try FileManager.default.moveItem(at: location, to: workspace.dmgURL)
        } catch {
            try? FileManager.default.removeItem(at: workspace.rootURL)
            failDownload(L("准备更新文件失败"))
            return
        }
        self.expectedSHA256 = nil
        self.downloadTask = nil
        install(workspace: workspace, tag: release.tag)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        guard let redirectURL = request.url else {
            completionHandler(nil)
            return
        }
        let isDownload = task.taskIdentifier == downloadTask?.taskIdentifier
        let isChecksum = checksumTaskIdentifiers.contains(task.taskIdentifier)
        let isAllowed = isDownload || isChecksum
            ? UpdateSecurity.isAllowedDownloadResponseURL(redirectURL)
            : UpdateSecurity.isAllowedMetadataURL(redirectURL)
        if !isAllowed, isDownload {
            failDownload(L("更新地址不受信任"))
        }
        completionHandler(isAllowed ? request : nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard task.taskIdentifier == downloadTask?.taskIdentifier else { return }
        if let error = error {
            downloadTask = nil
            if case .failed = state { return }
            retryDownloadOrFail(error.localizedDescription)
        }
    }

    private func retryDownloadOrFail(_ message: String) {
        downloadTask = nil
        guard downloadCandidates.isEmpty else {
            state = .downloading(0)
            startNextDownload()
            return
        }
        failDownload(message)
    }

    private func failDownload(_ message: String) {
        expectedSHA256 = nil
        downloadCandidates = []
        downloadTask = nil
        setTransientState(.failed(message), delay: 5)
    }

    // MARK: - Install

    private func install(workspace: UpdateWorkspace, tag: String) {
        state = .installing
        let appURL = Bundle.main.bundleURL
        let backupURL = workspace.backupURL(for: appURL)
        do {
            try UpdateInstaller.script.write(
                to: workspace.scriptURL,
                atomically: true,
                encoding: .utf8
            )
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: workspace.scriptURL.path
            )
        } catch {
            try? FileManager.default.removeItem(at: workspace.rootURL)
            state = .failed(L("准备安装脚本失败"))
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/bash")
        proc.arguments = [
            workspace.scriptURL.path,
            workspace.dmgURL.path,
            workspace.mountURL.path,
            appURL.path,
            workspace.rootURL.path,
            backupURL.path,
            String(ProcessInfo.processInfo.processIdentifier),
            tag.lowercased().hasPrefix("v") ? String(tag.dropFirst()) : tag,
        ]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
        } catch {
            try? FileManager.default.removeItem(at: workspace.rootURL)
            state = .failed(L("启动安装程序失败"))
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            NSApp.terminate(nil)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            exit(0)
        }
    }
}
