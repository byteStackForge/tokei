import SwiftUI

struct UpdateProgressDialog: View {
    @Binding var isPresented: Bool
    @ObservedObject private var updater = Updater.shared
    @State private var lastNonIdleState: Updater.State?

    private var displayedState: Updater.State {
        if updater.state == .idle {
            return lastNonIdleState ?? .idle
        }
        return updater.state
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.codex)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("版本与更新"))
                        .font(.system(size: Theme.fontSize(16), weight: .semibold))
                        .foregroundStyle(Theme.tPrimary)
                    Text(L("当前版本 %@", Updater.releaseTag))
                        .font(.system(size: Theme.fontSize(11)))
                        .foregroundStyle(Theme.tSecondary)
                }
                Spacer()
                Button {
                    isPresented = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.tTertiary)
                }
                .buttonStyle(.plain)
                .help(L("关闭"))
                .accessibilityLabel(Text(L("关闭")))
            }

            Divider()

            VStack(alignment: .leading, spacing: 14) {
                stateContent
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)

            HStack(spacing: 10) {
                Spacer()
                actions
            }
        }
        .padding(22)
        .frame(width: 400)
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
    private var actions: some View {
        switch displayedState {
        case .idle:
            Button(L("关闭")) { isPresented = false }
            Button(L("检查更新")) {
                updater.checkForUpdate(userInitiated: true)
            }
            .keyboardShortcut(.defaultAction)
        case .checking:
            Button(L("关闭")) { isPresented = false }
        case .upToDate:
            Button(L("完成")) { isPresented = false }
                .keyboardShortcut(.defaultAction)
        case .available(let tag, _, _):
            Button(L("关闭")) { isPresented = false }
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
            Button(L("关闭")) { isPresented = false }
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
