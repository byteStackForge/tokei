import XCTest
@testable import Tokei

final class PanelAppearanceAndSpaceTests: XCTestCase {
    func testAppearanceDefaultsToSystem() {
        let suite = UserDefaults(suiteName: "PanelAppearanceAndSpaceTests.\(UUID().uuidString)")!
        XCTAssertEqual(TokeiAppearance.persisted(in: suite), .system)
        XCTAssertNil(TokeiAppearance.system.nsAppearance)
        XCTAssertEqual(TokeiAppearance.light.colorScheme, .light)
        XCTAssertEqual(TokeiAppearance.dark.colorScheme, .dark)
    }

    func testPanelAccentTextColorResolutionAndPersistence() throws {
        let suiteName = "PanelAccentTextColorTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(PanelAccentTextColorMode.persisted(in: defaults), .styleDefault)
        XCTAssertEqual(PanelAccentTextColorMode.persistedCustomHex(in: defaults), "#FFFFFF")
        for mode in PanelAccentTextColorMode.allCases {
            XCTAssertEqual(mode.menuBarEquivalent.rawValue, mode.rawValue)
        }

        defaults.set(PanelAccentTextColorMode.black.rawValue, forKey: PanelAccentTextColorMode.defaultsKey)
        XCTAssertEqual(PanelAccentTextColorMode.persisted(in: defaults), .black)

        let custom = PanelAccentTextColorMode.custom.resolvedColor(
            default: .red,
            customHex: "#336699"
        )
        let components = try XCTUnwrap(NSColor(custom).usingColorSpace(.sRGB))
        XCTAssertEqual(components.redComponent, 0x33 / 255.0, accuracy: 0.001)
        XCTAssertEqual(components.greenComponent, 0x66 / 255.0, accuracy: 0.001)
        XCTAssertEqual(components.blueComponent, 0x99 / 255.0, accuracy: 0.001)
    }

    func testPanelBackgroundStyleReduceTransparencyForcesSolid() {
        XCTAssertEqual(
            PanelBackgroundStyle.renderStyle(for: .liquidGlass, reduceTransparency: true),
            .solid
        )
        XCTAssertEqual(
            PanelBackgroundStyle.renderStyle(for: .classicMaterial, reduceTransparency: true),
            .solid
        )
        XCTAssertEqual(
            PanelBackgroundStyle.renderStyle(for: .classicMaterial, reduceTransparency: false),
            .classicMaterial
        )
    }

    func testLiquidGlassPresetSpecs() {
        let frosted = LiquidGlassAppearance(translucency: 25, layout: .unified)
        XCTAssertEqual(frosted.resolvedRenderSpec().glassStyle, .regular)
        XCTAssertGreaterThan(frosted.resolvedRenderSpec().neutralTintAlpha, 0)

        let standard = LiquidGlassAppearance(translucency: 50, layout: .unified)
        XCTAssertEqual(standard.resolvedRenderSpec().glassStyle, .regular)
        XCTAssertEqual(standard.resolvedRenderSpec().neutralTintAlpha, 0.26, accuracy: 0.0001)

        let belowStandard = LiquidGlassAppearance(translucency: 49).resolvedRenderSpec()
        let aboveStandard = LiquidGlassAppearance(translucency: 51).resolvedRenderSpec()
        XCTAssertEqual(belowStandard.glassStyle, .regular)
        XCTAssertEqual(aboveStandard.glassStyle, .clear)
        XCTAssertEqual(
            belowStandard.neutralTintAlpha - standard.resolvedRenderSpec().neutralTintAlpha,
            0.0084,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            standard.resolvedRenderSpec().neutralTintAlpha - aboveStandard.neutralTintAlpha,
            0.0052,
            accuracy: 0.0001
        )

        let alphas = [0, 25, 49, 50, 51, 75, 100].map {
            LiquidGlassAppearance(translucency: Double($0)).resolvedRenderSpec().neutralTintAlpha
        }
        for (previous, next) in zip(alphas, alphas.dropFirst()) {
            XCTAssertGreaterThan(previous, next)
        }

        let clear = LiquidGlassAppearance(translucency: 85, layout: .floatingCards)
        XCTAssertEqual(clear.resolvedRenderSpec().glassStyle, .clear)
        XCTAssertEqual(clear.layout, .floatingCards)
    }

    func testMenuPanelAnchoredFrameClampsWithinVisibleScreen() {
        let visible = NSRect(x: 0, y: 0, width: 1440, height: 875)
        let rightEdgeButton = NSRect(x: 1380, y: 875, width: 40, height: 25)
        let frame = TokeiMenuPanel.anchoredFrame(
            buttonRect: rightEdgeButton,
            contentSize: CGSize(width: 640, height: 500),
            visibleFrame: visible
        )
        XCTAssertLessThanOrEqual(frame.maxX, visible.maxX - TokeiMenuPanel.screenMargin + 0.5)
        XCTAssertGreaterThanOrEqual(frame.minX, visible.minX + TokeiMenuPanel.screenMargin - 0.5)
        XCTAssertGreaterThanOrEqual(frame.minY, visible.minY + TokeiMenuPanel.screenMargin - 0.5)
    }

