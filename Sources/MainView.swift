import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case timer = "计时"
    case stats = "统计"
    case records = "记录"
    case tags = "标签"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .timer: "timer"
        case .stats: "chart.bar.fill"
        case .records: "list.bullet"
        case .tags: "tag.fill"
        }
    }
}

struct MainView: View {
    @EnvironmentObject var store: TimerStore
    @State private var page: Page = .timer

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $page)
            Rectangle().fill(Theme.line).frame(width: 1)
            Group {
                switch page {
                case .timer: TimerPage()
                case .stats: StatsPage()
                case .records: RecordsPage()
                case .tags: TagsPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.window)
        }
        .ignoresSafeArea()
        .tint(Theme.blue)
        .environment(\.colorScheme, .light)
    }
}

struct Sidebar: View {
    @EnvironmentObject var store: TimerStore
    @Binding var page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // 给左上角的红绿灯留位置
            Spacer().frame(height: 44)
            HStack(spacing: 10) {
                PixelStrawberry(size: 24)
                Text("草莓计时").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 18)

            ForEach(Page.allCases) { p in
                NavItem(page: p, active: page == p) { page = p }
            }

            Spacer()

            TodayCard()
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
        .frame(width: 210)
        .frame(maxHeight: .infinity)
        .background(Theme.sidebar)
    }
}

struct NavItem: View {
    let page: Page
    let active: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: page.icon).font(.system(size: 13)).frame(width: 18)
                Text(page.rawValue).font(.system(size: 14, weight: active ? .semibold : .regular))
                Spacer()
            }
            .foregroundStyle(active ? Theme.blueText : Theme.muted)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(Capsule().fill(active ? Theme.navActive : (hover ? Color.black.opacity(0.04) : .clear)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

/// 侧边栏底部：今日合计 + 当前计时
struct TodayCard: View {
    @EnvironmentObject var store: TimerStore

    private var segments: [(Color, TimeInterval)] {
        let data = store.data
        let today = Calendar.app.dateInterval(of: .day, for: store.now)!
        let totals = data.totals(in: today, now: store.now)
        var out: [(Color, TimeInterval)] = []
        for m in data.mainTags {
            let ids = [m.id] + data.children(of: m.id).map(\.id)
            let t = ids.reduce(0) { $0 + (totals[$1] ?? 0) }
            if t > 0 { out.append((Color(hex: m.colorHex), t)) }
        }
        return out
    }

    var body: some View {
        let data = store.data
        let byRoot = segments
        let sum: TimeInterval = byRoot.reduce(0) { $0 + $1.1 }
        VStack(alignment: .leading, spacing: 8) {
            Text("今日合计").font(.system(size: 12)).foregroundStyle(Theme.sub)
            Text(TimeFmt.clock(sum)).font(Theme.mono(20)).foregroundStyle(Theme.ink)
            GeometryReader { geo in
                HStack(spacing: 2) {
                    if sum == 0 {
                        Capsule().fill(Theme.faint)
                    } else {
                        ForEach(Array(byRoot.enumerated()), id: \.offset) { _, item in
                            Capsule().fill(item.0)
                                .frame(width: max(3, (geo.size.width - CGFloat(byRoot.count - 1) * 2) * item.1 / sum))
                        }
                    }
                }
            }
            .frame(height: 6)
            if let r = store.running {
                HStack(spacing: 6) {
                    Circle().fill(data.color(r.tagID)).frame(width: 7, height: 7)
                    Text(data.fullName(r.tagID)).font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
                    Spacer()
                    Button { store.stop() } label: { Image(systemName: "stop.fill") }
                        .buttonStyle(CircleIconStyle(size: 24, fill: Theme.ink, tint: .white))
                        .help("停止")
                }
                .padding(.top, 2)
            }
        }
        .softCard(fill: .white, radius: 18, padding: 14)
    }
}
