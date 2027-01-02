import AppKit
import Foundation
import UniformTypeIdentifiers

enum TokeiSettingsValue: Codable, Equatable, Sendable {
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
            return
        }
        if let value = try? container.decode(Int.self) {
            self = .int(value)
            return
        }
        if let value = try? container.decode(Double.self) {
            self = .double(value)
            return
        }
        if let value = try? container.decode(String.self) {
            self = .string(value)
            return
        }
        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Unsupported settings value type"
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        }
    }

    var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var intValue: Int? {
        switch self {
        case .int(let value): return value
        case .double(let value) where value.isFinite: return Int(value.rounded())
        default: return nil
        }
    }

    var doubleValue: Double? {
        switch self {
        case .double(let value) where value.isFinite: return value
        case .int(let value): return Double(value)
        default: return nil
        }
    }

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }
}

struct TokeiSettingsExportDocument: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var app: String
    var appVersion: String
    var exportedAt: String
    var profileName: String?
    var settings: [String: TokeiSettingsValue]

    static let currentSchemaVersion = 1
}

struct TokeiSettingsProfile: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var savedAt: Date
    var settings: [String: TokeiSettingsValue]
}

enum TokeiSettingsCatalog {
    enum Kind {
        case bool(Bool)
        case int(Int)
        case double(Double)
        case string(String)
    }

    struct Entry {
        let key: String
        let kind: Kind
    }

