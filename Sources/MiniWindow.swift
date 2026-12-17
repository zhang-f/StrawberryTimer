import SwiftUI
import AppKit

/// 桌面悬浮小窗（类似桌面小组件）：默认贴在桌面层，可拖动；可切换「置顶」
@MainActor
final class MiniWindowController {
    static let shared = MiniWindowController()

    private var panel: NSPanel?
    private let defaults = UserDefaults.standard

    var isVisible: Bool { panel?.isVisible ?? false }

    var onTop: Bool {
        get { defaults.bool(forKey: "miniOnTop") }
        set {
            defaults.set(newValue, forKey: "miniOnTop")
            applyLevel()
            if newValue { show() }
        }
    }

    /// 启动时恢复上次的显示状态（默认显示）
    func restore() {
        if defaults.object(forKey: "miniVisible") == nil || defaults.bool(forKey: "miniVisible") { show() }
    }

    func toggle() { isVisible ? hide() : show() }

    func show() {
        if panel == nil { panel = makePanel() }
        applyLevel()
        panel?.orderFrontRegardless()
        defaults.set(true, forKey: "miniVisible")
    }

    func hide() {
        panel?.orderOut(nil)
        defaults.set(false, forKey: "miniVisible")
    }

    private func applyLevel() {
        guard let panel else { return }
        if onTop {
            panel.level = .floating
        } else {
            // 放在桌面图标之上、普通窗口之下，像桌面小组件一样
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
    }

    private func makePanel() -> NSPanel {
        let size = NSSize(width: 300, height: 176)
        let p = MiniPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.isMovableByWindowBackground = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]

        let host = FirstClickHostingView(rootView: MiniView(onHide: { [weak self] in self?.hide() })
            .environmentObject(TimerStore.shared))
        host.frame = NSRect(origin: .zero, size: size)
        p.contentView = host

        if !p.setFrameUsingName("MiniWindow"), let screen = NSScreen.main {
            let v = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: v.maxX - size.width - 24, y: v.maxY - size.height - 24))
        }
        p.setFrameAutosaveName("MiniWindow")
        return p
    }
}

final class MiniPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// 第一次点击就能触发按钮（不用先点一下激活窗口）
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct MiniView: View {
    @EnvironmentObject var store: TimerStore
    var onHide: () -> Void
    @State private var hover = false

    private var todayTotal: TimeInterval {
        store.data.total(in: Calendar.app.dateInterval(of: .day, for: store.now)!, now: store.now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                PixelStrawberry(size: 15)
                Text("草莓计时").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted)
                Spacer()
                if hover {
                    Button(action: onHide) { Image(systemName: "xmark") }
                        .buttonStyle(CircleIconStyle(size: 20))
                        .help("隐藏小窗（右键菜单栏草莓可重新打开）")
                } else {
                    Text("今日 \(TimeFmt.short(todayTotal))").font(.system(size: 12)).foregroundStyle(Theme.sub)
                }
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    if let r = store.running {
                        HStack(spacing: 6) {
                            Text(store.data.fullName(r.tagID))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(store.data.color(r.tagID)).lineLimit(1)
                            Text("本次 \(TimeFmt.clock(store.elapsed))")
                                .font(.system(size: 11)).foregroundStyle(Theme.sub).monospacedDigit()
                        }
                        Text(TimeFmt.clock(store.runningTodayTotal))
                            .font(Theme.mono(30)).foregroundStyle(Theme.ink)
                    } else {
                        Text("未在计时").font(.system(size: 12)).foregroundStyle(Theme.sub)
                        Text("00:00").font(Theme.mono(30)).foregroundStyle(Theme.faint)
                    }
                }
                Spacer()
                if store.running != nil {
                    Button { store.stop() } label: { Image(systemName: "stop.fill") }
                        .buttonStyle(CircleIconStyle(size: 40, fill: Theme.ink, tint: .white))
                        .help("停止")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(store.data.orderedTags) { t in
                        let active = store.running?.tagID == t.id
                        let c = Color(hex: t.colorHex)
                        Button { store.toggle(t.id) } label: {
                            Text(t.name)
                                .font(.system(size: 12, weight: active ? .semibold : .regular))
                                .lineLimit(1)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .foregroundStyle(active ? .white : Theme.ink)
                                .background(Capsule().fill(active ? c : c.opacity(0.12)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help(store.data.fullName(t.id))
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 300, height: 176)
        .background(DragHandle())
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.white))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onHover { hover = $0 }
        .environment(\.colorScheme, .light)
    }
}

/// 按住小窗空白处即可拖动
struct DragHandle: NSViewRepresentable {
    final class HandleView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
    func makeNSView(context: Context) -> NSView { HandleView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
