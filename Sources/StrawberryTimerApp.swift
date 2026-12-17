import SwiftUI
import AppKit
import Combine
import ServiceManagement

@main
struct StrawberryTimerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // 主窗口由 AppDelegate 管理（这样从菜单栏也能随时重新打开）
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBar: StatusBarController?
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusBar = StatusBarController(store: .shared) { [weak self] in self?.showMainWindow() }
        MiniWindowController.shared.restore()
        showMainWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func showMainWindow() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1060, height: 720),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            w.title = "草莓计时"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.backgroundColor = .white
            w.appearance = NSAppearance(named: .aqua)
            w.isReleasedWhenClosed = false
            w.minSize = NSSize(width: 900, height: 620)
            w.contentView = NSHostingView(rootView: MainView().environmentObject(TimerStore.shared))
            w.center()
            w.setFrameAutosaveName("MainWindow")
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

// MARK: - 菜单栏

/// 左键：正在计时时直接停止；空闲时弹出菜单
/// 右键（或按住 Control 点击）：总是弹出菜单
@MainActor
final class StatusBarController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: TimerStore
    private let openMain: () -> Void
    private var bag = Set<AnyCancellable>()

    init(store: TimerStore, openMain: @escaping () -> Void) {
        self.store = store
        self.openMain = openMain
        super.init()

        if let button = item.button {
            button.image = Res.menuBar
            button.imagePosition = .imageLeading
            button.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        store.$now.combineLatest(store.$data)
            .sink { [weak self] now, data in self?.refresh(now: now, data: data) }
            .store(in: &bag)
    }

    private func refresh(now: Date, data: AppData) {
        guard let button = item.button else { return }
        if let r = data.running {
            button.title = " " + TimeFmt.clock(data.todayTotal(r.tagID, now: now))
            button.toolTip = "\(data.fullName(r.tagID))  今日累计（本次 \(TimeFmt.clock(now.timeIntervalSince(r.start)))）·  点击停止，右键打开菜单"
        } else {
            button.title = ""
            button.toolTip = "草莓计时：点击选择标签开始计时"
        }
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if !wantsMenu, store.running != nil {
            store.stop()
            return
        }
        item.menu = buildMenu()
        item.button?.performClick(nil)
        item.menu = nil
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let data = store.data

        if let r = data.running {
            let head = NSMenuItem(title: "● \(data.fullName(r.tagID))   今日 \(TimeFmt.clock(store.runningTodayTotal))  ·  本次 \(TimeFmt.clock(store.elapsed))", action: nil, keyEquivalent: "")
            head.isEnabled = false
            menu.addItem(head)
            menu.addItem(action("■ 停止计时", #selector(stopTimer)))
        } else {
            let head = NSMenuItem(title: "未在计时", action: nil, keyEquivalent: "")
            head.isEnabled = false
            menu.addItem(head)
        }

        let today = Calendar.app.dateInterval(of: .day, for: Date())!
        let todayItem = NSMenuItem(title: "今日合计 \(TimeFmt.short(data.total(in: today)))", action: nil, keyEquivalent: "")
        todayItem.isEnabled = false
        menu.addItem(todayItem)

        menu.addItem(.separator())
        let startHead = NSMenuItem(title: "开始计时", action: nil, keyEquivalent: "")
        startHead.isEnabled = false
        menu.addItem(startHead)

        for t in data.orderedTags {
            let mi = action(t.name, #selector(startTag(_:)))
            mi.representedObject = t.id
            mi.indentationLevel = t.parentID == nil ? 1 : 2
            mi.image = dot(Color(hex: t.colorHex))
            if data.running?.tagID == t.id { mi.state = .on }
            menu.addItem(mi)
        }

        menu.addItem(.separator())
        menu.addItem(action("打开主窗口…", #selector(openWindow)))
        let mini = action("显示桌面小窗", #selector(toggleMini))
        mini.state = MiniWindowController.shared.isVisible ? .on : .off
        menu.addItem(mini)
        let top = action("小窗置顶", #selector(toggleOnTop))
        top.state = MiniWindowController.shared.onTop ? .on : .off
        menu.addItem(top)
        let login = action("开机自动启动", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(action("退出草莓计时", #selector(quit)))
        return menu
    }

    private func action(_ title: String, _ sel: Selector) -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        mi.target = self
        return mi
    }

    private func dot(_ color: Color) -> NSImage {
        let img = NSImage(size: NSSize(width: 10, height: 10), flipped: false) { rect in
            NSColor(color).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        return img
    }

    @objc private func stopTimer() { store.stop() }
    @objc private func startTag(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { store.start(id) }
    }
    @objc private func openWindow() { openMain() }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }
    @objc private func toggleMini() { MiniWindowController.shared.toggle() }
    @objc private func toggleOnTop() { MiniWindowController.shared.onTop.toggle() }
    @objc private func quit() { NSApp.terminate(nil) }
}
