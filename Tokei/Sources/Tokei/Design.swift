import SwiftUI

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {
        if v.material != material { v.material = material }
        v.state = .active
    }
}

private class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

struct Tip: NSViewRepresentable {
    let text: String
    func makeNSView(context: Context) -> NSView {
        let v = PassthroughView(); v.toolTip = text; return v
    }
    func updateNSView(_ v: NSView, context: Context) { v.toolTip = text }
}

/// `ImageRenderer` 离屏截图时 NSView 工具提示 overlay 会渲染成破损图标，需跳过。
enum OffscreenRender {
    static var suppressTips = false
}

extension View {
    @ViewBuilder
    func tip(_ text: String) -> some View {
        if OffscreenRender.suppressTips {
            self
        } else {
            overlay(Tip(text: text))
        }
    }
}

// 设计系统:颜色 / 间距 / 圆角集中定义,组件语义化复用。
enum Theme {
    static func fontSize(_ points: CGFloat) -> CGFloat {
        PanelFontSize.scaled(points)
    }

    static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    static let claude = Color(red: 0.92, green: 0.52, blue: 0.40)   // 柔珊瑚
    static let codex  = Color(red: 0.42, green: 0.68, blue: 0.98)   // 天青
    static let skydive = Color(red: 0.28, green: 0.81, blue: 0.76)
    static let gemini = Color(red: 0.62, green: 0.52, blue: 0.92)   // 薰衣草
    static let cursor = adaptive(
        light: NSColor(red: 0.36, green: 0.45, blue: 0.66, alpha: 1),
        dark: NSColor(red: 0.72, green: 0.77, blue: 0.90, alpha: 1)
    )   // 光标银蓝
    static let zed = Color(red: 0.93, green: 0.38, blue: 0.30)      // Zed 珊瑚红
    static let kiro = Color(red: 0.63, green: 0.49, blue: 0.98)
    static let sub2api = Color(red: 0.18, green: 0.78, blue: 0.85)  // API 青
    static let zai = Color(red: 0.38, green: 0.67, blue: 0.98)      // GLM 蓝
    static let grok = adaptive(
        light: NSColor(red: 0.38, green: 0.42, blue: 0.50, alpha: 1),
        dark: NSColor(red: 0.65, green: 0.68, blue: 0.75, alpha: 1)
    )   // 冷灰银
    static let grokBot = Color(red: 0.95, green: 0.40, blue: 0.64)  // 星莓红
    static let doubaoWork = Color(red: 0.35, green: 0.66, blue: 0.98)
    static let qoder = adaptive(
        light: NSColor(red: 0.74, green: 0.55, blue: 0.10, alpha: 1),
        dark: NSColor(red: 0.90, green: 0.75, blue: 0.35, alpha: 1)
    )   // 琥珀金
    static let qoderwork = adaptive(
        light: NSColor(red: 0.60, green: 0.48, blue: 0.12, alpha: 1),
        dark: NSColor(red: 0.75, green: 0.65, blue: 0.30, alpha: 1)
    )  // 暗琥珀
    static let qodercli = adaptive(
        light: NSColor(red: 0.76, green: 0.58, blue: 0.12, alpha: 1),
        dark: NSColor(red: 0.96, green: 0.84, blue: 0.45, alpha: 1)
    )  // 亮琥珀
    static let qodercliCN = Color(red: 0.98, green: 0.62, blue: 0.35) // 橙珊瑚（国内版）
    static let hermes = Color(red: 0.40, green: 0.82, blue: 0.60)   // 翠绿
    static let zcode = Color(red: 0.52, green: 0.80, blue: 0.34)    // 青柠绿
    static let mimocode = Color(red: 0.95, green: 0.50, blue: 0.26) // 暖橙
    static let deveco = Color(red: 0.00, green: 0.49, blue: 1.00)   // 鸿蒙蓝
    static let openclaw = Color(red: 0.85, green: 0.45, blue: 0.68) // 玫红
    static let pi = Color(red: 0.74, green: 0.58, blue: 0.95)       // 柔紫
    static let primeAgent = Color(red: 0.96, green: 0.58, blue: 0.28) // 活力橙
    static let workbuddy = Color(red: 0.25, green: 0.78, blue: 0.72) // 青绿
    static let workbuddyAI = Color(red: 0.36, green: 0.66, blue: 0.94) // 国际版蓝
    static let codebuddy = Color(red: 0.46, green: 0.58, blue: 0.96) // CodeBuddy 蓝紫
    static let deepseekHarness = Color(red: 0.18, green: 0.58, blue: 0.94) // 深海蓝
    static let opencode = adaptive(
        light: NSColor(red: 0.25, green: 0.50, blue: 0.72, alpha: 1),
        dark: NSColor(red: 0.55, green: 0.75, blue: 0.90, alpha: 1)
    ) // 天蓝灰
    static let qwencode = Color(red: 0.48, green: 0.55, blue: 0.95) // 靛蓝
    static let qwenwork = Color(red: 0.24, green: 0.72, blue: 0.68) // 千问青
    static let kimicode = Color(red: 0.20, green: 0.78, blue: 0.66) // 月石青
    // Muse 的蓝色渐变用于浅底标记和卡背，暗底小字和图标单独提亮。
    static let muse = Color(red: 0.34, green: 0.72, blue: 1)
    private static let museBlues = [
        Color(red: 0, green: 0.251, blue: 0.863),
        Color(red: 0, green: 0.392, blue: 0.878),
        Color(red: 0, green: 0.510, blue: 0.984),
    ]
    static let museInk = LinearGradient(colors: museBlues, startPoint: .topLeading, endPoint: .bottomTrailing)
    static let museWash = LinearGradient(
        colors: [museBlues[2].opacity(0.20), museBlues[1].opacity(0.11), museBlues[0].opacity(0.05)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let musecode = Color(red: 0.10, green: 0.42, blue: 0.92) // Meta 蓝
    static let reasonix = Color(red: 0.47, green: 0.54, blue: 0.98)
    static let traeCLI = Color(red: 0.15, green: 0.78, blue: 0.55)
    static let cmdcode = Color(red: 0.22, green: 0.68, blue: 0.32) // 终端绿
    static let copilot = Color(red: 0.54, green: 0.34, blue: 0.90) // GitHub Copilot 紫（#8957E5 系）
    static let devin = Color(red: 0.42, green: 0.47, blue: 0.98)    // 深蓝紫
    static let minimax = Color(red: 0.91, green: 0.25, blue: 0.40)  // MiniMax 玫红

    static let panelWidth: CGFloat = 322
    static let cardPadding: CGFloat = 15
    static let cardRadius: CGFloat = 18
    static let outerPad: CGFloat = 16
    static let floatingOuterPad: CGFloat = 6
    static let floatingBlockSpacing: CGFloat = 6

    static var brand: LinearGradient {
        LinearGradient(colors: [claude.opacity(0.8), claude],
                       startPoint: .leading, endPoint: .trailing)
    }

    static var bg: LinearGradient {
        LinearGradient(
            colors: [
                adaptive(
                    light: NSColor(red: 0.96, green: 0.965, blue: 0.98, alpha: 0.97),
                    dark: NSColor(red: 0.20, green: 0.21, blue: 0.25, alpha: 0.94)
                ),
                adaptive(
                    light: NSColor(red: 0.92, green: 0.93, blue: 0.955, alpha: 0.98),
                    dark: NSColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 0.96)
                ),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    static let tPrimary = adaptive(
        light: NSColor(white: 0.05, alpha: 0.96),
        dark: NSColor.white.withAlphaComponent(0.98)
    )
    static let tSecondary = adaptive(
        light: NSColor(white: 0.10, alpha: 0.80),
        dark: NSColor.white.withAlphaComponent(0.84)
    )
    static let tTertiary = adaptive(
        light: NSColor(white: 0.16, alpha: 0.64),
        dark: NSColor.white.withAlphaComponent(0.64)
    )
    static let surfaceElevated = adaptive(
        light: NSColor.white.withAlphaComponent(0.68),
        dark: NSColor.black.withAlphaComponent(0.24)
    )
    static let surfaceSubtle = adaptive(
        light: NSColor.black.withAlphaComponent(0.05),
        dark: NSColor.white.withAlphaComponent(0.065)
    )
    static let settingsSectionBg = adaptive(
        light: NSColor.white.withAlphaComponent(0.60),
        dark: NSColor.white.withAlphaComponent(0.065)
    )
    static let hairline = adaptive(
        light: NSColor.black.withAlphaComponent(0.085),
        dark: NSColor.white.withAlphaComponent(0.10)
    )
    static let tooltipBg = adaptive(
        light: NSColor(white: 0.985, alpha: 0.96),
        dark: NSColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 0.96)
    )
}

/// The same local, monochrome paths are bundled by the macOS and Tauri builds.
/// No product discovery or network image loading takes place during rendering.
enum ProductArtwork {
    private static let images = NSCache<NSString, NSImage>()

    static func image(_ id: String?) -> NSImage? {
        guard let id, !id.isEmpty, !id.contains("/"), !id.contains(".") else { return nil }
        let name: String
        switch id {
        case "qoderwork", "qodercli", "qodercli_cn": name = "qoder"
        case "workbuddy-ai": name = "workbuddy"
        case "cursor": name = "grok" // Grok Build desktop
        case "qwenwork": name = "qwencode"
        case "musecode": name = "muse"
        default: name = id
        }
        if let cached = images.object(forKey: name as NSString) { return cached }
        let bundle: Bundle
        #if SWIFT_PACKAGE
        bundle = Bundle.main.bundleURL.pathExtension == "app" ? .main : .module
        #else
        bundle = .main
        #endif
        guard let url = bundle.url(forResource: name, withExtension: "svg", subdirectory: "ToolArt/marks"),
              let image = NSImage(contentsOf: url), image.isValid else { return nil }
        image.isTemplate = true
        images.setObject(image, forKey: name as NSString)
        return image
    }
}

// 卡片和分享图共用同一个标题标记。
struct ToolCardMarker: View {
    let toolID: String?
    let tint: Color
    var size: CGFloat = 16

    var body: some View {
        Group {
            if let image = ProductArtwork.image(toolID) {
                Image(nsImage: image).resizable().renderingMode(.template).scaledToFit()
            } else {
                Image(systemName: "square.grid.2x2.fill").resizable().scaledToFit()
            }
        }
        .foregroundStyle(tint)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// 毛玻璃之上的浮起卡片:淡色填充 + 渐变描边 + 柔和投影。
struct Card<Content: View>: View {
    var tint: Color
    var wash: LinearGradient? = nil
    var liftsOnHover = true
    @ViewBuilder var content: () -> Content
    @State private var hover = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.panelSurfaceStyle) private var surfaceStyle
    @Environment(\.panelFloatingGlassAppearance) private var floatingGlass

    private var baseFill: Color {
        let isLight = colorScheme == .light
        switch surfaceStyle {
        case .liquidGlass:
            return isLight ? Color.white.opacity(0.46) : Color.white.opacity(0.065)
        case .classicMaterial:
            return isLight ? Color.white.opacity(0.58) : Color.black.opacity(0.22)
        case .solid:
            return isLight ? Color(nsColor: .controlBackgroundColor) : Color.black.opacity(0.28)
        }
    }

    private var tintOpacity: Double {
        let isLight = colorScheme == .light
        switch surfaceStyle {
        case .liquidGlass: return isLight ? 0.085 : 0.09
        case .classicMaterial: return isLight ? 0.075 : 0.08
        case .solid: return isLight ? 0.06 : 0.08
        }
    }

    private var topHighlightOpacity: Double {
        colorScheme == .light ? 0.42 : (surfaceStyle == .liquidGlass ? 0.09 : 0.05)
    }

    private var borderColors: [Color] {
        if colorScheme == .light {
            return [tint.opacity(0.32), Color.black.opacity(0.08)]
        }
        let top = surfaceStyle == .liquidGlass ? tint.opacity(0.44) : tint.opacity(0.38)
        let bottom = surfaceStyle == .liquidGlass ? Color.white.opacity(0.10) : tint.opacity(0.05)
        return [top, bottom]
    }

    private var shadowOpacity: Double {
        if colorScheme == .light {
            return hover ? 0.14 : 0.08
        }
        return hover ? 0.40 : 0.26
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(Theme.cardPadding)
            .background {
                if let floatingGlass {
                    ZStack {
                        if #available(macOS 26.0, *) {
                            FloatingGlassBackdropView(
                                appearance: floatingGlass,
                                cornerRadius: Theme.cardRadius
                            )
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                        if let wash {
                            shape.fill(wash)
                        } else {
                            shape.fill(tint.opacity(colorScheme == .light ? 0.08 : 0.09))
                        }
                    }
                    .clipShape(shape)
                } else {
                    shape
                        .fill(baseFill)
                        .overlay {
                            if let wash { shape.fill(wash) }
                            else { shape.fill(tint.opacity(tintOpacity)) }
                        }
                        .overlay(alignment: .top) {
                            shape
                                .fill(LinearGradient(
                                    colors: [Color.white.opacity(topHighlightOpacity), .clear],
                                    startPoint: .top, endPoint: .center))
                        }
                }
            }
            .overlay(
                shape
                    .strokeBorder(
                        LinearGradient(colors: borderColors,
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(shadowOpacity),
                    radius: hover ? 14 : 10, x: 0, y: hover ? 7 : 4)
            .scaleEffect(hover ? 1.012 : 1)
            .onHover { if liftsOnHover { hover = $0 } }
            .animation(.easeOut(duration: 0.18), value: hover)
    }
}

struct MeasuredAtWidth: Layout {
    var width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: proposal.height)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                              proposal: ProposedViewSize(width: width, height: bounds.height))
    }
}

// 命中率环形仪表 —— 卡片视觉焦点之一。
struct RingGauge: View {
    var value: Double            // 0...100
    var tint: Color
    var size: CGFloat = 40
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.10), lineWidth: 4.5)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, value / 100)))
                .stroke(tint.gradient, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(0.35), radius: 4)
            VStack(spacing: -1) {
                Text("\(Int(value.rounded()))")
                    .font(.system(size: size * 0.30, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("%")
                    .font(.system(size: size * 0.16, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.18), value: value)
    }
}

// 细进度条(配额用)。
struct MiniBar: View {
    var value: Double            // 0...100
    var tint: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.09))
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: max(3, geo.size.width * min(1, value / 100)))
            }
        }
        .frame(height: 5)
        .animation(.easeOut(duration: 0.18), value: value)
    }
}