    func testSpaceTransitionDetectionTriggersOnAnimationStart() {
        let prev = ["d1": DisplaySpaceState(spaceID: 1, isAnimating: false)]
        let next = ["d1": DisplaySpaceState(spaceID: 1, isAnimating: true)]
        XCTAssertTrue(SpaceTransitionMonitor.didBeginSpaceTransition(from: prev, to: next))
    }

    func testSpaceTransitionDetectionTriggersOnSpaceIDChange() {
        let prev = ["d1": DisplaySpaceState(spaceID: 1, isAnimating: false)]
        let next = ["d1": DisplaySpaceState(spaceID: 2, isAnimating: false)]
        XCTAssertTrue(SpaceTransitionMonitor.didBeginSpaceTransition(from: prev, to: next))
    }

    func testSpaceTransitionDetectionTriggersOnDockWindowBurst() {
        let states = ["d1": DisplaySpaceState(spaceID: 1, isAnimating: false)]
        XCTAssertFalse(SpaceTransitionMonitor.didBeginSpaceTransition(
            from: states, to: states, baselineDockWindowCount: 5, currentDockWindowCount: 8
        ))
        XCTAssertTrue(SpaceTransitionMonitor.didBeginSpaceTransition(
            from: states, to: states, baselineDockWindowCount: 5, currentDockWindowCount: 9
        ))
    }

    func testSpaceTransitionDetectionIgnoresSteadyState() {
        let states = ["d1": DisplaySpaceState(spaceID: 1, isAnimating: false)]
        XCTAssertFalse(SpaceTransitionMonitor.didBeginSpaceTransition(
            from: states, to: states, baselineDockWindowCount: 5, currentDockWindowCount: 5
        ))
    }

    func testPanelLayoutContextRefitsOnSameWidthPageSwitch() {
        let layout = PanelLayoutContext(contentSize: CGSize(width: 640, height: 480))
        var refitCount = 0
        layout.onPageWidthChange = { refitCount += 1 }

        layout.pageDidChange("projects", width: 640)
        XCTAssertEqual(refitCount, 1)

        layout.pageDidChange("dashboard", width: 640)
        XCTAssertEqual(refitCount, 2)

        layout.pageDidChange("dashboard", width: 640)
        XCTAssertEqual(refitCount, 2)
    }