    /// 最大程度覆盖全部可安全迁移的用户配置项；明确排除密钥、登录项、本机同步路径、设备 ID 与隐私分析开关。
    static let entries: [Entry] = {
        var list: [Entry] = [
            // 外观与排版
            .init(key: TokeiAppearance.defaultsKey, kind: .string(TokeiAppearance.system.rawValue)),
            .init(key: PanelBackgroundStyle.defaultsKey, kind: .string(PanelBackgroundStyle.systemDefault.rawValue)),
            .init(key: LiquidGlassLayout.defaultsKey, kind: .string(LiquidGlassLayout.unified.rawValue)),
            .init(key: LiquidGlassPreset.defaultsKey, kind: .string(LiquidGlassPreset.system.rawValue)),
            .init(key: LiquidGlassPreset.translucencyDefaultsKey, kind: .double(LiquidGlassAppearance.defaultCustomTranslucency)),
            .init(key: LiquidGlassPreset.accentTintDefaultsKey, kind: .bool(false)),
            .init(key: PanelFontSize.defaultsKey, kind: .string(PanelFontSize.small.rawValue)),
            .init(key: PanelAccentTextColorMode.defaultsKey, kind: .string(PanelAccentTextColorMode.styleDefault.rawValue)),
            .init(key: PanelAccentTextColorMode.customHexDefaultsKey, kind: .string(PanelAccentTextColorMode.defaultCustomHex)),
            .init(key: PanelTextWeight.boldTextDefaultsKey, kind: .bool(true)),
            .init(key: PanelTextWeight.boldAllTextDefaultsKey, kind: .bool(false)),
            .init(key: PanelTextWeight.allTextWeightDefaultsKey, kind: .string(PanelTextWeight.defaultWeight.rawValue)),
            .init(key: AppLanguage.defaultsKey, kind: .string("")),
            .init(key: CurrencyDisplayMode.defaultsKey, kind: .string(CurrencyDisplayMode.usdAndCny.rawValue)),
            .init(key: TokenUnitStyle.defaultsKey, kind: .string(TokenUnitStyle.localized.rawValue)),
            .init(key: PanelOpenPageMode.defaultsKey, kind: .string(PanelOpenPageMode.lastVisited.rawValue)),
            .init(key: PanelLandingPage.fixedDefaultsKey, kind: .string(PanelLandingPage.cards.rawValue)),

            // 菜单栏与交互
            .init(key: MenuBarContent.defaultsKey, kind: .string(MenuBarContent.quota.rawValue)),
            .init(key: MenuBarTokenPeriod.defaultsKey, kind: .string(MenuBarTokenPeriod.today.rawValue)),
            .init(key: MenuBarStyle.defaultsKey, kind: .string(MenuBarStyle.system.rawValue)),
            .init(key: MenuBarDensity.defaultsKey, kind: .string(MenuBarDensity.full.rawValue)),
            .init(key: MenuBarTextColorMode.defaultsKey, kind: .string(MenuBarTextColorMode.styleDefault.rawValue)),
            .init(key: MenuBarTextColorMode.customHexDefaultsKey, kind: .string(MenuBarTextColorMode.defaultCustomHex)),
            .init(key: MenuBarTextTypography.fontSizeDefaultsKey, kind: .double(MenuBarTextTypography.defaultFontSize)),
            .init(key: MenuBarTextWeight.defaultsKey, kind: .string(MenuBarTextWeight.defaultWeight.rawValue)),
            .init(key: MenuBarAutoGradient.maxTokensMDefaultsKey, kind: .double(MenuBarAutoGradient.defaultMaxTokensM)),
            .init(key: MenuBarAutoGradient.stopHexesDefaultsKey, kind: .string(MenuBarAutoGradient.encodeStopHexes(MenuBarAutoGradient.defaultStopHexes))),
            .init(key: MenuBarTokenThresholdRule.defaultsKey, kind: .string(MenuBarTokenThresholdRule.encode(MenuBarTokenThresholdRule.defaultRules))),
            .init(key: PanelHoverSettings.defaultsKey, kind: .bool(false)),
        ]

        for source in MenuBarTokenSource.allCases {
            list.append(.init(key: source.defaultsKey, kind: .bool(source.defaultEnabled)))
        }
        for source in MenuBarQuotaSource.allCases {
            list.append(.init(key: source.defaultsKey, kind: .bool(source.defaultEnabled)))
        }

        // 显示卡片开关与别名
        let cardToggles: [(String, Bool)] = [
            ("showCodex", true),
            ("showClaude", true),
            ("showGemini", true),
            ("showSkydive", true),
            ("showCursor", false),
            ("showZed", false),
            ("showKiro", false),
            ("showSub2API", false),
            ("showZai", false),
            ("showGrok", true),
            ("showGrokBot", true),
            ("showDoubaoWork", true),
            ("showQoderIde", true),
            ("showQoderWork", true),
            ("showQoderCli", true),
            ("showQoderCliCN", true),
            ("showHermes", true),
            ("showZcode", true),
            ("showMimoCode", true),
            ("showDevEcoCode", true),
            ("showOpenClaw", true),
            ("showPi", true),
            ("showPrimeAgent", true),
            ("showWorkBuddy", true),
            ("showWorkBuddyAI", true),
            ("showCodeBuddy", true),
            ("showDeepSeekHarness", true),
            ("showOpenCode", true),
            ("showQwenCode", true),
            ("showQwenWork", true),
            ("showKimiCode", true),
            ("showMuse", false),
            ("showMuseCode", true),
            ("showCmdCode", true),
            ("showReasonix", true),
            ("showTraeCLI", true),
            ("showCopilot", true),
            ("showDevin", true),
            ("showMiniMax", true),
        ]
        for (key, defaultValue) in cardToggles {
            list.append(.init(key: key, kind: .bool(defaultValue)))
        }

        list.append(contentsOf: [
            .init(key: "skydivePro500Speed", kind: .string("1x")),
            .init(key: "piCardAlias", kind: .string("")),
            .init(key: "qoderCliCardAlias", kind: .string("")),
            .init(key: "qoderCliCNCardAlias", kind: .string("")),

            // 面板视图偏好
            .init(key: "dashboardWrappedPeriod", kind: .string("all")),
            .init(key: "hideProjects", kind: .bool(false)),
            .init(key: "pinnedProjects", kind: .string("")),
            .init(key: "showAllDevices", kind: .bool(true)),

            // 提醒、防休眠、更新、同步频率与额度偏好
            .init(key: "sitReminderOn", kind: .bool(false)),
            .init(key: "sitReminderInterval", kind: .int(90)),
            .init(key: "keepAwakeLowBattery", kind: .bool(true)),
            .init(key: "automaticallyChecksForUpdates", kind: .bool(true)),
            .init(key: "antigravityOfflineHistoryOn", kind: .bool(false)),
            .init(key: "antigravityRecoveryNotificationOn", kind: .bool(false)),
            .init(key: "claudeCLIQuotaEnabled", kind: .bool(false)),
            .init(key: "grokLiveQuotaEnabled", kind: .bool(false)),
            .init(key: "grokBotQuotaEnabled", kind: .bool(false)),
            .init(key: "qwenWorkQuotaEnabled", kind: .bool(false)),
            .init(key: "doubaoWorkQuotaEnabled", kind: .bool(false)),
            .init(key: "openCodeGoQuotaEnabled", kind: .bool(false)),
            .init(key: "autoSync", kind: .bool(false)),
            .init(key: "syncInterval", kind: .int(10)),
        ])
        return list
    }()

    static let entryByKey: [String: Entry] = Dictionary(uniqueKeysWithValues: entries.map { ($0.key, $0) })

