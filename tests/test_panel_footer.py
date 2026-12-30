import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class PanelFooterLayoutTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.panel = (ROOT / "Tokei/Sources/Tokei/PanelView.swift").read_text(encoding="utf-8")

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
        self.assertLess(footer.index("Text(Updater.releaseTag)"), footer.index("Menu {"))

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


if __name__ == "__main__":
    unittest.main()
