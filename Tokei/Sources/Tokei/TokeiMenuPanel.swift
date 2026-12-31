import AppKit
import SwiftUI

private final class SolidPanelBackgroundView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyColor()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColor()
    }

    private func applyColor() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let color = isDark
                ? NSColor(red: 0.14, green: 0.15, blue: 0.18, alpha: 0.98)
                : NSColor.windowBackgroundColor
            layer?.backgroundColor = color.cgColor
        }
    }
}

@MainActor
final class TokeiPanelContentViewController: NSViewController {
    static let cornerRadius: CGFloat = 22

    let hostingController: NSViewController
    private(set) var backgroundStyle: PanelBackgroundStyle
    private(set) var liquidGlassAppearance: LiquidGlassAppearance
    private var backgroundView: NSView?
    private var installedEffectiveStyle: PanelBackgroundStyle?
    private var installedUsesFloatingGlassCards: Bool?

    init(
        hostingController: NSViewController,
        backgroundStyle: PanelBackgroundStyle = PanelBackgroundStyle.current,
        liquidGlassAppearance: LiquidGlassAppearance = LiquidGlassAppearance.persisted()
    ) {
        self.hostingController = hostingController
        self.backgroundStyle = backgroundStyle
        self.liquidGlassAppearance = liquidGlassAppearance
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var effectiveBackgroundStyle: PanelBackgroundStyle {
        PanelBackgroundStyle.renderStyle(
            for: backgroundStyle,
            reduceTransparency: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        )
    }

    var usesFloatingGlassCards: Bool {
        effectiveBackgroundStyle == .liquidGlass
            && liquidGlassAppearance.layout == .floatingCards
    }

    override func loadView() {
        let container = NSView(frame: .zero)
        container.wantsLayer = true
        view = container
        addChild(hostingController)
        installBackground(in: container)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        syncWindowShadow()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let container: NSView
        if #available(macOS 26.0, *), let glass = backgroundView as? NSGlassEffectView {
            container = hostingController.view.superview ?? glass
        } else {
            container = view
        }
        hostingController.view.frame = container.bounds
    }

    func applyStyle(
        backgroundStyle: PanelBackgroundStyle,
        liquidGlassAppearance: LiquidGlassAppearance
    ) {
        let previousEffective = installedEffectiveStyle
        let previousFloating = installedUsesFloatingGlassCards
        self.backgroundStyle = backgroundStyle
        self.liquidGlassAppearance = liquidGlassAppearance
        guard isViewLoaded else { return }

        if effectiveBackgroundStyle != previousEffective
            || usesFloatingGlassCards != previousFloating {
            installBackground(in: view)
            return
        }
        if #available(macOS 26.0, *), let glass = backgroundView as? AdaptiveTokeiGlassView {
            glass.liquidGlassAppearance = liquidGlassAppearance
        }
    }

    func refreshForSystemChanges() {
        guard isViewLoaded else { return }
        if effectiveBackgroundStyle != installedEffectiveStyle
            || usesFloatingGlassCards != installedUsesFloatingGlassCards {
            installBackground(in: view)
            return
        }
        if #available(macOS 26.0, *), let glass = backgroundView as? AdaptiveTokeiGlassView {
            glass.applyGlassAppearance()
        }
    }

    private func syncWindowShadow() {
        view.window?.hasShadow = !usesFloatingGlassCards
        view.window?.invalidateShadow()
    }

    private func installBackground(in container: NSView) {
        installedEffectiveStyle = effectiveBackgroundStyle
        installedUsesFloatingGlassCards = usesFloatingGlassCards
        backgroundView?.removeFromSuperview()
        backgroundView = nil
        hostingController.view.removeFromSuperview()

        if usesFloatingGlassCards {
            container.layer?.cornerRadius = 0
            container.layer?.masksToBounds = false
            hostingController.view.frame = container.bounds
            hostingController.view.autoresizingMask = [.width, .height]
            container.addSubview(hostingController.view)
            syncWindowShadow()
            return
        }

        container.layer?.cornerRadius = Self.cornerRadius
        container.layer?.masksToBounds = true
        let background = makeBackgroundView(in: container)
        background.autoresizingMask = [.width, .height]
        container.addSubview(background)
        backgroundView = background

        if hostingController.view.superview == nil {
            hostingController.view.frame = container.bounds
            hostingController.view.autoresizingMask = [.width, .height]
            container.addSubview(hostingController.view)
        }
        syncWindowShadow()
    }

    private func makeBackgroundView(in container: NSView) -> NSView {
        switch effectiveBackgroundStyle {
        case .liquidGlass:
            if #available(macOS 26.0, *) {
                let glass = AdaptiveTokeiGlassView(frame: container.bounds)
                glass.cornerRadius = Self.cornerRadius
                glass.liquidGlassAppearance = liquidGlassAppearance
                glass.applyGlassAppearance()
                let glassContent = NSView(frame: glass.bounds)
                glassContent.autoresizingMask = [.width, .height]
                hostingController.view.frame = glassContent.bounds
                hostingController.view.autoresizingMask = [.width, .height]
                glassContent.addSubview(hostingController.view)
                glass.contentView = glassContent
                return glass
            }
            return makeClassicMaterialBackground(in: container)
        case .classicMaterial:
            return makeClassicMaterialBackground(in: container)
        case .solid:
            let solid = SolidPanelBackgroundView(frame: container.bounds)
            solid.layer?.cornerRadius = Self.cornerRadius
            solid.layer?.masksToBounds = true
            return solid
        }
    }

    private func makeClassicMaterialBackground(in container: NSView) -> NSView {
        let effect = NSVisualEffectView(frame: container.bounds)
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = Self.cornerRadius
        effect.layer?.masksToBounds = true
        return effect
    }
}

