import SwiftUI
import Charts

enum Period: String, CaseIterable, Identifiable {
    case day = "日", week = "周", month = "月"
    var id: String { rawValue }
    var component: Calendar.Component {
        switch self { case .day: .day; case .week: .weekOfYear; case .month: .month }
    }
}

private struct Series: Identifiable {
    let id: UUID
    let name: String
    let color: Color
    let seconds: TimeInterval
}

private struct BucketPoint: Identifiable {
    let id = UUID()
    let date: Date
    let series: String
    let value: Double
}

struct StatsPage: View {
    @EnvironmentObject var store: TimerStore
    @State private var period: Period = .week
    @State private var anchor = Date()
    @State private var byMain = true

    private var cal: Calendar { .app }
    private var interval: DateInterval { cal.dateInterval(of: period.component, for: anchor)! }

    private func key(_ tagID: UUID) -> UUID { byMain ? store.data.rootID(tagID) : tagID }
    private func name(_ id: UUID) -> String { byMain ? (store.data.tag(id)?.name ?? "已删除标签") : store.data.fullName(id) }

    private func grouped(_ totals: [UUID: TimeInterval]) -> [UUID: TimeInterval] {
        var r: [UUID: TimeInterval] = [:]
        for (k, v) in totals { r[key(k), default: 0] += v }
        return r
    }

    private var series: [Series] {
        let g = grouped(store.data.totals(in: interval, now: store.now))
        let order = store.data.orderedTags.map(\.id)
        return g.filter { $0.value > 0 }
            .map { Series(id: $0.key, name: name($0.key), color: store.data.color($0.key), seconds: $0.value) }
            .sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
    }

    /// 日视图按小时分桶（单位：分钟），周/月视图按天分桶（单位：小时）
    private var buckets: [BucketPoint] {
        let unit: Calendar.Component = period == .day ? .hour : .day
        var points: [BucketPoint] = []
        var t = interval.start
        while t < interval.end {
            let next = cal.date(byAdding: unit, value: 1, to: t)!
            let g = grouped(store.data.totals(in: DateInterval(start: t, end: next), now: store.now))
            for (k, v) in g where v > 0 {
                points.append(BucketPoint(date: t, series: name(k), value: period == .day ? v / 60 : v / 3600))
            }
            t = next
        }
        return points
    }

