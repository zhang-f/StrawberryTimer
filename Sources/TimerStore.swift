import Foundation
import SwiftUI

@MainActor
final class TimerStore: ObservableObject {
    static let shared = TimerStore()

    @Published private(set) var data: AppData
    @Published private(set) var now = Date()

    private var ticker: Timer?
    private var lastWrite: Date?

    private init() {
        data = SharedStore.load()
        lastWrite = SharedStore.modificationDate
        if SharedStore.modificationDate == nil { SharedStore.save(data) }
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(ticker!, forMode: .common)
    }

    private func tick() {
        now = Date()
        // 小组件里点了“停止/开始”会直接写文件，这里检测到变化就重新读取
        if let m = SharedStore.modificationDate, m != lastWrite {
            lastWrite = m
            data = SharedStore.load()
        }
    }

    private func commit(_ change: (inout AppData) -> Void) {
        var d = data
        change(&d)
        data = d
        SharedStore.save(d)
        lastWrite = SharedStore.modificationDate
    }

    // MARK: 计时

    var running: TimeSession? { data.running }

    var elapsed: TimeInterval {
        guard let r = running else { return 0 }
        return now.timeIntervalSince(r.start)
    }

    /// 正在计时的标签今天的累计时长
    var runningTodayTotal: TimeInterval {
        guard let r = running else { return 0 }
        return data.todayTotal(r.tagID, now: now)
    }

    func start(_ tagID: UUID) { commit { $0.start(tagID: tagID) } }
    func stop() { commit { $0.stopRunning() } }

    func toggle(_ tagID: UUID) {
        if running?.tagID == tagID { stop() } else { start(tagID) }
    }

    // MARK: 标签

    @discardableResult
    func addTag(name: String, parent: UUID?) -> UUID {
        let used = Set(data.tags.map(\.colorHex))
        let color = Palette.hexes.first { !used.contains($0) } ?? Palette.hexes[data.tags.count % Palette.hexes.count]
        let t = TagItem(name: name, colorHex: color, parentID: parent)
        commit { $0.tags.append(t) }
        return t.id
    }

    func rename(_ id: UUID, to name: String) {
        commit { d in if let i = d.tags.firstIndex(where: { $0.id == id }) { d.tags[i].name = name } }
    }

    func setColor(_ id: UUID, hex: String) {
        commit { d in if let i = d.tags.firstIndex(where: { $0.id == id }) { d.tags[i].colorHex = hex } }
    }

    /// 删除标签及其子标签，以及它们的全部计时记录
    func deleteTag(_ id: UUID) {
        commit { d in
            let ids = Set([id] + d.children(of: id).map(\.id))
            d.tags.removeAll { ids.contains($0.id) }
            d.sessions.removeAll { ids.contains($0.tagID) }
        }
    }

    func moveMainTag(_ id: UUID, by offset: Int) {
        commit { d in
            let mains = d.mainTags.map(\.id)
            guard let i = mains.firstIndex(of: id) else { return }
            let j = i + offset
            guard mains.indices.contains(j),
                  let a = d.tags.firstIndex(where: { $0.id == mains[i] }),
                  let b = d.tags.firstIndex(where: { $0.id == mains[j] }) else { return }
            d.tags.swapAt(a, b)
        }
    }

    // MARK: 记录

    func addSession(tagID: UUID, start: Date, end: Date) {
        guard end > start else { return }
        commit { $0.sessions.append(TimeSession(tagID: tagID, start: start, end: end)) }
    }

    func updateSession(_ s: TimeSession) {
        commit { d in if let i = d.sessions.firstIndex(where: { $0.id == s.id }) { d.sessions[i] = s } }
    }

    func deleteSession(_ id: UUID) {
        commit { $0.sessions.removeAll { $0.id == id } }
    }
}