@MainActor
final class TokeiMenuPanel: NSPanel {
    nonisolated static let anchorGap: CGFloat = 6
    nonisolated static let screenMargin: CGFloat = 8

    let panelContentController: TokeiPanelContentViewController
    var onDidShow: (() -> Void)?
    var onDidClose: (() -> Void)?

    private(set) var isShown = false
    private(set) var anchorScreenFrame: NSRect?
    private var anchorCenterX: CGFloat?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(hostingController: NSViewController) {
        let contentController = TokeiPanelContentViewController(hostingController: hostingController)
        self.panelContentController = contentController
        super.init(
            contentRect: NSRect(origin: .zero, size: PanelPlacement.provisionalSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = !contentController.usesFloatingGlassCards
        level = .statusBar
        hidesOnDeactivate = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        contentViewController = contentController
    }

    nonisolated static func anchoredFrame(
        buttonRect: NSRect,
        contentSize: CGSize,
        visibleFrame: NSRect
    ) -> NSRect {
        let maxX = visibleFrame.maxX - contentSize.width - screenMargin
        let minX = visibleFrame.minX + screenMargin
        let idealX = buttonRect.midX - contentSize.width / 2
        let clampedX = minX <= maxX ? min(max(idealX, minX), maxX) : visibleFrame.minX
        let topY = min(buttonRect.minY - anchorGap, visibleFrame.maxY - screenMargin)
        let originY = max(visibleFrame.minY + screenMargin, topY - contentSize.height)
        return NSRect(x: clampedX.rounded(), y: originY.rounded(),
                      width: contentSize.width.rounded(.up),
                      height: contentSize.height.rounded(.up))
    }

    func show(anchoredTo button: NSStatusBarButton, contentSize: CGSize, makeKey shouldMakeKey: Bool = true) {
        guard let buttonWindow = button.window, let screen = buttonWindow.screen else { return }
        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        anchorScreenFrame = screen.frame
        anchorCenterX = buttonRect.midX
        let targetFrame = Self.anchoredFrame(
            buttonRect: buttonRect,
            contentSize: contentSize,
            visibleFrame: screen.visibleFrame
        )
        setFrame(targetFrame, display: true)
        let animateOpen = !isShown && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if animateOpen {
            alphaValue = 0
        } else {
            alphaValue = 1
        }
        orderFrontRegardless()
        if shouldMakeKey {
            makeKey()
        }
        if animateOpen {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = 1
            }
        }
        if !isShown {
            isShown = true
            onDidShow?()
        }
    }

    func updateSize(_ contentSize: CGSize, relativeTo button: NSStatusBarButton?) {
        guard isShown else { return }
        let visibleFrame = screen?.visibleFrame
            ?? button?.window?.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let centerX: CGFloat
        if let button, let bw = button.window {
            let rect = bw.convertToScreen(button.convert(button.bounds, to: nil))
            centerX = rect.midX
            anchorCenterX = centerX
        } else {
            centerX = anchorCenterX ?? frame.midX
        }
        let maxX = visibleFrame.maxX - contentSize.width - Self.screenMargin
        let minX = visibleFrame.minX + Self.screenMargin
        let idealX = centerX - contentSize.width / 2
        let clampedX = minX <= maxX ? min(max(idealX, minX), maxX) : visibleFrame.minX
        let topY = min(frame.maxY, visibleFrame.maxY - Self.screenMargin)
        let originY = max(visibleFrame.minY + Self.screenMargin, topY - contentSize.height)
        let nextFrame = NSRect(
            x: clampedX.rounded(),
            y: originY.rounded(),
            width: contentSize.width.rounded(.up),
            height: contentSize.height.rounded(.up)
        )
        setFrame(nextFrame, display: true)
        invalidateShadow()
    }

    func followAnchor(of button: NSStatusBarButton) {
        guard isShown, let bw = button.window, let scr = bw.screen,
              anchorScreenFrame == nil || anchorScreenFrame == scr.frame else { return }
        let buttonRect = bw.convertToScreen(button.convert(button.bounds, to: nil))
        guard PopoverAnchorGeometry.visibleButtonRect(
            buttonRect,
            screen: scr.frame,
            menuBarHeight: max(NSStatusBar.system.thickness, bw.frame.height)
        ) != nil else { return }
        anchorCenterX = buttonRect.midX
        updateSize(frame.size, relativeTo: button)
    }

    static func configureColorPanel() {
        let colorPanel = NSColorPanel.shared
        colorPanel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        colorPanel.hidesOnDeactivate = false
        colorPanel.collectionBehavior.formUnion([.moveToActiveSpace, .fullScreenAuxiliary])
    }

    func dismiss() {
        guard isShown else { return }
        isShown = false
        anchorScreenFrame = nil
        anchorCenterX = nil
        if NSColorPanel.sharedColorPanelExists && NSColorPanel.shared.isVisible {
            NSColorPanel.shared.orderOut(nil)
        }
        alphaValue = 1
        orderOut(nil)
        onDidClose?()
        NotificationCenter.default.post(name: NSPopover.didCloseNotification, object: nil)
    }
}
