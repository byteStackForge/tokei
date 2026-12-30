import AppKit
import SwiftUI

/// Controls the appearance of Tokei's own panels without touching `NSApp.appearance`,
/// so the menu bar status item continues following macOS's real system appearance.
enum TokeiAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    static let defaultsKey = "panelAppearance"
    static let didChangeNotification = Notification.Name("tokei.panelAppearanceDidChange")

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L("跟随系统")
        case .light: return L("浅色")
        case .dark: return L("深色")
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    static func persisted(in defaults: UserDefaults = .standard) -> TokeiAppearance {
        defaults
            .string(forKey: defaultsKey)
            .flatMap(TokeiAppearance.init(rawValue:)) ?? .system
    }

    static var current: TokeiAppearance {
        persisted()
    }
}

/// Panel text weight strength when global bold text is enabled (modeled after StatusTrio).
enum PanelTextWeight: String, CaseIterable, Identifiable, Sendable {
    case medium
    case semibold
    case bold
    case heavy

    static let boldTextDefaultsKey = "panelBoldTextEnabled"
    static let boldAllTextDefaultsKey = "panelBoldAllTextEnabled"
    static let allTextWeightDefaultsKey = "panelAllTextWeight"
    static let defaultWeight: Self = .semibold

    var id: String { rawValue }

    var label: String {
        switch self {
        case .medium: return L("适中")
        case .semibold: return L("半粗")
        case .bold: return L("粗体")
        case .heavy: return L("特粗")
        }
    }

    var fontWeight: Font.Weight {
        switch self {
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }

    var stackedTitleWeight: Font.Weight {
        switch self {
        case .medium: return .bold
        case .semibold: return .heavy
        case .bold: return .black
        case .heavy: return .black
        }
    }

    var stackedBodyWeight: Font.Weight {
        switch self {
        case .medium: return .semibold
        case .semibold: return .bold
        case .bold: return .heavy
        case .heavy: return .black
        }
    }

    static func resolvedTitleWeight(
        boldTitles: Bool,
        allTextWeight: PanelTextWeight?
    ) -> Font.Weight {
        if let allTextWeight {
            return boldTitles ? allTextWeight.stackedTitleWeight : allTextWeight.fontWeight
        }
        return boldTitles ? .bold : .semibold
    }

    static func resolvedBodyWeight(
        boldTitles: Bool,
        allTextWeight: PanelTextWeight?
    ) -> Font.Weight {
        if let allTextWeight {
            return boldTitles ? allTextWeight.stackedBodyWeight : allTextWeight.fontWeight
        }
        return boldTitles ? .medium : .regular
    }

    static func resolvedCaptionWeight(
        boldTitles: Bool,
        allTextWeight: PanelTextWeight?
    ) -> Font.Weight {
        if let allTextWeight {
            return allTextWeight.fontWeight
        }
        return boldTitles ? .medium : .regular
    }

    static func persistedBoldText(in defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: boldTextDefaultsKey) == nil { return true }
        return defaults.bool(forKey: boldTextDefaultsKey)
    }

    static func persistedBoldAllText(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: boldAllTextDefaultsKey)
    }

    static func persistedWeight(in defaults: UserDefaults = .standard) -> PanelTextWeight {
        defaults
            .string(forKey: allTextWeightDefaultsKey)
            .flatMap(PanelTextWeight.init(rawValue:)) ?? defaultWeight
    }
}

enum PanelAccentTextColorMode: String, CaseIterable, Identifiable, Sendable {
    case styleDefault
    case system
    case white
    case black
    case custom

    static let defaultsKey = "panelAccentTextColorMode"
    static let customHexDefaultsKey = "panelAccentTextCustomColorHex"
    static let defaultCustomHex = "#FFFFFF"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .styleDefault: return L("随样式")
        case .system: return L("随系统")
        case .white: return L("纯白")
        case .black: return L("纯黑")
        case .custom: return L("自定义")
        }
    }

    var menuBarEquivalent: MenuBarTextColorMode {
        MenuBarTextColorMode(rawValue: rawValue) ?? .styleDefault
    }

    static func persisted(in defaults: UserDefaults = .standard) -> Self {
        defaults.string(forKey: defaultsKey).flatMap(Self.init(rawValue:)) ?? .styleDefault
    }

    static func persistedCustomHex(in defaults: UserDefaults = .standard) -> String {
        defaults.string(forKey: customHexDefaultsKey) ?? defaultCustomHex
    }

    func resolvedColor(default defaultColor: Color, customHex: String) -> Color {
        guard self != .styleDefault else { return defaultColor }
        return MenuBarTextColorMode.resolvedSwiftUIColor(
            defaultColor: defaultColor,
            mode: menuBarEquivalent,
            customHex: customHex
        )
    }
}

