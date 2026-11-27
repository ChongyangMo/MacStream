import AppKit

// 使用现有配置和真实 AppKit 控件，检查菜单动作、字段与错误提示；不监听端口、不改写配置。
func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        FileHandle.standardError.write(Data("自检失败：\(message)\n".utf8))
        exit(1)
    }
}

func descendants(_ view: NSView) -> [NSView] {
    [view] + view.subviews.flatMap(descendants)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.finishLaunching()
let original = try Data(contentsOf: Config.url)
let config = try JSONDecoder().decode(Config.self, from: original)
let session = Session(config: config)
let controller = MenuBarController(session: session, config: config)
Log.info("开始菜单栏原生自检，自检会话不监听端口")
let item = Mirror(reflecting: controller).children.first { $0.label == "statusItem" }!.value as! NSStatusItem
let menu = item.menu!
require(item.button?.image != nil, "菜单栏图标未加载")
require(menu.item(at: 2)?.title == "停止串流", "启动菜单状态错误")
menu.performActionForItem(at: 2)
require(!session.status().enabled, "停止串流未关闭接入")
require(menu.item(at: 2)?.title == "开始串流", "停止后的菜单状态错误")
menu.performActionForItem(at: 2)
require(session.status().enabled, "开始串流未恢复接入")

controller.menuNeedsUpdate(menu)
require(menu.item(withTitle: "开机自启动")?.target === controller, "缺少开机自启动菜单")
require(menu.item(withTitle: "托盘常驻")?.state == .on, "缺少托盘常驻菜单")
controller.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
require((item.menu === menu) == config.trayEnabled, "启动后托盘菜单与配置不一致")
require(controller.applicationShouldTerminateAfterLastWindowClosed(app) == !config.trayEnabled,
        "关闭最后一个窗口的行为与托盘设置不一致")
if config.trayEnabled {
    menu.performActionForItem(at: menu.indexOfItem(withTitle: "设置…"))
} else {
    require(!item.isVisible, "关闭托盘后图标仍然可见")
}
RunLoop.current.run(until: Date().addingTimeInterval(0.3))
let window = app.windows.first { $0.windowController is SettingsController }!
require(window.isVisible, "设置窗口未显示")
let settings = window.windowController as! SettingsController
let content = window.contentView!
content.layoutSubtreeIfNeeded()
let fields = descendants(content).compactMap { $0 as? NSTextField }.filter(\.isEditable)
require(fields.count == 3, "设置字段数量错误")
let values = Dictionary(uniqueKeysWithValues: fields.map { ($0.accessibilityLabel() ?? "", $0.stringValue) })
require(values["帧率上限"] == String(config.fps), "帧率未读取实际配置")
require(values["码率"] == String(config.bitrateMbps), "码率未读取实际配置")
require(values["量化上限"] == String(config.maxQP), "量化值未读取实际配置")
let layoutViews = descendants(content).filter { $0 is NSControl || $0 is NSStackView || $0 is NSGridView }
for view in layoutViews where view.hasAmbiguousLayout {
    print("布局歧义：\(type(of: view)) \(view.frame)")
}
require(!layoutViews.contains { $0.hasAmbiguousLayout }, "设置窗口布局存在歧义")
fields.first { $0.accessibilityLabel() == "帧率上限" }!.stringValue = "0"
app.sendAction(NSSelectorFromString("saveSettings"), to: settings, from: nil)
require(window.attachedSheet != nil, "非法帧率未显示提示")
let afterValidation = try Data(contentsOf: Config.url)
require(afterValidation == original, "非法输入改写了配置")
if let sheet = window.attachedSheet { window.endSheet(sheet); sheet.close() }
window.close()
NSStatusBar.system.removeStatusItem(item)
Log.info("菜单栏原生自检通过：开始、停止、配置读取、布局及输入校验")
print("菜单栏原生自检通过")