// MARK: - StatusTrio-inspired Hover & macOS Settings Chrome

private struct PanelHoverHighlightModifier: ViewModifier {
    let cornerRadius: CGFloat
    var washInset: CGFloat = 3

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelSurfaceStyle) private var surfaceStyle
    @State private var isHovering = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    func body(content: Content) -> some View {
        content
            .background {
                wash
                    .padding(-washInset)
                    .allowsHitTesting(false)
            }
            .onHover { isHovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovering)
    }

    @ViewBuilder
    private var wash: some View {
        if #available(macOS 26.0, *), surfaceStyle == .liquidGlass {
            if isHovering && isEnabled {
                shape.fill(.clear).glassEffect(.regular.interactive(), in: shape)
            }
        } else {
            shape.fill(Color.primary.opacity(isHovering && isEnabled ? 0.08 : 0))
        }
    }
}

extension View {
    func panelHoverHighlight(cornerRadius: CGFloat = 8, washInset: CGFloat = 3) -> some View {
        modifier(PanelHoverHighlightModifier(cornerRadius: cornerRadius, washInset: washInset))
    }
}

struct PanelHoverButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 8
    var washInset: CGFloat = 3

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .panelHoverHighlight(cornerRadius: cornerRadius, washInset: washInset)
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

extension ButtonStyle where Self == PanelHoverButtonStyle {
    static var panelHover: PanelHoverButtonStyle { PanelHoverButtonStyle() }
}

