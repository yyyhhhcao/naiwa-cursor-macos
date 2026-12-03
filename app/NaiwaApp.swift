import SwiftUI

@main
struct NaiwaApp: App {
    var body: some Scene {
        Window("奶蛙光标", id: "main") {
            ThemeView()
        }
        .windowResizability(.contentSize)
    }
}

private struct ThemeView: View {
    private let manager = ThemeManager(contents: Bundle.main.bundleURL.appendingPathComponent("Contents"))
    @State private var message = ""
    @State private var working = false
    @State private var error: String?
    @State private var confirmRestore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "cursorarrow").font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(.green)
                VStack(alignment: .leading) {
                    Text("奶蛙光标").font(.title.bold())
                    Text("17 款 macOS 指针").foregroundStyle(.secondary)
                }
            }
            Divider()
            HStack(alignment: .top) {
                if working { ProgressView().controlSize(.small) }
                Text(message).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
            }
            HStack {
                Button("启用主题") {
                    perform("正在准备主题…") {
                        try await manager.prepareTheme()
                        try manager.apply()
                        return "已启用，登录后自动应用。\n" + (try manager.verify())
                    }
                }
                .keyboardShortcut(.defaultAction)
                Button("试用 17 款") {
                    do { try manager.preview() } catch { self.error = error.localizedDescription }
                }
                Spacer()
                Button("停用并还原…") { confirmRestore = true }
            }
            .disabled(working)
        }
        .padding(24).frame(width: 496)
        .onAppear {
            guard message.isEmpty else { return }
            if FileManager.default.fileExists(atPath: manager.cape.path) {
                message = "主题已缓存。可以离线启用，也可以打开试用窗口查看当前光标。"
            } else {
                message = "首次启用会从 GitHub 下载约 1.2 MB 的主题，之后可离线使用。"
            }
        }
        .alert("停用奶蛙光标？", isPresented: $confirmRestore) {
            Button("取消", role: .cancel) {}
            Button("停用并还原") {
                perform("正在还原…") {
                    try manager.restore()
                    return "已停用。注销后可恢复系统默认光标。"
                }
            }
        } message: { Text("将停止登录代理并还原备份中的光标。") }
        .alert("操作未完成", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("好") {}
        } message: { Text(error ?? "") }
    }

    private func perform(_ progress: String, operation: @escaping @Sendable () async throws -> String) {
        working = true
        message = progress
        Task {
            do { message = try await Task.detached(operation: operation).value }
            catch {
                message = "请查看错误信息后重试。"
                self.error = error.localizedDescription
            }
            working = false
        }
    }
}
