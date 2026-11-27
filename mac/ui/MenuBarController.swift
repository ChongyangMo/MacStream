import AppKit
import ApplicationServices
import ServiceManagement

/// 菜单栏入口与应用生命周期；连接状态直接读取当前会话。
final class MenuBarController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let session: Session
    private let config: Config
    private let menu = NSMenu(title: "MacStream")
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let applicationItem = NSMenuItem()
    private let quitMenu = NSMenu(title: "MacStream")
    private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "", action: #selector(toggleStreaming), keyEquivalent: "")
    private let screenPermissionItem = NSMenuItem(title: "允许屏幕录制…", action: #selector(openScreenPermission), keyEquivalent: "")
    private let inputPermissionItem = NSMenuItem(title: "允许键鼠控制…", action: #selector(openInputPermission), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "开机自启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let trayItem = NSMenuItem(title: "托盘常驻", action: #selector(toggleTray), keyEquivalent: "")
    private var trayEnabled = true
    private var timer: Timer?
    private var settings: SettingsController?

    init(session: Session, config: Config) {
        self.session = session
        self.config = config
        super.init()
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
        menu.addItem(loginItem)
        menu.addItem(trayItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 MacStream", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        installMainMenu()
        statusItem.menu = menu
        statusItem.button?.image = NSImage(systemSymbolName: "display", accessibilityDescription: "MacStream")
        statusItem.button?.image?.isTemplate = true
        statusItem.button?.setAccessibilityLabel("MacStream")
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !config.trayEnabled {
            do {
                try applyTrayMode(false)
            } catch {
                Log.info("无法切换到窗口模式：\(error.localizedDescription)")
            }
        }
        refreshBackgroundOptions()
        let state = loginItem.state
        Log.info("托盘常驻：\(trayEnabled ? "已启用" : "已关闭")，开机自启动：\(state == .on ? "已启用" : state == .mixed ? "等待系统批准" : "未启用")")
    }

    func applicationDidBecomeActive(_ notification: Notification) { refreshBackgroundOptions() }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        refreshBackgroundOptions()
    }

    private func installMainMenu() {
        let main = NSMenu()
        quitMenu.addItem(withTitle: "退出 MacStream", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        applicationItem.submenu = quitMenu
        main.addItem(applicationItem)
        let editItem = NSMenuItem()
        editItem.submenu = NSMenu(title: "编辑")
        for (title, action, key) in [
            ("剪切", #selector(NSText.cut(_:)), "x"),
            ("复制", #selector(NSText.copy(_:)), "c"),
            ("粘贴", #selector(NSText.paste(_:)), "v"),
            ("全选", #selector(NSText.selectAll(_:)), "a"),
        ] {
            editItem.submenu?.addItem(withTitle: title, action: action, keyEquivalent: key)
        }
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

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
            settings = SettingsController(config: config, menuBar: self)
        }
        refreshBackgroundOptions()
        settings?.show()
    }

    private var loginState: NSControl.StateValue {
        switch BackgroundSettings.loginItem.status {
        case .enabled: return .on
        case .requiresApproval: return .mixed
        default: return .off
        }
    }

    private func refreshBackgroundOptions() {
        loginItem.state = loginState
        trayItem.state = trayEnabled ? .on : .off
        settings?.updateBackgroundOptions(launchAtLogin: loginItem.state, trayEnabled: trayItem.state)
    }

    @objc func toggleLaunchAtLogin() {
        let enabled = loginState == .off
        defer { refreshBackgroundOptions() }
        do {
            try BackgroundSettings.update(\.launchAtLogin, to: enabled) {
                try BackgroundSettings.applyLoginItem(enabled)
            }
            if enabled && loginState == .mixed {
                Log.info("开机自启动等待系统批准")
                SMAppService.openSystemSettingsLoginItems()
            } else {
                Log.info("开机自启动：\(enabled ? "已启用" : "已关闭")")
            }
        } catch {
            showBackgroundError("无法更改开机自启动", error: error)
        }
    }

    @objc func toggleTray() {
        let enabled = !trayEnabled
        defer { refreshBackgroundOptions() }
        do {
            try BackgroundSettings.update(\.trayEnabled, to: enabled) {
                try applyTrayMode(enabled)
            }
            Log.info("托盘常驻：\(enabled ? "已启用" : "已关闭")")
        } catch {
            showBackgroundError("无法更改托盘设置", error: error)
        }
    }

    private func applyTrayMode(_ enabled: Bool) throws {
        guard NSApp.setActivationPolicy(enabled ? .accessory : .regular) else {
            throw CocoaError(.featureUnsupported)
        }
        trayEnabled = enabled
        if enabled {
            applicationItem.submenu = quitMenu
            statusItem.menu = menu
        } else {
            statusItem.menu = nil
            applicationItem.submenu = menu
        }
        statusItem.isVisible = enabled
        if !enabled { openSettings() }
    }

    private func showBackgroundError(_ title: String, error: Error) {
        Log.info("\(title)：\(error.localizedDescription)")
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "好")
        if let window = settings?.window, window.isVisible {
            alert.beginSheetModal(for: window)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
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

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !trayEnabled
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        session.shutdown()
        Log.info("MacStream 已退出")
    }
}