private struct PanelAccentTextColorModifier: ViewModifier {
    let defaultColor: Color
    @AppStorage(PanelAccentTextColorMode.defaultsKey) private var modeRaw = PanelAccentTextColorMode.styleDefault.rawValue
    @AppStorage(PanelAccentTextColorMode.customHexDefaultsKey) private var customHex = PanelAccentTextColorMode.defaultCustomHex

    func body(content: Content) -> some View {
        let mode = PanelAccentTextColorMode(rawValue: modeRaw) ?? .styleDefault
        content.foregroundStyle(mode.resolvedColor(default: defaultColor, customHex: customHex))
    }
}

private struct PanelAccentTextStyleModifier: ViewModifier {
    let defaultStyle: AnyShapeStyle
    let defaultColor: Color
    @AppStorage(PanelAccentTextColorMode.defaultsKey) private var modeRaw = PanelAccentTextColorMode.styleDefault.rawValue
    @AppStorage(PanelAccentTextColorMode.customHexDefaultsKey) private var customHex = PanelAccentTextColorMode.defaultCustomHex

    @ViewBuilder
    func body(content: Content) -> some View {
        let mode = PanelAccentTextColorMode(rawValue: modeRaw) ?? .styleDefault
        if mode == .styleDefault {
            content.foregroundStyle(defaultStyle)
        } else {
            content.foregroundStyle(mode.resolvedColor(default: defaultColor, customHex: customHex))
        }
    }
}

extension View {
    func panelAccentTextColor(_ defaultColor: Color) -> some View {
        modifier(PanelAccentTextColorModifier(defaultColor: defaultColor))
    }

    func panelAccentTextStyle(_ defaultStyle: AnyShapeStyle, color defaultColor: Color) -> some View {
        modifier(PanelAccentTextStyleModifier(defaultStyle: defaultStyle, defaultColor: defaultColor))
    }
}

/// Top-level category tabs inside the redesigned macOS Settings page.
enum SettingsTab: String, CaseIterable, Identifiable, Sendable {
    case appearance
    case cards
    case menuBar
    case system

    var id: String { rawValue }

    var label: String {
        switch self {
        case .appearance: return L("外观")
        case .cards: return L("显示卡片")
        case .menuBar: return L("菜单栏")
        case .system: return L("系统")
        }
    }

    var symbol: String {
        switch self {
        case .appearance: return "paintbrush"
        case .cards: return "square.grid.2x2"
        case .menuBar: return "menubar.rectangle"
        case .system: return "gearshape.2"
        }
    }
}

/// Pure decision policy for focus-loss panel dismissal (modeled after StatusTrio).
struct PanelFocusDismissPolicy: Equatable, Sendable {
    struct Context: Equatable, Sendable {
        var isMenuTracking: Bool
        var isColorPanelVisible: Bool
        var hasAttachedChildWindow: Bool
        var isPressingStatusItem: Bool
        var panelIsKey: Bool
    }

    static func shouldDismissOnFocusLoss(_ context: Context) -> Bool {
        if context.isMenuTracking
            || context.isColorPanelVisible
            || context.hasAttachedChildWindow
            || context.isPressingStatusItem
            || context.panelIsKey {
            return false
        }
        return true
    }
}

/// Whether reopening the panel stays on the last visited page or jumps to a fixed page.
enum PanelOpenPageMode: String, CaseIterable, Identifiable, Sendable {
    case lastVisited
    case fixed

    static let defaultsKey = "panelOpenPageMode"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lastVisited: return L("上次页面")
        case .fixed: return L("固定页面")
        }
    }

    static func persisted(in defaults: UserDefaults = .standard) -> PanelOpenPageMode {
        defaults
            .string(forKey: defaultsKey)
            .flatMap(PanelOpenPageMode.init(rawValue:)) ?? .lastVisited
    }

    static var current: PanelOpenPageMode {
        persisted()
    }
}

