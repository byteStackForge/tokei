import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class PanelFooterLayoutTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.panel = (ROOT / "Tokei/Sources/Tokei/PanelView.swift").read_text(encoding="utf-8")
        cls.update_dialog = (
            ROOT / "Tokei/Sources/Tokei/UpdateProgressDialog.swift"
        ).read_text(encoding="utf-8")

    def test_every_tab_scrolls_only_content_and_keeps_footer_fixed(self):
        start = self.panel.index("private var panelContent: some View")
        section = self.panel[start:self.panel.index("private func ledgerLabels", start)]
        self.assertIn(
            "ScrollView(.vertical, showsIndicators: mode == .projects) {\n"
            "                    panelMainContent",
            section,
        )
        self.assertIn("footer.floatingGlassBlock", section)
        self.assertLess(section.index("panelMainContent\n"), section.index("footer.floatingGlassBlock"))
        self.assertNotIn("Spacer(minLength: 0)\n                footer", section)
        self.assertNotIn("projectPanelContent", self.panel)

    def test_settings_and_more_actions_live_in_the_shared_footer(self):
        header_start = self.panel.index("private var headerNavCapsule: some View")
        header = self.panel[header_start:self.panel.index("private func headerNavButton", header_start)]
        self.assertNotIn('target: .settings', header)

        footer_start = self.panel.index("var footer: some View")
        footer = self.panel[footer_start:self.panel.index("private func copyUsageImage", footer_start)]
        self.assertIn('IconButton(icon: "gearshape", label: L("设置")', footer)
        self.assertIn("Text(Updater.releaseTag)", footer)
        self.assertIn("Menu {", footer)
        self.assertIn("updater.checkForUpdate(userInitiated: true)", footer)
        self.assertIn('Label(L("重新启动")', footer)
        self.assertIn('Label(L("退出")', footer)
        self.assertLess(
            footer.index('IconButton(icon: "gearshape"'),
            footer.index("disclaimer"),
        )
        self.assertLess(footer.index("Spacer(minLength: 8)"), footer.index("KeepAwakeMenu"))
        self.assertLess(footer.index("KeepAwakeMenu"), footer.index('label: copyFeedback'))
        self.assertLess(footer.index("Text(Updater.releaseTag)"), footer.index("Menu {"))
        self.assertNotIn('if !compact {\n                        Text(L("更多"))', footer)
        self.assertIn('accessibilityLabel(Text(L("更多")))', footer)

        navigation_start = self.panel.index("private func toggleSettings()")
        navigation = self.panel[navigation_start:self.panel.index("private enum ToolCardPresentation", navigation_start)]
        self.assertIn("modeBeforeSettings = mode", navigation)
        self.assertIn("let target = modeBeforeSettings ?? .cards", navigation)

        settings_header_start = self.panel.index("var settingsHeader: some View")
        settings_header = self.panel[settings_header_start:self.panel.index("private var headerUpdateControl", settings_header_start)]
        self.assertIn("toggleSettings()", settings_header)
        self.assertNotIn("selectMode(.cards", settings_header)

        system_start = self.panel.index("var settingsSystemSection: some View")
        system = self.panel[system_start:self.panel.index("private struct AgentSettingEntry", system_start)]
        self.assertNotIn("relaunchApp", system)

    def test_footer_update_actions_present_immediate_feedback(self):
        self.assertIn("@State private var updateDialogPresented = false", self.panel)
        self.assertIn(".sheet(isPresented: $updateDialogPresented)", self.panel)
        self.assertIn("UpdateProgressDialog(isPresented: $updateDialogPresented)", self.panel)

        footer_start = self.panel.index("var footer: some View")
        footer = self.panel[footer_start:self.panel.index("private func copyUsageImage", footer_start)]
        self.assertIn("updateDialogPresented = true\n                            updater.checkForUpdate(userInitiated: true)", footer)
        self.assertIn("case .available(let tag, _, _):\n                        Button {\n                            updateDialogPresented = true", footer)

        for state in (".idle", ".checking", ".upToDate", ".available", ".downloading", ".installing", ".failed"):
            self.assertIn(f"case {state}", self.update_dialog)
        self.assertIn("@State private var lastNonIdleState: Updater.State?", self.update_dialog)
        self.assertIn(".onChange(of: updater.state)", self.update_dialog)
        self.assertIn('L("选择有可用更新的平台后点击升级（默认优先 Gitee）")', self.update_dialog)
        self.assertIn("updater.selectChannel(item.channel)", self.update_dialog)
        self.assertIn("updater.cancelDownload()", self.update_dialog)
        self.assertIn("updater.checkForUpdate(userInitiated: true)", self.update_dialog)
        self.assertIn("updater.performUpdate()", self.update_dialog)

    def test_dashboard_update_stamp_precedes_custom_date(self):
        header_start = self.panel.index("var header: some View")
        header = self.panel[header_start:self.panel.index("private var headerNavCapsule", header_start)]
        update_stamp = header.index("if !compact && showsDateRangeButton { updateStamp }")
        date_button = header.index("if showsDateRangeButton { dateRangeButton }")
        self.assertLess(update_stamp, date_button)
        self.assertIn("if !compact && !showsDateRangeButton { updateStamp }", header)

    def test_wide_pages_share_the_settings_panel_width(self):
        self.assertIn("private var settingsPanelWidth: CGFloat { 580 }", self.panel)
        self.assertIn("private var panelWidth: CGFloat { useWide ? settingsPanelWidth : Theme.panelWidth }", self.panel)
        self.assertIn("case .quotaHistory: return settingsPanelWidth", self.panel)

    def test_update_dialog_uses_compact_natural_height(self):
        self.assertIn(".padding(16)\n        .frame(width: 380)", self.update_dialog)
        self.assertNotIn("minHeight: 112", self.update_dialog)
        self.assertIn("VStack(alignment: .leading, spacing: 12)", self.update_dialog)

    def test_inactive_tools_are_exposed_as_a_footer_tooltip(self):
        usage_start = self.panel.index("private func usageCards")
        usage = self.panel[usage_start:self.panel.index("private func toolCards", usage_start)]
        self.assertNotIn("inactiveToolsLine", usage)

        self.assertIn("private var inactiveToolsHint: String?", self.panel)
        footer_start = self.panel.index("var footer: some View")
        footer = self.panel[footer_start:self.panel.index("private func copyUsageImage", footer_start)]
        self.assertIn("if let inactiveToolsHint", footer)
        self.assertIn('Image(systemName: "info.circle")', footer)
        self.assertIn(".onHover", footer)
        self.assertIn("inactiveToolsHovered", footer)
        self.assertNotIn(".tip(inactiveToolsHint)", footer)
        self.assertIn(".accessibilityLabel(Text(inactiveToolsHint))", footer)
        self.assertIn(".overlayPreferenceValue(InactiveToolsAnchorKey.self)", self.panel)

    def test_dashboard_refits_on_updates_and_uses_non_collapsed_measurement(self):
        dashboard = (ROOT / "Tokei/Sources/Tokei/DashboardView.swift").read_text(encoding="utf-8")
        self.assertIn("DashboardRepository.shared.updates", self.panel)
        self.assertIn("static let measuringFallbackHeight: CGFloat = 640", dashboard)
        self.assertIn("measuring ? Self.measuringFallbackHeight : 200", dashboard)
        self.assertIn("DashboardRepository.shared.payload(for: period)", dashboard)

    def test_floating_glass_mode_wraps_quota_history_and_date_range_sections(self):
        quota = (ROOT / "Tokei/Sources/Tokei/QuotaHistoryView.swift").read_text(encoding="utf-8")
        date_range = (ROOT / "Tokei/Sources/Tokei/DateRangeUsageView.swift").read_text(encoding="utf-8")
        self.assertGreaterEqual(quota.count(".floatingGlassBlock("), 6)
        self.assertGreaterEqual(date_range.count(".floatingGlassBlock("), 5)

    def test_session_count_badge_shows_instant_hover_tooltip(self):
        card_head_start = self.panel.index("func cardHead(")
        card_head = self.panel[card_head_start:self.panel.index("func cardHeadPlain(", card_head_start)]
        self.assertIn("SessionBadgeAnchorsKey", card_head)
        self.assertIn(".onHover", card_head)
        self.assertIn("hoveredSessionBadgeID", card_head)
        self.assertIn(".accessibilityLabel(Text(badgeHelp))", card_head)
        self.assertIn(".overlayPreferenceValue(SessionBadgeAnchorsKey.self)", self.panel)
        self.assertIn('sessionsHelp: L("%@ · %@ 条回复（该时段内已记录）"', self.panel)

    def test_agent_ordering_defaults_to_codex_claude_gemini(self):
        menu_tokens = (ROOT / "Tokei/Sources/Tokei/MenuBarTokens.swift").read_text(encoding="utf-8")
        self.assertIn("case codex, claude, antigravity, grok", menu_tokens)

        quota_proj = (ROOT / "Tokei/Sources/Tokei/QuotaHistoryProjection.swift").read_text(encoding="utf-8")
        proj_enum = quota_proj[quota_proj.index("enum QuotaHistoryTool"):quota_proj.index("var id:", quota_proj.index("enum QuotaHistoryTool"))]
        self.assertLess(proj_enum.index("case codex"), proj_enum.index("case claude"))
        self.assertLess(proj_enum.index("case claude"), proj_enum.index("case antigravity"))

        quota_view = (ROOT / "Tokei/Sources/Tokei/QuotaHistoryView.swift").read_text(encoding="utf-8")
        self.assertIn("@State private var tool: QuotaHistoryTool = .codex", quota_view)

        agents_start = self.panel.index("private var agentSettingEntries")
        agents_block = self.panel[agents_start:self.panel.index("var settingsAgentsSection", agents_start)]
        self.assertLess(agents_block.index('id: "codex"'), agents_block.index('id: "claude"'))
        self.assertLess(agents_block.index('id: "claude"'), agents_block.index('id: "gemini"'))

    def test_hover_panel_and_menu_bar_typography_threshold_auto_gradient(self):
        menu_style = (ROOT / "Tokei/Sources/Tokei/MenuBarStyle.swift").read_text(encoding="utf-8")
        self.assertIn("case autoGradient", menu_style)
        self.assertIn("case thresholds", menu_style)
        self.assertIn("enum MenuBarTextWeight", menu_style)
        self.assertIn("enum MenuBarTextTypography", menu_style)
        self.assertIn("enum MenuBarAutoGradient", menu_style)
        self.assertIn("struct MenuBarTokenThresholdRule", menu_style)

        self.assertIn('L("悬停显示状态面板")', self.panel)
        self.assertIn("$showsPanelOnHover", self.panel)
        self.assertIn("menuBarAutoGradientEditor", self.panel)
        self.assertIn("menuBarAutoStopHexesRaw", self.panel)
        self.assertIn('L("恢复初始")', self.panel)
        self.assertIn("menuBarThresholdRulesEditor", self.panel)
        self.assertIn('settingsControlRow(L("文字大小"))', self.panel)
        self.assertIn('settingsControlRow(L("文字粗细"))', self.panel)
        self.assertIn("func settingsControlRow<C: View>", self.panel)

        hover_swift = (ROOT / "Tokei/Sources/Tokei/PanelHoverPresentation.swift").read_text(encoding="utf-8")
        self.assertIn("struct PanelHoverPresentation", hover_swift)
        self.assertIn("struct PanelHoverIntent", hover_swift)

    def test_settings_profiles_section_and_catalog_exist(self):
        self.assertIn("settingsProfilesSection", self.panel)
        self.assertIn('L("配置方案")', self.panel)
        self.assertIn('L("导出…")', self.panel)
        self.assertIn('L("保存当前配置…")', self.panel)
        self.assertIn('L("导入…")', self.panel)
        profiles_swift = (ROOT / "Tokei/Sources/Tokei/SettingsProfiles.swift").read_text(encoding="utf-8")
        self.assertIn("enum TokeiSettingsCatalog", profiles_swift)
        self.assertIn("final class TokeiSettingsProfileStore", profiles_swift)


if __name__ == "__main__":
    unittest.main()
