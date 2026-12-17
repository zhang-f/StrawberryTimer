import SwiftUI

struct TimerPage: View {
    @EnvironmentObject var store: TimerStore

    private var todayTotals: [UUID: TimeInterval] {
        store.data.totals(in: Calendar.app.dateInterval(of: .day, for: store.now)!, now: store.now)
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: store.now)
    }

    var body: some View {
        let totals = todayTotals
        let mains = store.data.mainTags
        let withKids = mains.filter { !store.data.children(of: $0.id).isEmpty }
        let solo = mains.filter { store.data.children(of: $0.id).isEmpty }

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    PageHeader(title: "计时")
                    Spacer()
                    Text(dateText).font(.system(size: 13)).foregroundStyle(Theme.sub)
                }

                HStack(alignment: .top, spacing: 18) {
                    HeroCard()
                    WeekCard().frame(width: 230)
                }
                .fixedSize(horizontal: false, vertical: true)

                ForEach(withKids) { main in
                    TagGroupCard(main: main, totals: totals)
                }

                // 没有子标签的主标签：两列并排
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 18) {
                    ForEach(solo) { main in
                        TagGroupCard(main: main, totals: totals)
                    }
                }

                if mains.isEmpty {
                    Text("还没有标签，去「标签」页添加吧。").foregroundStyle(Theme.sub)
                }
            }
            .padding(.horizontal, 34)
            .padding(.top, 34)
            .padding(.bottom, 28)
        }
    }
}

/// 当前计时大卡片
struct HeroCard: View {
    @EnvironmentObject var store: TimerStore

    var body: some View {
        let todayAll = store.data.total(in: Calendar.app.dateInterval(of: .day, for: store.now)!, now: store.now)
        HStack(spacing: 20) {
            PixelStrawberry(size: 50)
            VStack(alignment: .leading, spacing: 2) {
                if let r = store.running {
                    Text(store.data.fullName(r.tagID))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(store.data.color(r.tagID))
                    Text(TimeFmt.clock(store.runningTodayTotal))
                        .font(Theme.mono(52))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                    Text("今日累计 · 本次 \(TimeFmt.clock(store.elapsed)) · 开始于 \(r.start.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 12)).foregroundStyle(Theme.sub).monospacedDigit()
                } else {
                    Text("未在计时").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.sub)
                    Text("00:00").font(Theme.mono(52)).foregroundStyle(Theme.faint)
                    Text("点下面的标签开始 · 今日合计 \(TimeFmt.short(todayAll))")
                        .font(.system(size: 12)).foregroundStyle(Theme.sub)
                }
            }
            Spacer(minLength: 8)
            if store.running != nil {
                Button { store.stop() } label: { Label("停止", systemImage: "stop.fill") }
                    .buttonStyle(InkCapsuleStyle())
                    .keyboardShortcut(".", modifiers: .command)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .softCard(fill: Theme.hero, radius: Theme.heroRadius, padding: 24)
    }
}

/// 本周小柱状图
struct WeekCard: View {
    @EnvironmentObject var store: TimerStore

    private var days: [(String, TimeInterval, Bool)] {
        let cal = Calendar.app
        let week = cal.dateInterval(of: .weekOfYear, for: store.now)!
        let names = ["一", "二", "三", "四", "五", "六", "日"]
        return (0..<7).map { i in
            let d = cal.date(byAdding: .day, value: i, to: week.start)!
            let iv = cal.dateInterval(of: .day, for: d)!
            return (names[i], store.data.total(in: iv, now: store.now), cal.isDate(d, inSameDayAs: store.now))
        }
    }

    var body: some View {
        let ds = days
        let total: TimeInterval = ds.reduce(0) { $0 + $1.1 }
        let maxV: TimeInterval = max(ds.map(\.1).max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 2) {
            Text("本周").font(.system(size: 13)).foregroundStyle(Theme.sub)
            Text(TimeFmt.short(total)).font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.ink)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(ds.indices, id: \.self) { i in
                    let v = ds[i].1
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(v == 0 ? Theme.faint : (ds[i].2 ? Theme.green : Theme.blue))
                        .frame(height: max(5, 70 * v / maxV))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 70, alignment: .bottom)
            .padding(.top, 10)
            HStack(spacing: 8) {
                ForEach(ds.indices, id: \.self) { i in
                    Text(ds[i].0).font(.system(size: 11)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard()
    }
}

struct TagGroupCard: View {
    @EnvironmentObject var store: TimerStore
    let main: TagItem
    let totals: [UUID: TimeInterval]

    var body: some View {
        let kids = store.data.children(of: main.id)
        let groupTotal: TimeInterval = ([main.id] + kids.map(\.id)).reduce(0) { $0 + (totals[$1] ?? 0) }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(main.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Text("今日 \(TimeFmt.short(groupTotal))").font(.system(size: 13)).foregroundStyle(Theme.sub)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                chip(main, label: kids.isEmpty ? main.name : "\(main.name)（通用）")
                ForEach(kids) { k in chip(k, label: k.name) }
            }
        }
        .softCard(padding: 20)
    }

    private func chip(_ t: TagItem, label: String) -> some View {
        TagChip(label: label,
                color: Color(hex: t.colorHex),
                time: totals[t.id] ?? 0,
                active: store.running?.tagID == t.id) {
            store.toggle(t.id)
        }
    }
}