struct TokeiSettingsIcon: View {
    let symbol: String
    var tint: Color = .accentColor
    var size: CGFloat = 24

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(tint.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.50, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

struct TokeiSettingsDivider: View {
    var inset: CGFloat = 50

    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 0.75)
            .padding(.leading, inset)
    }
}

struct TokeiSettingsRow<Trailing: View>: View {
    let symbol: String
    var tint: Color = .accentColor
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            TokeiSettingsIcon(symbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: Theme.fontSize(12.5)))
                    .panelBodyWeight()
                    .foregroundStyle(Theme.tPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: Theme.fontSize(10.5)))
                        .foregroundStyle(Theme.tTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct TokeiSettingsGroup<Content: View>: View {
    var title: String? = nil
    var footnote: String? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.panelFloatingGlassAppearance) private var floatingGlass
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                Text(title)
                    .font(.system(size: Theme.fontSize(11.5)))
                    .panelTitleWeight()
                    .foregroundStyle(Theme.tSecondary)
                    .padding(.horizontal, 4)
            }
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: floatingGlass == nil ? 14 : 18, style: .continuous)
                if let floatingGlass {
                    Group {
                        if #available(macOS 26.0, *) {
                            FloatingGlassBackdropView(appearance: floatingGlass, cornerRadius: 18)
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                    }
                    .clipShape(shape)
                    .overlay(
                        shape.strokeBorder(
                            colorScheme == .light ? Color.black.opacity(0.10) : Color.white.opacity(0.12),
                            lineWidth: 0.75
                        )
                    )
                    .shadow(
                        color: Color.black.opacity(colorScheme == .light ? 0.10 : 0.22),
                        radius: 10, x: 0, y: 3
                    )
                } else {
                    shape
                        .fill(Theme.settingsSectionBg)
                        .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.75))
                }
            }
            if let footnote, !footnote.isEmpty {
                Text(footnote)
                    .font(.system(size: Theme.fontSize(10.5)))
                    .foregroundStyle(Theme.tTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

// 排行条:细 Capsule + 中性轨道,对数刻度。模型/项目共用。
struct StatBar: View {
    var name: String
    var tokens: Int
    var cost_cny: Double? = nil
    var cost: Double?
    var maxTokens: Double
    var tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(name).font(.system(size: Theme.fontSize(12)))
                    .panelBodyWeight()
                    .foregroundStyle(Theme.tPrimary).lineLimit(1)
                Spacer(minLength: 8)
                Text(Fmt.human(tokens)).font(.system(size: Theme.fontSize(10.5), design: .monospaced))
                    .panelCaptionWeight()
                    .foregroundStyle(Theme.tTertiary)
                Group {
                    if let cost { Text(nativeMoney(cost, cost_cny)) }
                    else { Text("—").help(L("明细与汇总有差异")) }
                }
                .font(.system(size: Theme.fontSize(11), design: .monospaced))
                .panelTitleWeight()
                .panelAccentTextColor(Theme.tSecondary)
            }
            GeometryReader { geo in
                let ratio = maxTokens > 0 ? (Double(tokens) / maxTokens).squareRoot() : 0
                Capsule().fill(LinearGradient(colors: [tint.opacity(0.5), tint],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(5, geo.size.width * CGFloat(ratio)), height: 5)
            }
            .frame(height: 5)
        }
    }
}

