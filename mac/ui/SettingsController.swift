import AppKit

/// 仅编辑用户常用的串流选项，网络地址与认证信息沿用现有配置。
final class SettingsController: NSWindowController {
    private let config: Config
    private let fps = NSTextField()
    private let bitrate = NSTextField()
    private let quality = NSTextField()
    private let lossless = NSButton(checkboxWithTitle: "静止画面无损", target: nil, action: nil)
    private let virtualDisplay = NSButton(checkboxWithTitle: "匹配客户端显示器", target: nil, action: nil)
    private let launchAtLogin = NSButton(checkboxWithTitle: "登录时启动", target: nil, action: nil)

    init(config: Config) {
        self.config = config
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 370, height: 302),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "MacStream"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        fps.stringValue = String(config.fps)
        bitrate.stringValue = String(config.bitrateMbps)
        quality.stringValue = String(config.maxQP)
        fps.setAccessibilityLabel("帧率上限")
        bitrate.setAccessibilityLabel("码率")
        quality.setAccessibilityLabel("量化上限")
        lossless.state = config.losslessStatic ? .on : .off
        virtualDisplay.state = config.virtualDisplay ? .on : .off
        launchAtLogin.state = config.launchAtLogin ? .on : .off
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "帧率上限"), fps],
            [NSTextField(labelWithString: "码率（Mbps，0 自动）"), bitrate],
            [NSTextField(labelWithString: "量化上限（0–51）"), quality],
        ])
        grid.rowSpacing = 12
        grid.columnSpacing = 16
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).width = 90
        grid.column(at: 1).xPlacement = .fill
        for row in 0..<3 {
            grid.row(at: row).height = 24
            grid.row(at: row).yPlacement = .center
        }

        let save = NSButton(title: "保存并重启", target: self, action: #selector(saveSettings))
        save.bezelStyle = .rounded
        save.keyEquivalent = "\r"
        let stack = NSStackView(views: [grid, lossless, virtualDisplay, launchAtLogin, save])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.setCustomSpacing(20, after: launchAtLogin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        grid.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        window.contentView?.addSubview(stack)
        if let content = window.contentView {
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
                stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
                stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
                stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -24),
            ])
        }
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("不支持从归档创建设置窗口") }

    func show() {
        if NSApp.mainMenu == nil {
            let main = NSMenu()
            let applicationItem = NSMenuItem()
            applicationItem.submenu = NSMenu(title: "MacStream")
            applicationItem.submenu?.addItem(withTitle: "退出 MacStream", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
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
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func saveSettings() {
        guard let fpsValue = Int(fps.stringValue), (1...240).contains(fpsValue) else {
            showError("帧率上限请输入 1 到 240。")
            return
        }
        guard let bitrateValue = Int(bitrate.stringValue), (0...1000).contains(bitrateValue) else {
            showError("码率请输入 0 到 1000，0 表示自动。")
            return
        }
        guard let qualityValue = Int(quality.stringValue), (0...51).contains(qualityValue) else {
            showError("量化上限请输入 0 到 51，数值越小画面越清晰。")
            return
        }
        do {
            // 保存前重新读取，保留窗口打开期间通过配置文件修改的认证与网络信息。
            var updated = try JSONDecoder().decode(Config.self, from: Data(contentsOf: Config.url))
            let original = updated
            updated.fps = fpsValue
            updated.bitrateMbps = bitrateValue
            updated.maxQP = qualityValue
            updated.losslessStatic = lossless.state == .on
            updated.virtualDisplay = virtualDisplay.state == .on
            updated.launchAtLogin = launchAtLogin.state == .on
            try updated.save()
            do {
                try AppRelaunch.schedule()
            } catch {
                try original.save()
                throw error
            }
            Log.info("设置已保存，正在重新启动")
            NSApp.terminate(nil)
        } catch {
            Log.info("保存设置失败：\(error.localizedDescription)")
            showError("设置未能应用：\(error.localizedDescription)")
        }
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: "好")
        if let window { alert.beginSheetModal(for: window) }
    }
}