/// Top-level panel page used by the fixed landing page and last-visited persistence.
enum PanelLandingPage: String, CaseIterable, Identifiable, Sendable {
    case cards
    case projects
    case quotaHistory
    case dashboard
    case settings

    static let fixedDefaultsKey = "panelFixedOpenPage"
    static let lastVisitedDefaultsKey = "panelLastVisitedPage"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cards: return L("主页")
        case .projects: return L("项目足迹")
        case .quotaHistory: return L("额度曲线")
        case .dashboard: return L("数据面板")
        case .settings: return L("设置")
        }
    }

    static func persistedFixed(in defaults: UserDefaults = .standard) -> PanelLandingPage {
        defaults
            .string(forKey: fixedDefaultsKey)
            .flatMap(PanelLandingPage.init(rawValue:)) ?? .cards
    }

    static func persistedLastVisited(in defaults: UserDefaults = .standard) -> PanelLandingPage {
        defaults
            .string(forKey: lastVisitedDefaultsKey)
            .flatMap(PanelLandingPage.init(rawValue:)) ?? .cards
    }

    static func saveLastVisited(_ rawPage: String, in defaults: UserDefaults = .standard) {
        guard let page = PanelLandingPage(rawValue: rawPage) else { return }
        defaults.set(page.rawValue, forKey: lastVisitedDefaultsKey)
    }

    static func resolvedPageOnOpen(
        currentPage: String?,
        in defaults: UserDefaults = .standard
    ) -> PanelLandingPage {
        switch PanelOpenPageMode.persisted(in: defaults) {
        case .fixed:
            return persistedFixed(in: defaults)
        case .lastVisited:
            if let currentPage, let parsed = PanelLandingPage(rawValue: currentPage) {
                return parsed
            }
            return persistedLastVisited(in: defaults)
        }
    }
}

/// How Tokei's panel draws its backdrop and card surfaces.
enum PanelBackgroundStyle: String, CaseIterable, Identifiable, Sendable {
    case liquidGlass
    case classicMaterial
    case solid

    static let defaultsKey = "panelBackgroundStyle"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .liquidGlass: return L("液态玻璃")
        case .classicMaterial: return L("经典毛玻璃")
        case .solid: return L("实色")
        }
    }

    static var isLiquidGlassAvailable: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    static var systemDefault: PanelBackgroundStyle {
        isLiquidGlassAvailable ? .liquidGlass : .classicMaterial
    }

    static var availableStyles: [PanelBackgroundStyle] {
        allCases.filter { $0 != .liquidGlass || isLiquidGlassAvailable }
    }

    static func resolved(_ stored: PanelBackgroundStyle?) -> PanelBackgroundStyle {
        guard let stored else { return systemDefault }
        if stored == .liquidGlass, !isLiquidGlassAvailable { return .classicMaterial }
        return stored
    }

    static func renderStyle(
        for style: PanelBackgroundStyle,
        reduceTransparency: Bool
    ) -> PanelBackgroundStyle {
        if reduceTransparency { return .solid }
        return resolved(style)
    }

    static func persisted(in defaults: UserDefaults = .standard) -> PanelBackgroundStyle {
        let raw = defaults.string(forKey: defaultsKey).flatMap(PanelBackgroundStyle.init(rawValue:))
        return resolved(raw)
    }

    static var current: PanelBackgroundStyle {
        persisted()
    }
}

enum LiquidGlassLayout: String, CaseIterable, Identifiable, Sendable {
    case unified
    case floatingCards

    static let defaultsKey = "panelGlassLayout"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .unified: return L("整体面板")
        case .floatingCards: return L("悬浮分块")
        }
    }

    static func persisted(in defaults: UserDefaults = .standard) -> LiquidGlassLayout {
        defaults
            .string(forKey: defaultsKey)
            .flatMap(LiquidGlassLayout.init(rawValue:)) ?? .unified
    }
}

enum LiquidGlassPreset: String, CaseIterable, Identifiable, Sendable {
    case system
    case frosted
    case standard
    case clear
    case custom