enum CardNumber {
    static func text(_ value: String, size: CGFloat, weight: Font.Weight = .regular,
                     design: Font.Design = .monospaced) -> Text {
        let font = Font.system(size: size, weight: weight, design: design)
        guard let last = value.last, last == "亿" || last == "億" else { // l10n-ignore
            return Text(verbatim: value).font(font)
        }
        let digits = Text(verbatim: String(value.dropLast())).font(font)
        let unit = Text(verbatim: String(last))
            .font(.system(size: size * 0.83, weight: weight, design: design))
            .baselineOffset(size * 0.075)
        return Text("\(digits)\(unit)")
    }
}

// 指标格子:图标 + 标签 + 等宽数值。
struct MetricCell: View {
    var icon: String
    var label: String
    var value: String
    var tint: Color
    /// 有说明时标签后面带个提示图标，悬停整格显示说明。
    var help: String? = nil
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: Theme.fontSize(10), weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 23, height: 23)
                .background(Circle().fill(tint.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 3) {
                    Text(label)
                        .font(.system(size: Theme.fontSize(10)))
                        .panelCaptionWeight()
                    if help != nil {
                        Image(systemName: "info.circle")
                            .font(.system(size: Theme.fontSize(8.5)))
                    }
                }
                .foregroundStyle(Theme.tTertiary)
                CardNumber.text(value, size: Theme.fontSize(13))
                    .panelTitleWeight()
                    .panelAccentTextColor(Theme.tPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .help(help ?? "")
    }
}