    func testExchangeRateParsingAndCurrencyFormatting() {
        let json = Data(#"{"rates":{"CNY":7.2345}}"#.utf8)
        let parsed = ExchangeRateStore.parseUsdToCny(from: json)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed ?? 0, 7.2345, accuracy: 0.0001)

        XCTAssertNil(ExchangeRateStore.parseUsdToCny(from: Data(#"{"rates":{"CNY":0.5}}"#.utf8)))

        XCTAssertEqual(
            ExchangeRateStore.formatMoney(usd: 10, cny: nil, mode: .cny, rate: 7.25),
            "¥72.50"
        )
        XCTAssertEqual(
            ExchangeRateStore.formatMoney(usd: 10, cny: nil, mode: .usdAndCny, rate: 7.25),
            "$10.00 · ¥72.50"
        )
        XCTAssertEqual(
            ExchangeRateStore.formatMoney(usd: 10, cny: 5, mode: .cny, rate: 7.25),
            "¥77.50"
        )
        XCTAssertEqual(
            ExchangeRateStore.formatMoney(usd: 10, cny: nil, mode: .native, rate: 7.25),
            "$10.00"
        )
    }

    func testMenuBarTextColorResolutionAndHexConversion() {
        let parsed = MenuBarTextColorMode.nsColor(fromHex: "#34A853")
        XCTAssertNotNil(parsed)
        XCTAssertEqual(MenuBarTextColorMode.hexString(from: parsed!), "#34A853")
        XCTAssertNil(MenuBarTextColorMode.nsColor(fromHex: "invalid"))

        XCTAssertEqual(
            MenuBarTextColorMode.resolvedNSColor(defaultColor: .systemBlue, mode: .styleDefault, customHex: "#FF0000"),
            .systemBlue
        )
        XCTAssertEqual(
            MenuBarTextColorMode.resolvedNSColor(defaultColor: .systemBlue, mode: .system, customHex: "#FF0000"),
            .labelColor
        )
        XCTAssertEqual(
            MenuBarTextColorMode.resolvedNSColor(defaultColor: .systemBlue, mode: .white, customHex: "#FF0000"),
            .white
        )
        XCTAssertEqual(
            MenuBarTextColorMode.resolvedNSColor(defaultColor: .systemBlue, mode: .black, customHex: "#FF0000"),
            .black
        )
    }

    func testOpenPagePreferenceDefaultsAndResolution() {
        let suiteName = "tokei.openpage.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(PanelOpenPageMode.persisted(in: defaults), .lastVisited)
        XCTAssertEqual(PanelLandingPage.persistedFixed(in: defaults), .cards)
        XCTAssertEqual(PanelLandingPage.resolvedPageOnOpen(currentPage: nil, in: defaults), .cards)

        PanelLandingPage.saveLastVisited(PanelLandingPage.quotaHistory.rawValue, in: defaults)
        XCTAssertEqual(PanelLandingPage.resolvedPageOnOpen(currentPage: nil, in: defaults), .quotaHistory)
        XCTAssertEqual(
            PanelLandingPage.resolvedPageOnOpen(currentPage: PanelLandingPage.dashboard.rawValue, in: defaults),
            .dashboard
        )

        defaults.set(PanelOpenPageMode.fixed.rawValue, forKey: PanelOpenPageMode.defaultsKey)
        defaults.set(PanelLandingPage.projects.rawValue, forKey: PanelLandingPage.fixedDefaultsKey)
        XCTAssertEqual(
            PanelLandingPage.resolvedPageOnOpen(currentPage: PanelLandingPage.settings.rawValue, in: defaults),
            .projects
        )

        let layout = PanelLayoutContext(contentSize: CGSize(width: 640, height: 480))
        var refitCount = 0
        layout.onPageWidthChange = { refitCount += 1 }
        layout.setPageForOpen(PanelLandingPage.quotaHistory.rawValue)
        XCTAssertEqual(layout.page, PanelLandingPage.quotaHistory.rawValue)
        XCTAssertEqual(layout.openGeneration, 1)
        XCTAssertEqual(refitCount, 0)
    }

    func testPanelTextWeightAndAccentTint() {
        XCTAssertEqual(
            PanelTextWeight.resolvedTitleWeight(boldTitles: true, allTextWeight: nil),
            .bold
        )
        XCTAssertEqual(
            PanelTextWeight.resolvedTitleWeight(boldTitles: true, allTextWeight: .semibold),
            .heavy
        )
        XCTAssertEqual(
            PanelTextWeight.resolvedBodyWeight(boldTitles: false, allTextWeight: nil),
            .regular
        )

        let tinted = LiquidGlassAppearance(
            translucency: 50,
            usesAccentTint: true,
            layout: .unified
        )
        XCTAssertGreaterThan(tinted.resolvedRenderSpec().accentTintAlpha, 0)
        XCTAssertEqual(
            LiquidGlassAppearance(translucency: 50, layout: .unified)
                .resolvedRenderSpec().accentTintAlpha,
            0
        )
    }

    func testSettingsTabRefitsAndFocusDismissalProtectsControls() {
        let layout = PanelLayoutContext(contentSize: CGSize(width: 580, height: 640))
        var refitCount = 0
        layout.onPageWidthChange = { refitCount += 1 }
        layout.selectSettingsTab(SettingsTab.cards.rawValue)
        XCTAssertEqual(layout.settingsTab, SettingsTab.cards.rawValue)
        XCTAssertEqual(refitCount, 1)
        layout.selectSettingsTab(SettingsTab.cards.rawValue)
        XCTAssertEqual(refitCount, 1)

        let outsideClick = PanelFocusDismissPolicy.Context(
            isMenuTracking: false,
            isColorPanelVisible: false,
            hasAttachedChildWindow: false,
            isPressingStatusItem: false,
            panelIsKey: false
        )
        XCTAssertTrue(PanelFocusDismissPolicy.shouldDismissOnFocusLoss(outsideClick))
        XCTAssertFalse(PanelFocusDismissPolicy.shouldDismissOnFocusLoss(
            .init(
                isMenuTracking: true,
                isColorPanelVisible: false,
                hasAttachedChildWindow: false,
                isPressingStatusItem: false,
                panelIsKey: false
            )
        ))
        XCTAssertFalse(PanelFocusDismissPolicy.shouldDismissOnFocusLoss(
            .init(
                isMenuTracking: false,
                isColorPanelVisible: true,
                hasAttachedChildWindow: false,
                isPressingStatusItem: false,
                panelIsKey: false
            )
        ))
        XCTAssertFalse(PanelFocusDismissPolicy.shouldDismissOnFocusLoss(
            .init(
                isMenuTracking: false,
                isColorPanelVisible: false,
                hasAttachedChildWindow: false,
                isPressingStatusItem: true,
                panelIsKey: false
            )
        ))
    }

    func testFloatingGlassBlockSpacingMatchesCompactRhythm() {
        XCTAssertEqual(Theme.floatingBlockSpacing, 6)
        XCTAssertEqual(Theme.floatingOuterPad, 6)
    }
}