    static let defaultsKey = "panelGlassPreset"
    static let translucencyDefaultsKey = "panelGlassTranslucency"
    static let accentTintDefaultsKey = "panelGlassAccentTint"
    static let systemTintAmountDefaultsKey = "NSGlassTintAmount"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L("随系统")
        case .frosted: return L("柔雾")
        case .standard: return L("标准")
        case .clear: return L("清澈")
        case .custom: return L("自定义")
        }
    }

    var translucencyValue: Double? {
        switch self {
        case .system: return nil
        case .frosted: return 25
        case .standard: return 50
        case .clear: return 85
        case .custom: return nil
        }
    }

    static func persisted(in defaults: UserDefaults = .standard) -> LiquidGlassPreset {
        defaults
            .string(forKey: defaultsKey)
            .flatMap(LiquidGlassPreset.init(rawValue:)) ?? .system
    }
}

struct LiquidGlassAppearance: Equatable, Sendable {
    static let translucencyRange: ClosedRange<Double> = 0...100
    static let defaultTranslucency: Double = 50
    static let defaultCustomTranslucency: Double = 70
    static let standard = LiquidGlassAppearance(
        translucency: defaultTranslucency,
        usesAccentTint: false,
        layout: .unified
    )

    enum GlassStyleKind: Equatable, Sendable {
        case regular
        case clear
    }

    struct RenderSpec: Equatable, Sendable {
        let glassStyle: GlassStyleKind
        let neutralTintAlpha: Double
        let accentTintAlpha: Double
    }

    let translucency: Double
    let usesAccentTint: Bool
    let layout: LiquidGlassLayout

    init(
        translucency: Double = defaultTranslucency,
        usesAccentTint: Bool = false,
        layout: LiquidGlassLayout = .unified
    ) {
        self.translucency = Self.clampedTranslucency(translucency)
        self.usesAccentTint = usesAccentTint
        self.layout = layout
    }

    static func clampedTranslucency(_ value: Double) -> Double {
        guard value.isFinite else { return defaultTranslucency }
        return min(max(value, translucencyRange.lowerBound), translucencyRange.upperBound).rounded()
    }

    static func systemTranslucency(defaults: UserDefaults = .standard) -> Double {
        systemTranslucency(
            tintAmount: defaults.object(forKey: LiquidGlassPreset.systemTintAmountDefaultsKey) as? Double
        )
    }

    static func systemTranslucency(tintAmount: Double?) -> Double {
        guard let tintAmount, tintAmount.isFinite else { return defaultTranslucency }
        let clamped = min(max(tintAmount, 0), 1)
        return clampedTranslucency((1 - clamped) * 100)
    }

    static func resolvedTranslucency(
        preset: LiquidGlassPreset,
        customTranslucency: Double,
        defaults: UserDefaults = .standard
    ) -> Double {
        switch preset {
        case .system: return systemTranslucency(defaults: defaults)
        case .frosted: return 25
        case .standard: return 50
        case .clear: return 85
        case .custom: return clampedTranslucency(customTranslucency)
        }
    }

    static func persisted(in defaults: UserDefaults = .standard) -> LiquidGlassAppearance {
        let preset = LiquidGlassPreset.persisted(in: defaults)
        let storedCustom = defaults.object(forKey: LiquidGlassPreset.translucencyDefaultsKey) as? Double
            ?? defaultCustomTranslucency
        let level = resolvedTranslucency(
            preset: preset,
            customTranslucency: storedCustom,
            defaults: defaults
        )
        return LiquidGlassAppearance(
            translucency: level,
            usesAccentTint: defaults.bool(forKey: LiquidGlassPreset.accentTintDefaultsKey),
            layout: LiquidGlassLayout.persisted(in: defaults)
        )
    }

    func resolvedRenderSpec() -> RenderSpec {
        let level = Self.clampedTranslucency(translucency)
        let accentAlpha = usesAccentTint ? 0.14 : 0
        if level == 50 {
            return RenderSpec(glassStyle: .regular, neutralTintAlpha: 0, accentTintAlpha: accentAlpha)
        }
        if level < 50 {
            let frostFraction = (50 - level) / 50
            return RenderSpec(
                glassStyle: .regular,
                neutralTintAlpha: frostFraction * 0.68,
                accentTintAlpha: accentAlpha
            )
        }
        let clarityFraction = (level - 50) / 50
        return RenderSpec(
            glassStyle: .clear,
            neutralTintAlpha: (1 - clarityFraction) * 0.26,
            accentTintAlpha: accentAlpha
        )
    }

