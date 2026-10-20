import Foundation

enum AppRelaunch {
    static func schedule() throws {
        guard let script = Bundle.main.url(forResource: "relaunch", withExtension: "sh") else {
            throw CocoaError(.fileNoSuchFile)
        }
        // 助手等待旧进程退出后再打开应用，避免新进程抢占仍未释放的监听端口。
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [script.path, String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        try helper.run()
    }
}