struct RingMetricCell: View {
    var value: Double
    var label: String
    var tint: Color
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.10), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: max(0.001, min(1, value / 100)))
                    .stroke(tint.gradient, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 23, height: 23)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: Theme.fontSize(10)))
                    .panelCaptionWeight()
                    .foregroundStyle(Theme.tTertiary)
                Text("\(Int(value.rounded()))%")
                    .font(.system(size: Theme.fontSize(13), design: .monospaced))
                    .panelTitleWeight()
                    .panelAccentTextColor(Theme.tPrimary)
            }
            Spacer(minLength: 0)
        }
        .animation(.easeOut(duration: 0.18), value: value)
    }
}

// 大号成本焦点行。
struct CostHeadline: View {
    var value: String
    var caption: String
    var tint: Color
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            CardNumber.text(value, size: Theme.fontSize(24), design: .rounded)
                .panelTitleWeight()
                .panelAccentTextColor(Theme.tPrimary)
                .contentTransition(.numericText())
            Text(caption)
                .font(.system(size: Theme.fontSize(10.5)))
                .panelCaptionWeight()
                .foregroundStyle(Theme.tTertiary)
            Spacer(minLength: 0)
        }
    }
}

// 自定义滑动分段控件(替代原生 segmented),选中态滑动高亮。
struct SegmentedTabs: View {
    @Binding var sel: RangeKey
    // 高亮跟着 sel 走会等数据重载完才动,点下去像没反应。本地状态先动,再回同步。
    @State private var highlighted: RangeKey
    @Namespace private var ns