    func resolvedTintColor(for appearance: NSAppearance) -> NSColor? {
        let spec = resolvedRenderSpec()
        let isLight = appearance.bestMatch(from: [.aqua, .darkAqua]) != .darkAqua
        let lightFloor: Double = isLight ? 0.055 : 0
        let neutralAlpha = max(spec.neutralTintAlpha, lightFloor)
        let accentAlpha = spec.accentTintAlpha
        let totalAlpha = min(0.85, neutralAlpha + accentAlpha)
        guard totalAlpha > 0 else { return nil }
        var color: NSColor?
        appearance.performAsCurrentDrawingAppearance {
            let base = isLight
                ? (NSColor(white: 0.91, alpha: 1).usingColorSpace(.sRGB) ?? NSColor(white: 0.91, alpha: 1))
                : (NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? NSColor.windowBackgroundColor)
            if accentAlpha > 0,
               let accent = NSColor.controlAccentColor.usingColorSpace(.sRGB) {
                let accentWeight = accentAlpha / (neutralAlpha + accentAlpha)
                let blended = base.blended(withFraction: accentWeight, of: accent) ?? accent
                color = blended.withAlphaComponent(totalAlpha)
            } else {
                color = base.withAlphaComponent(neutralAlpha)
            }
        }
        return color
    }
}

private struct PanelSurfaceStyleKey: EnvironmentKey {
    static let defaultValue: PanelBackgroundStyle = PanelBackgroundStyle.systemDefault
}

private struct PanelFloatingGlassAppearanceKey: EnvironmentKey {
    static let defaultValue: LiquidGlassAppearance? = nil
}

private struct PanelBoldTextEnabledKey: EnvironmentKey {
    static let defaultValue = true
}

private struct PanelAllTextWeightKey: EnvironmentKey {
    static let defaultValue: PanelTextWeight? = nil
}

extension EnvironmentValues {
    var panelSurfaceStyle: PanelBackgroundStyle {
        get { self[PanelSurfaceStyleKey.self] }
        set { self[PanelSurfaceStyleKey.self] = newValue }
    }

    var panelFloatingGlassAppearance: LiquidGlassAppearance? {
        get { self[PanelFloatingGlassAppearanceKey.self] }
        set { self[PanelFloatingGlassAppearanceKey.self] = newValue }
    }

    var panelBoldTextEnabled: Bool {
        get { self[PanelBoldTextEnabledKey.self] }
        set { self[PanelBoldTextEnabledKey.self] = newValue }
    }

    var panelAllTextWeight: PanelTextWeight? {
        get { self[PanelAllTextWeightKey.self] }
        set { self[PanelAllTextWeightKey.self] = newValue }
    }
}

private struct PanelTitleWeightModifier: ViewModifier {
    let active: Bool
    @Environment(\.panelBoldTextEnabled) private var boldTitles
    @Environment(\.panelAllTextWeight) private var allTextWeight

    func body(content: Content) -> some View {
        content.fontWeight(
            PanelTextWeight.resolvedTitleWeight(
                boldTitles: active && boldTitles,
                allTextWeight: allTextWeight
            )
        )
    }
}

private struct PanelBodyWeightModifier: ViewModifier {
    @Environment(\.panelBoldTextEnabled) private var boldTitles
    @Environment(\.panelAllTextWeight) private var allTextWeight

    func body(content: Content) -> some View {
        content.fontWeight(
            PanelTextWeight.resolvedBodyWeight(
                boldTitles: boldTitles,
                allTextWeight: allTextWeight
            )
        )
    }
}

private struct PanelCaptionWeightModifier: ViewModifier {
    @Environment(\.panelBoldTextEnabled) private var boldTitles
    @Environment(\.panelAllTextWeight) private var allTextWeight

    func body(content: Content) -> some View {
        content.fontWeight(
            PanelTextWeight.resolvedCaptionWeight(
                boldTitles: boldTitles,
                allTextWeight: allTextWeight
            )
        )
    }
}

extension View {
    func panelTitleWeight(active: Bool = true) -> some View {
        modifier(PanelTitleWeightModifier(active: active))
    }

    func panelBodyWeight() -> some View {
        modifier(PanelBodyWeightModifier())
    }

