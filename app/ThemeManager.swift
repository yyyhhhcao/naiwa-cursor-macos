import CryptoKit
import Foundation

struct ThemeError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct ThemeManager {
    let contents: URL
    let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/NaiwaCursors")
    // Pin the macOS port that was tested against all 17 AppKit roles.
    let digest = "6fe27d5c7b34d2aa90bacfe235164ddfc5f4b9b900c95b67dbf63834917e3dbb"
    let downloadURL = URL(string: "https://raw.githubusercontent.com/yyyhhhcao/naiwa-cursor-macos/8ccda0e1aefd15b050c5e834d2b587e6f955de4e/dist/Naiwa-macOS.cape")!
    let blobURL = URL(string: "https://api.github.com/repos/yyyhhhcao/naiwa-cursor-macos/git/blobs/5be584bce2b8fe8bfbc8ce64edf9e3a0273b4927")!
    var resources: URL { contents.appendingPathComponent("Resources") }
    var helpers: URL { contents.appendingPathComponent("Helpers") }
    var cape: URL { support.appendingPathComponent("themes/\(digest).cape") }

    func valid(_ data: Data) -> Bool {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == digest
    }

    func prepareTheme() async throws {
        if let bytes = try? Data(contentsOf: cape), valid(bytes) { return }
        let bytes: Data
        do {
            bytes = try await fetch(downloadURL)
        } catch {
            // Some networks can reach the GitHub API but not raw.githubusercontent.com.
            bytes = try await fetch(blobURL)
        }
        try FileManager.default.createDirectory(at: cape.deletingLastPathComponent(),
                                               withIntermediateDirectories: true)
        try bytes.write(to: cape, options: .atomic)
    }

    private func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        let (bytes, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, valid(bytes) else {
            throw ThemeError("主题下载失败或文件校验未通过。请检查 GitHub 网络连接后重试。")
        }
        return bytes
    }

    // Called outside the UI thread. Drain the pipe while the child runs.
    private func run(_ executable: URL, _ arguments: [String]) throws -> String {
        let task = Process()
        task.executableURL = executable
        task.arguments = arguments
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        try task.run()
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        let output = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard task.terminationStatus == 0 else {
            throw ThemeError(output.isEmpty ? "操作失败（\(task.terminationStatus)）" : output)
        }
        return output
    }

    func apply() throws {
        _ = try run(URL(fileURLWithPath: "/bin/bash"), [
            resources.appendingPathComponent("install-native.sh").path,
            "--bundled", helpers.appendingPathComponent("apply_cursors").path, cape.path])
    }

    func restore() throws {
        _ = try run(URL(fileURLWithPath: "/bin/bash"), [
            resources.appendingPathComponent("uninstall-native.sh").path,
            helpers.appendingPathComponent("apply_cursors").path])
    }

    func verify() throws -> String {
        let output = try run(helpers.appendingPathComponent("native_roles"),
                             ["verify-cape", resources.path, cape.path])
        return output.components(separatedBy: "\n").last ?? output
    }

    func preview() throws {
        let process = Process()
        process.executableURL = helpers.appendingPathComponent("native_roles")
        process.arguments = ["try", resources.path]
        try process.run()
    }
}
