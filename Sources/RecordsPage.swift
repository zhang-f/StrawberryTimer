import SwiftUI

struct RecordsPage: View {
    @EnvironmentObject var store: TimerStore
    @State private var day = Date()
    @State private var editing: TimeSession?
    @State private var adding = false

    private var dayInterval: DateInterval { Calendar.app.dateInterval(of: .day, for: day)! }

    private var sessions: [TimeSession] {
        store.data.sessions
            .filter { $0.start < dayInterval.end && ($0.end ?? store.now) > dayInterval.start }
            .sorted { $0.start > $1.start }
    }

    var body: some View {
        let list = sessions
        let dayTotal: TimeInterval = list.reduce(0) { acc, s in
            let a = max(s.start, dayInterval.start)
            let b = min(s.end ?? store.now, dayInterval.end)
            return acc + max(0, b.timeIntervalSince(a))
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center) {
                    PageHeader(title: "记录", subtitle: "忘记点计时？可以在这里补录或修改。")
                    Spacer()
                    Button { adding = true } label: { Label("补录", systemImage: "plus") }
                        .buttonStyle(InkCapsuleStyle(compact: true))
                }

                HStack(spacing: 10) {
                    Button { day = Calendar.app.date(byAdding: .day, value: -1, to: day)! } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(CircleIconStyle())
                    DatePicker("", selection: $day, displayedComponents: .date)
                        .labelsHidden().datePickerStyle(.field).frame(width: 120)
                    Button { day = Calendar.app.date(byAdding: .day, value: 1, to: day)! } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(CircleIconStyle())
                    Button("今天") { day = Date() }
                        .buttonStyle(SoftCapsuleStyle(tint: Theme.blueText))
                    Spacer()
                    Text("当天合计 \(TimeFmt.short(dayTotal)) · \(list.count) 段")
                        .font(.system(size: 13)).foregroundStyle(Theme.sub)
                }

                if list.isEmpty {
                    Text("这一天没有记录")
                        .font(.system(size: 13)).foregroundStyle(Theme.sub)
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .softCard()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                            if i > 0 { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 40) }
                            row(s)
                        }
                    }
                    .softCard(fill: Theme.card, padding: 8)
                }
            }
            .padding(.horizontal, 34)
            .padding(.top, 34)
            .padding(.bottom, 28)
        }
        .sheet(item: $editing) { s in
            SessionEditor(session: s) { store.updateSession($0) }
                .environmentObject(store)
        }
        .sheet(isPresented: $adding) {
            SessionEditor(session: nil, defaultDay: day) { s in
                if let e = s.end { store.addSession(tagID: s.tagID, start: s.start, end: e) }
            }
            .environmentObject(store)
        }
    }

    private func row(_ s: TimeSession) -> some View {
        let end = s.end ?? store.now
        let color = store.data.color(s.tagID)
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.opacity(0.14))
                .frame(width: 28, height: 28)
                .overlay(Circle().fill(color).frame(width: 9, height: 9))
            Text(store.data.fullName(s.tagID))
                .font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.ink)
                .frame(width: 200, alignment: .leading).lineLimit(1)
            Text("\(s.start.formatted(date: .omitted, time: .shortened)) – \(s.end == nil ? "进行中" : end.formatted(date: .omitted, time: .shortened))")
                .font(.system(size: 13)).foregroundStyle(Theme.sub).monospacedDigit()
            Spacer()
            Text(TimeFmt.clock(end.timeIntervalSince(s.start)))
                .font(Theme.mono(14, .medium)).foregroundStyle(Theme.ink)
            if s.end != nil {
                Button { editing = s } label: { Image(systemName: "pencil") }
                    .buttonStyle(CircleIconStyle(size: 28, fill: .white)).help("编辑")
            }
            Button { store.deleteSession(s.id) } label: { Image(systemName: "trash") }
                .buttonStyle(CircleIconStyle(size: 28, fill: .white, tint: Color(hex: "C0392B"))).help("删除")
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
    }
}

struct SessionEditor: View {
    @EnvironmentObject var store: TimerStore
    @Environment(\.dismiss) private var dismiss
    let original: TimeSession?
    let onSave: (TimeSession) -> Void

    @State private var tagID: UUID?
    @State private var start: Date
    @State private var end: Date

    init(session: TimeSession?, defaultDay: Date = Date(), onSave: @escaping (TimeSession) -> Void) {
        original = session
        self.onSave = onSave
        let base = Calendar.app.date(bySettingHour: 9, minute: 0, second: 0, of: defaultDay) ?? defaultDay
        _tagID = State(initialValue: session?.tagID)
        _start = State(initialValue: session?.start ?? base)
        _end = State(initialValue: session?.end ?? base.addingTimeInterval(3600))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(original == nil ? "补录一段时间" : "编辑记录").font(.title3.bold())
            Form {
                Picker("标签", selection: $tagID) {
                    Text("请选择").tag(UUID?.none)
                    ForEach(store.data.orderedTags) { t in
                        Text(t.parentID == nil ? t.name : "　\(store.data.fullName(t.id))").tag(UUID?.some(t.id))
                    }
                }
                DatePicker("开始", selection: $start)
                DatePicker("结束", selection: $end)
                Text("时长 \(TimeFmt.clock(end.timeIntervalSince(start)))").foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(SoftCapsuleStyle())
                    .keyboardShortcut(.cancelAction)
                Button("保存") {
                    guard let tagID else { return }
                    var s = original ?? TimeSession(tagID: tagID, start: start)
                    s.tagID = tagID; s.start = start; s.end = end
                    onSave(s)
                    dismiss()
                }
                .buttonStyle(InkCapsuleStyle(compact: true))
                .keyboardShortcut(.defaultAction)
                .disabled(tagID == nil || end <= start)
                .opacity(tagID == nil || end <= start ? 0.4 : 1)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}