    let compact: Bool

    init(sel: Binding<RangeKey>, compact: Bool) {
        self.compact = compact
        _sel = sel
        _highlighted = State(initialValue: sel.wrappedValue)
    }

    private func row(_ keys: ArraySlice<RangeKey>) -> some View {
        HStack(spacing: 2) {
            ForEach(keys) { k in
                let on = k == highlighted
                Text(k.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .font(.system(size: Theme.fontSize(12)))
                    .panelTitleWeight(active: on)
                    .foregroundStyle(on ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.surfaceElevated)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(Theme.hairline, lineWidth: 0.75))
                                .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
                                .matchedGeometryEffect(id: "seg", in: ns)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard sel != k else { return }
                        // 高亮块照常做弹簧动画，但页面切换本身必须留在动画之外。
                        //
                        // 两者写在同一个闭包里时，SwiftUI 会把它们并进同一个事务，
                        // 于是整块面板的布局跟着弹簧一起动。面板是挂在菜单栏按钮上的
                        // NSPopover，开着的时候做动画式布局会让 AppKit 重新挑选屏幕和
                        // 锚点——在全屏 Space 与外接显示器下会把面板甩到屏幕边上。
                        // main.swift 里的 sizingOptions = [] 与 animates = false 堵的是
                        // 同一件事的另外两个入口，这里是第三个。
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            highlighted = k
                        }
                        var pageChange = Transaction()
                        pageChange.disablesAnimations = true
                        withTransaction(pageChange) { sel = k }
                    }
            }
        }
    }

    var body: some View {
        let keys = RangeKey.displayCases
        // Keep the same row count when the selected label changes weight.
        VStack(spacing: 2) {
            if compact && keys.contains(where: { $0.label.count > 4 }) {
                row(keys.prefix(3))
                row(keys.dropFirst(3))
            } else {
                row(keys[...])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.055))
        )
        .floatingGlassBlock(cornerRadius: 13, horizontalPadding: 3, verticalPadding: 3)
        .onChange(of: sel) { value in
            guard highlighted != value else { return }
            highlighted = value
        }
    }
}

// 底部图标按钮,带 hover 高亮。
struct IconButton: View {
    var icon: String
    var label: String
    var compact = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: Theme.fontSize(compact ? 12 : 10.5), weight: .semibold))
                if !compact {
                    Text(label)
                        .font(.system(size: Theme.fontSize(11.5)))
                        .panelBodyWeight()
                }
            }
            .foregroundStyle(Theme.tSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.panelHover)
        .accessibilityLabel(Text(label))
        .help(label)
    }
}
