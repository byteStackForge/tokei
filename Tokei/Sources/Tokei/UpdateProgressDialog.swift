import AppKit
import SwiftUI

struct UpdateProgressDialog: View {
    @Binding var isPresented: Bool
    var isAutomaticReminder: Bool = false
    var onClose: (() -> Void)? = nil
    @ObservedObject private var updater = Updater.shared
    @State private var lastNonIdleState: Updater.State?

    private var displayedState: Updater.State {
        if updater.state == .idle {
            return lastNonIdleState ?? .idle
        }
        return updater.state
    }

    private func dismissDialog() {
        isPresented = false
        onClose?()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(Theme.codex)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("版本与更新"))
                        .font(.system(size: Theme.fontSize(14), weight: .semibold))
                        .foregroundStyle(Theme.tPrimary)
                    Text(L("当前版本 %@", Updater.releaseTag))
                        .font(.system(size: Theme.fontSize(10)))
                        .foregroundStyle(Theme.tSecondary)
                }
                Spacer()
                Button {
                    dismissDialog()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.tTertiary)
                }
                .buttonStyle(.plain)
                .help(L("关闭"))
                .accessibilityLabel(Text(L("关闭")))
            }

            VStack(alignment: .leading, spacing: 14) {
                stateContent
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)

            HStack(spacing: 8) {
                leadingActions
                Spacer()
                actions
            }
        }
        .padding(16)
        .frame(width: 380)
        .onAppear {
            lastNonIdleState = updater.state == .idle ? nil : updater.state
        }
        .onChange(of: updater.state) { state in
            if state != .idle {
                lastNonIdleState = state
            }
        }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch displayedState {
        case .idle, .checking:
            HStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                VStack(alignment: .leading, spacing: 5) {
                    Text(L("正在检查"))
                        .font(.system(size: Theme.fontSize(13), weight: .medium))
                        .foregroundStyle(Theme.tPrimary)
                    Text(L("启动时自动检查，GitHub 优先，Gitee 兜底"))
                        .font(.system(size: Theme.fontSize(10)))
                        .foregroundStyle(Theme.tTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .upToDate:
            statusView(
                icon: "checkmark.circle.fill",
                tint: .green,
                title: L("已是最新版本"),
                detail: L("当前版本 %@", Updater.releaseTag)
            )
        case .available(let tag, _, _):
            statusView(
                icon: "arrow.down.circle.fill",
                tint: Theme.codex,
                title: L("升级到 %@", tag),
                detail: L("点击“升级”后下载并安装")
            )
        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 10) {
                Label(L("下载中 %@%%", Int(progress * 100)), systemImage: "arrow.down.circle.fill")
                    .font(.system(size: Theme.fontSize(13), weight: .medium))
                    .foregroundStyle(Theme.tPrimary)
                ProgressView(value: min(max(progress, 0), 1))
                    .progressViewStyle(.linear)
            }
        case .installing:
            HStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                Text(L("正在安装"))
                    .font(.system(size: Theme.fontSize(13), weight: .medium))
                    .foregroundStyle(Theme.tPrimary)
            }
        case .failed(let message):
            statusView(
                icon: "exclamationmark.triangle.fill",
                tint: .orange,
                title: L("重试"),
                detail: message,
                detailColor: .red.opacity(0.85)
            )
        }
    }

    @ViewBuilder
    private var leadingActions: some View {
        if isAutomaticReminder, case .available(let tag, _, _) = displayedState {
            Button(L("跳过此版本")) {
                updater.skipVersion(tag)
                dismissDialog()
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch displayedState {
        case .idle:
            Button(L("关闭")) { dismissDialog() }
            Button(L("检查更新")) {
                updater.checkForUpdate(userInitiated: true)
            }
            .keyboardShortcut(.defaultAction)
        case .checking:
            Button(L("关闭")) { dismissDialog() }
        case .upToDate:
            Button(L("完成")) { dismissDialog() }
                .keyboardShortcut(.defaultAction)
        case .available(let tag, _, _):
            Button(isAutomaticReminder ? L("稍后") : L("关闭")) { dismissDialog() }
            Button(L("升级到 %@", tag)) {
                updater.performUpdate()
            }
            .keyboardShortcut(.defaultAction)
        case .downloading:
            Button(L("取消更新")) {
                updater.cancelDownload()
            }
        case .installing:
            EmptyView()
        case .failed:
            Button(L("关闭")) { dismissDialog() }
            Button(L("重试")) {
                updater.checkForUpdate(userInitiated: true)
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private func statusView(
        icon: String,
        tint: Color,
        title: String,
        detail: String,
        detailColor: Color = Theme.tTertiary
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: Theme.fontSize(13), weight: .medium))
                    .foregroundStyle(Theme.tPrimary)
                Text(detail)
                    .font(.system(size: Theme.fontSize(10)))
                    .foregroundStyle(detailColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

@MainActor
final class UpdateReminderWindowController: NSObject, NSWindowDelegate {
    static let shared = UpdateReminderWindowController()

    private var window: NSWindow?

    func presentAutomaticReminder() {
        if let existing = window {
            existing.appearance = TokeiAppearance.persisted().nsAppearance
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let dialog = UpdateProgressDialog(
            isPresented: .constant(true),
            isAutomaticReminder: true,
            onClose: { [weak self] in
                self?.close()
            }
        )
        let hosting = NSHostingController(rootView: dialog)
        hosting.sizingOptions = [.intrinsicContentSize]

        let window = NSWindow(contentViewController: hosting)
        window.title = L("版本与更新")
        window.styleMask = [.titled, .closable]
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.appearance = TokeiAppearance.persisted().nsAppearance
        window.delegate = self
        window.center()
        self.window = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        guard let window else { return }
        self.window = nil
        window.delegate = nil
        window.orderOut(nil)
        window.close()
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window = nil
    }
}