    func panelCaptionWeight() -> some View {
        modifier(PanelCaptionWeightModifier())
    }
}

@available(macOS 26.0, *)
final class AdaptiveTokeiGlassView: NSGlassEffectView {
    var ignoresHitTesting: Bool = false
    var liquidGlassAppearance: LiquidGlassAppearance = .standard {
        didSet {
            guard liquidGlassAppearance != oldValue else { return }
            applyGlassAppearance()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if ignoresHitTesting { return nil }
        return super.hitTest(point)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyGlassAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyGlassAppearance()
    }

    func applyGlassAppearance() {
        let spec = liquidGlassAppearance.resolvedRenderSpec()
        style = spec.glassStyle == .clear ? .clear : .regular
        tintColor = liquidGlassAppearance.resolvedTintColor(for: effectiveAppearance)
    }
}

@available(macOS 26.0, *)
struct FloatingGlassBackdropView: NSViewRepresentable {
    let appearance: LiquidGlassAppearance
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> AdaptiveTokeiGlassView {
        let view = AdaptiveTokeiGlassView(frame: .zero)
        view.ignoresHitTesting = true
        view.cornerRadius = cornerRadius
        view.liquidGlassAppearance = appearance
        view.applyGlassAppearance()
        return view
    }

    func updateNSView(_ nsView: AdaptiveTokeiGlassView, context: Context) {
        nsView.ignoresHitTesting = true
        if nsView.cornerRadius != cornerRadius {
            nsView.cornerRadius = cornerRadius
        }
        if nsView.liquidGlassAppearance != appearance {
            nsView.liquidGlassAppearance = appearance
        } else {
            nsView.applyGlassAppearance()
        }
    }
}

struct FloatingGlassBlockModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var horizontalPadding: CGFloat = 14
    var verticalPadding: CGFloat = 12
    @Environment(\.panelFloatingGlassAppearance) private var floatingGlass
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if let floatingGlass {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background {
                    if #available(macOS 26.0, *) {
                        FloatingGlassBackdropView(
                            appearance: floatingGlass,
                            cornerRadius: cornerRadius
                        )
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        colorScheme == .light
                            ? Color.black.opacity(0.10)
                            : Color.white.opacity(0.12),
                        lineWidth: 0.75
                    )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .light ? 0.10 : 0.24),
                    radius: 10,
                    x: 0,
                    y: 3
                )
        } else {
            content
        }
    }
}

extension View {
    func floatingGlassBlock(
        cornerRadius: CGFloat = 20,
        horizontalPadding: CGFloat = 14,
        verticalPadding: CGFloat = 12
    ) -> some View {
        modifier(FloatingGlassBlockModifier(
            cornerRadius: cornerRadius,
            horizontalPadding: horizontalPadding,
            verticalPadding: verticalPadding
        ))
    }
}

struct PanelBackdropView: View {
    let style: PanelBackgroundStyle
    let glassAppearance: LiquidGlassAppearance
    let scrollable: Bool
    let measuring: Bool

    var body: some View {
        if OffscreenRender.suppressTips {
            Theme.bg
        } else if scrollable || measuring {
            // Live panel backdrop is rendered natively by TokeiPanelContentViewController
            // (NSGlassEffectView / NSVisualEffectView / solid, or clear in floatingCards mode).
            Color.clear
        } else {
            switch style {
            case .liquidGlass:
                if #available(macOS 26.0, *) {
                    FloatingGlassBackdropView(appearance: glassAppearance, cornerRadius: 16)
                } else {
                    VisualEffect(material: .popover)
                }
            case .classicMaterial:
                VisualEffect(material: .popover)
            case .solid:
                Theme.bg
            }
        }
    }
}

struct OffscreenAppearanceModifier: ViewModifier {
    let appearance: TokeiAppearance

    func body(content: Content) -> some View {
        if OffscreenRender.suppressTips, let scheme = appearance.colorScheme {
            content.environment(\.colorScheme, scheme)
        } else {
            content
        }
    }
}

extension View {
    @ViewBuilder
    func applyTokeiColorScheme(_ appearance: TokeiAppearance) -> some View {
        if let scheme = appearance.colorScheme {
            self.environment(\.colorScheme, scheme)
        } else {
            self
        }
    }
}