    static func capture(from defaults: UserDefaults = .standard) -> [String: TokeiSettingsValue] {
        var snapshot: [String: TokeiSettingsValue] = [:]
        for entry in entries {
            let hasValue = defaults.object(forKey: entry.key) != nil
            switch entry.kind {
            case .bool(let fallback):
                snapshot[entry.key] = .bool(hasValue ? defaults.bool(forKey: entry.key) : fallback)
            case .int(let fallback):
                snapshot[entry.key] = .int(hasValue ? defaults.integer(forKey: entry.key) : fallback)
            case .double(let fallback):
                snapshot[entry.key] = .double(hasValue ? defaults.double(forKey: entry.key) : fallback)
            case .string(let fallback):
                snapshot[entry.key] = .string(defaults.string(forKey: entry.key) ?? fallback)
            }
        }
        return snapshot
    }

    /// 仅写入白名单中的已识别配置项，忽略未知/排除字段并对数值范围做安全钳制。
    @discardableResult
    static func apply(
        _ settings: [String: TokeiSettingsValue],
        to defaults: UserDefaults = .standard
    ) -> Int {
        var applied = 0
        for (key, rawValue) in settings {
            guard let entry = entryByKey[key] else { continue }
            switch entry.kind {
            case .bool:
                guard let value = rawValue.boolValue else { continue }
                defaults.set(value, forKey: key)
                applied += 1
            case .int:
                guard var value = rawValue.intValue else { continue }
                if key == "sitReminderInterval" {
                    value = min(max(value, 15), 240)
                } else if key == "syncInterval" {
                    value = min(max(value, 1), 1440)
                }
                defaults.set(value, forKey: key)
                applied += 1
            case .double:
                guard var value = rawValue.doubleValue else { continue }
                if key == MenuBarTextTypography.fontSizeDefaultsKey {
                    value = MenuBarTextTypography.clampedFontSize(value)
                } else if key == MenuBarAutoGradient.maxTokensMDefaultsKey {
                    value = MenuBarAutoGradient.clampedMaxTokensM(value)
                } else if key == LiquidGlassPreset.translucencyDefaultsKey {
                    value = LiquidGlassAppearance.clampedTranslucency(value)
                }
                defaults.set(value, forKey: key)
                applied += 1
            case .string:
                guard let value = rawValue.stringValue else { continue }
                defaults.set(value, forKey: key)
                applied += 1
            }
        }
        return applied
    }

    static func filterRecognized(_ settings: [String: TokeiSettingsValue]) -> [String: TokeiSettingsValue] {
        var filtered: [String: TokeiSettingsValue] = [:]
        for (key, value) in settings {
            guard let entry = entryByKey[key] else { continue }
            switch entry.kind {
            case .bool:
                if let v = value.boolValue { filtered[key] = .bool(v) }
            case .int:
                if let v = value.intValue { filtered[key] = .int(v) }
            case .double:
                if let v = value.doubleValue { filtered[key] = .double(v) }
            case .string:
                if let v = value.stringValue { filtered[key] = .string(v) }
            }
        }
        return filtered
    }

