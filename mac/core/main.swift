import AppKit
import ApplicationServices
import CoreGraphics

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Log.info("MacStream 启动，pid \(getpid())")

let config = Config.loadOrCreate()

do {
    try BackgroundSettings.applyLoginItem(config.launchAtLogin)
} catch {
    Log.info("同步开机自启动设置失败：\(error.localizedDescription)")
}

if !CGPreflightScreenCaptureAccess() {
    Log.info("尚未获得屏幕录制权限，已请求授权：系统设置 → 隐私与安全性 → 录屏与系统录音 → 允许 MacStream")
    CGRequestScreenCaptureAccess()
}
let axOptions = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
if !AXIsProcessTrustedWithOptions(axOptions) {
    Log.info("尚未获得辅助功能权限（键鼠控制需要）：系统设置 → 隐私与安全性 → 辅助功能 → 允许 MacStream")
}

let session = Session(config: config)
let server = Server(port: config.port) { session.accept($0) }
do {
    try server.start()
} catch {
    Log.info("无法监听端口 \(config.port)：\(error)")
    exit(1)
}
let discovery = DiscoveryResponder(token: config.token, tcpPort: config.port)
discovery.start()

let menuController = MenuBarController(session: session, config: config)
app.delegate = menuController
app.run()