    private var title: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        switch period {
        case .day:
            f.dateFormat = "yyyy年M月d日 EEEE"
            return f.string(from: interval.start)
        case .week:
            f.dateFormat = "M月d日"
            let end = interval.end.addingTimeInterval(-1)
            return "\(f.string(from: interval.start)) – \(f.string(from: end))"
        case .month:
            f.dateFormat = "yyyy年M月"
            return f.string(from: interval.start)
        }
    }

    var body: some View {
        let ss = series
        let total = ss.reduce(0) { $0 + $1.seconds }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center) {
                    PageHeader(title: "统计")
                    Spacer()
                    PillPicker(selection: $byMain, options: [(true, "按主标签"), (false, "按子标签")])
                    PillPicker(selection: $period, options: Period.allCases.map { ($0, $0.rawValue) })
                }

                HStack(spacing: 10) {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(CircleIconStyle())
                    Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                        .frame(minWidth: 210)
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(CircleIconStyle())
                    Button("今天") { anchor = Date() }
                        .buttonStyle(SoftCapsuleStyle(tint: Theme.blueText))
                    Spacer()
                }

                summaryRow(total: total, ss: ss)

                HStack(alignment: .top, spacing: 18) {
                    trendChart(ss)
                        .softCard()
                        .frame(maxWidth: .infinity)
                    donut(ss, total: total)
                        .softCard()
                        .frame(width: 280)
                }

                rankingCard(ss, total: total)
            }
            .padding(.horizontal, 34)
            .padding(.top, 34)
            .padding(.bottom, 28)
        }
    }

    private func shift(_ n: Int) {
        anchor = cal.date(byAdding: period.component, value: n, to: anchor) ?? anchor
    }

    // MARK: 概览

    private func summaryRow(total: TimeInterval, ss: [Series]) -> some View {
        let days: Int = {
            switch period {
            case .day: return 1
            default:
                let end = min(interval.end, store.now)
                let d = cal.dateComponents([.day], from: interval.start, to: end).day ?? 0
                return max(1, min(d + 1, cal.dateComponents([.day], from: interval.start, to: interval.end).day ?? 1))
            }
        }()
        let count = store.data.sessions.filter { $0.start < interval.end && ($0.end ?? store.now) > interval.start }.count
        let top = ss.max { $0.seconds < $1.seconds }
        return HStack(spacing: 14) {
            StatTile(title: "总计", value: TimeFmt.short(total), color: Theme.blue)
            StatTile(title: period == .day ? "计时次数" : "日均", value: period == .day ? "\(count) 次" : TimeFmt.short(total / Double(days)), color: Palette.accent)
            StatTile(title: "最多投入", value: top?.name ?? "—", color: top?.color ?? .gray)
            StatTile(title: "标签数", value: "\(ss.count)", color: Theme.muted)
        }
    }

    // MARK: 趋势图

    private func trendChart(_ ss: [Series]) -> some View {
        let pts = buckets
        return VStack(alignment: .leading, spacing: 10) {
            Text(period == .day ? "每小时分布（分钟）" : "每日时长（小时）").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
            if pts.isEmpty {
                emptyView.frame(height: 240)
            } else {
                Chart(pts) { p in
                    BarMark(
                        x: .value("时间", p.date, unit: period == .day ? .hour : .day),
                        y: .value("时长", p.value)
                    )
                    .foregroundStyle(by: .value("标签", p.series))
                    .cornerRadius(4)
                }
                .chartForegroundStyleScale(domain: ss.map(\.name), range: ss.map(\.color))
                .chartXScale(domain: interval.start...interval.end)
                .chartXAxis {
                    if period == .day {
                        AxisMarks(values: .stride(by: .hour, count: 3)) { _ in
                            AxisGridLine(); AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .omitted)))
                        }
                    } else if period == .week {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisGridLine(); AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                        }
                    } else {
                        AxisMarks(values: .stride(by: .day, count: 5)) { _ in
                            AxisGridLine(); AxisValueLabel(format: .dateTime.day())
                        }
                    }
                }
                .chartLegend(position: .bottom, alignment: .leading)
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .frame(height: 240)
            }
        }
    }

    // MARK: 环形图

    private func donut(_ ss: [Series], total: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("占比").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
            if ss.isEmpty {
                emptyView.frame(height: 240)
            } else {
                Chart(ss) { s in
                    SectorMark(angle: .value("时长", s.seconds), innerRadius: .ratio(0.62), angularInset: 1.5)
                        .foregroundStyle(s.color)
                        .cornerRadius(3)
                }
                .chartBackground { _ in
                    VStack(spacing: 2) {
                        Text("合计").font(.system(size: 12)).foregroundStyle(Theme.sub)
                        Text(TimeFmt.short(total)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                    }
                }
                .frame(height: 240)
            }
        }
    }

    // MARK: 排行

    private func rankingCard(_ ss: [Series], total: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("明细").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
            if ss.isEmpty { emptyView } else {
                ForEach(ss.sorted { $0.seconds > $1.seconds }) { s in
                    HStack(spacing: 10) {
                        Circle().fill(s.color).frame(width: 9, height: 9)
                        Text(s.name).frame(width: 170, alignment: .leading).lineLimit(1)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white)
                                Capsule().fill(s.color)
                                    .frame(width: max(4, geo.size.width * s.seconds / max(total, 1)))
                            }
                        }
                        .frame(height: 8)
                        Text(TimeFmt.short(s.seconds)).monospacedDigit().frame(width: 90, alignment: .trailing)
                        Text(String(format: "%.0f%%", s.seconds / max(total, 1) * 100))
                            .foregroundStyle(.secondary).monospacedDigit().frame(width: 44, alignment: .trailing)
                    }
                }
            }
        }
        .softCard()
    }

    private var emptyView: some View {
        Text("这段时间还没有记录")
            .font(.system(size: 13))
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title).font(.system(size: 12)).foregroundStyle(Theme.sub)
            }
            Text(value).font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(radius: 18, padding: 16)
    }
}