    static func exportJSON(
        settings: [String: TokeiSettingsValue],
        profileName: String? = nil,
        appName: String = "Tokei Pulse",
        appVersion: String = "1.0.11"
    ) throws -> Data {
        let document = TokeiSettingsExportDocument(
            schemaVersion: TokeiSettingsExportDocument.currentSchemaVersion,
            app: appName,
            appVersion: appVersion,
            exportedAt: ISO8601DateFormatter().string(from: Date()),
            profileName: profileName,
            settings: filterRecognized(settings)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    struct ImportedPayload {
        let profileName: String?
        let settings: [String: TokeiSettingsValue]
    }

    enum ImportError: LocalizedError {
        case invalidFormat
        case emptySettings

        var errorDescription: String? {
            switch self {
            case .invalidFormat: return L("无法解析 JSON 配置文件")
            case .emptySettings: return L("配置文件中没有可识别的设置项")
            }
        }
    }

    static func parseImportJSON(_ data: Data) throws -> ImportedPayload {
        let decoder = JSONDecoder()
        if let doc = try? decoder.decode(TokeiSettingsExportDocument.self, from: data) {
            let recognized = filterRecognized(doc.settings)
            guard !recognized.isEmpty else { throw ImportError.emptySettings }
            return ImportedPayload(profileName: doc.profileName, settings: recognized)
        }
        if let rawDict = try? decoder.decode([String: TokeiSettingsValue].self, from: data) {
            let recognized = filterRecognized(rawDict)
            guard !recognized.isEmpty else { throw ImportError.emptySettings }
            return ImportedPayload(profileName: nil, settings: recognized)
        }
        throw ImportError.invalidFormat
    }
}

final class TokeiSettingsProfileStore: ObservableObject {
    static let shared = TokeiSettingsProfileStore()

    static let profilesDefaultsKey = "tokeiSavedSettingsProfiles"
    static let lastAppliedDefaultsKey = "tokeiLastAppliedSettingsProfileID"

    private let defaults: UserDefaults

    @Published private(set) var profiles: [TokeiSettingsProfile] = []
    @Published private(set) var lastAppliedProfileID: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.lastAppliedProfileID = defaults.string(forKey: Self.lastAppliedDefaultsKey)
        self.profiles = Self.loadProfiles(from: defaults)
    }

    func suggestedNewProfileName() -> String {
        let existing = Set(profiles.map(\.name))
        var index = 1
        while existing.contains(L("我的配置 %@", index)) {
            index += 1
        }
        return L("我的配置 %@", index)
    }

    @discardableResult
    func saveCurrentAsProfile(name rawName: String) -> TokeiSettingsProfile {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? suggestedNewProfileName() : trimmed
        let profile = TokeiSettingsProfile(
            id: UUID().uuidString,
            name: finalName,
            savedAt: Date(),
            settings: TokeiSettingsCatalog.capture(from: defaults)
        )
        profiles.insert(profile, at: 0)
        lastAppliedProfileID = profile.id
        persist()
        return profile
    }

    @discardableResult
    func saveImportedProfile(name rawName: String, settings: [String: TokeiSettingsValue]) -> TokeiSettingsProfile {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? suggestedNewProfileName() : trimmed
        let profile = TokeiSettingsProfile(
            id: UUID().uuidString,
            name: finalName,
            savedAt: Date(),
            settings: TokeiSettingsCatalog.filterRecognized(settings)
        )
        profiles.insert(profile, at: 0)
        lastAppliedProfileID = profile.id
        persist()
        return profile
    }

    @discardableResult
    func applyProfile(_ profile: TokeiSettingsProfile) -> Int {
        let applied = TokeiSettingsCatalog.apply(profile.settings, to: defaults)
        lastAppliedProfileID = profile.id
        persist()
        return applied
    }

    func overwriteProfile(_ profile: TokeiSettingsProfile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index].settings = TokeiSettingsCatalog.capture(from: defaults)
        profiles[index].savedAt = Date()
        lastAppliedProfileID = profile.id
        persist()
    }

    func renameProfile(_ profile: TokeiSettingsProfile, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index].name = trimmed
        persist()
    }

    func deleteProfile(_ profile: TokeiSettingsProfile) {
        profiles.removeAll { $0.id == profile.id }
        if lastAppliedProfileID == profile.id {
            lastAppliedProfileID = nil
        }
        persist()
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(profiles) {
            defaults.set(data, forKey: Self.profilesDefaultsKey)
        }
        if let lastAppliedProfileID {
            defaults.set(lastAppliedProfileID, forKey: Self.lastAppliedDefaultsKey)
        } else {
            defaults.removeObject(forKey: Self.lastAppliedDefaultsKey)
        }
    }

    private static func loadProfiles(from defaults: UserDefaults) -> [TokeiSettingsProfile] {
        guard let data = defaults.data(forKey: profilesDefaultsKey) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([TokeiSettingsProfile].self, from: data)) ?? []
    }

    static func formattedSavedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    @MainActor
    static func presentExportPanel(
        settings: [String: TokeiSettingsValue],
        profileName: String?,
        appName: String,
        appVersion: String
    ) -> Result<(url: URL, count: Int), Error>? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yyyy-MM-dd"
        let slug: String = {
            guard let profileName, !profileName.isEmpty else {
                return "tokei-pulse-settings-\(dayFormatter.string(from: Date()))"
            }
            let cleaned = profileName
                .replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: ":", with: "-")
            return "tokei-pulse-\(cleaned)"
        }()
        panel.nameFieldStringValue = "\(slug).json"
        panel.prompt = L("导出")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            let recognized = TokeiSettingsCatalog.filterRecognized(settings)
            let data = try TokeiSettingsCatalog.exportJSON(
                settings: recognized,
                profileName: profileName,
                appName: appName,
                appVersion: appVersion
            )
            try data.write(to: url, options: .atomic)
            return .success((url, recognized.count))
        } catch {
            return .failure(error)
        }
    }

    @MainActor
    static func presentImportPanel() -> Result<(fileName: String, payload: TokeiSettingsCatalog.ImportedPayload), Error>? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = L("导入")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let payload = try TokeiSettingsCatalog.parseImportJSON(data)
            let baseName = url.deletingPathExtension().lastPathComponent
            return .success((baseName, payload))
        } catch {
            return .failure(error)
        }
    }
}
