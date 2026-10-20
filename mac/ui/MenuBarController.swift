import AppKit
import ApplicationServices

/// 菜单栏入口与应用生命周期；连接状态直接读取当前会话。
final class MenuBarController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let session: Session
    private let config: Config
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "", action: #selector(toggleStreaming), keyEquivalent: "")
    private let screenPermissionItem = NSMenuItem(title: "允许屏幕录制…", action: #selector(openScreenPermission), keyEquivalent: "")
    private let inputPermissionItem = NSMenuItem(title: "允许键鼠控制…", action: #selector(openInputPermission), keyEquivalent: "")
    private var timer: Timer?
    private var settings: SettingsController?

    init(session: Session, config: Config) {
        self.session = session
        self.config = config
        super.init()
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        stateItem.isEnabled = false
        menu.addItem(stateItem)
        menu.addItem(.separator())
        menu.addItem(toggleItem)
        menu.addItem(screenPermissionItem)
        menu.addItem(inputPermissionItem)
        menu.addItem(NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "查看日志", action: #selector(openLogs), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 MacStream", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        statusItem.menu = menu
        statusItem.button?.image = NSImage(systemSymbolName: "display", accessibilityDescription: "MacStream")
        statusItem.button?.image?.isTemplate = true
        statusItem.button?.setAccessibilityLabel("MacStream")
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        Log.info("菜单栏入口已就绪")
    }

    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }

    private func refresh() {
        let status = session.status()
        let state: String
        if !status.enabled {
            state = "已停止"
        } else if !CGPreflightScreenCaptureAccess() {
            state = "未允许屏幕录制"
        } else if let peer = status.peer {
            state = "已连接 · \(peer)"
        } else {
            state = "等待连接"
        }
        stateItem.title = state
        toggleItem.title = status.enabled ? "停止串流" : "开始串流"
        screenPermissionItem.isHidden = CGPreflightScreenCaptureAccess()
        inputPermissionItem.isHidden = AXIsProcessTrusted()
        statusItem.button?.toolTip = "MacStream · \(state)"
    }

    @objc private func toggleStreaming() {
        session.setStreamingEnabled(!session.status().enabled)
        refresh()
    }

    @objc private func openSettings() {
        if settings == nil {
            settings = SettingsController(config: config)
        }
        settings?.show()
    }

    @objc private func openLogs() { NSWorkspace.shared.open(Log.url) }

    @objc private func openScreenPermission() {
        openPrivacy("Privacy_ScreenCapture")
    }

    @objc private func openInputPermission() {
        openPrivacy("Privacy_Accessibility")
    }

    private func openPrivacy(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        session.shutdown()
        Log.info("MacStream 已退出")
    }
}
