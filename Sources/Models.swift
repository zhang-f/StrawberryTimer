import Foundation
import SwiftUI

// MARK: - 数据模型

struct TagItem: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String
    var parentID: UUID?
}

struct TimeSession: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var tagID: UUID
    var start: Date
    var end: Date?
}

struct AppData: Codable {
    var tags: [TagItem] = []
    var sessions: [TimeSession] = []

    static var sample: AppData {
        let research = TagItem(name: "科研", colorHex: Palette.hexes[0])
        let study = TagItem(name: "学习", colorHex: Palette.hexes[2])
        let rest = TagItem(name: "休息", colorHex: Palette.hexes[6])
        return AppData(tags: [
            research,
            TagItem(name: "egodual", colorHex: Palette.hexes[1], parentID: research.id),
            TagItem(name: "subtask", colorHex: Palette.hexes[4], parentID: research.id),
            study,
            rest,
        ], sessions: [])
    }

    // MARK: 查询

    var running: TimeSession? { sessions.first { $0.end == nil } }

    func tag(_ id: UUID?) -> TagItem? {
        guard let id else { return nil }
        return tags.first { $0.id == id }
    }

    var mainTags: [TagItem] { tags.filter { $0.parentID == nil } }

    func children(of id: UUID) -> [TagItem] { tags.filter { $0.parentID == id } }

    /// 主标签在前、子标签紧随其后的顺序
    var orderedTags: [TagItem] {
        mainTags.flatMap { [$0] + children(of: $0.id) }
    }

    func fullName(_ id: UUID?) -> String {
        guard let t = tag(id) else { return "已删除标签" }
        if let p = tag(t.parentID) { return "\(p.name) / \(t.name)" }
        return t.name
    }

    func color(_ id: UUID?) -> Color {
        Color(hex: tag(id)?.colorHex ?? "8E9AA6")
    }

    /// 标签所属的主标签 id
    func rootID(_ id: UUID) -> UUID {
        tag(id)?.parentID ?? id
    }

    // MARK: 计时操作

    mutating func stopRunning(at date: Date = Date()) {
        if let i = sessions.firstIndex(where: { $0.end == nil }) {
            if date.timeIntervalSince(sessions[i].start) < 1 {
                sessions.remove(at: i)
            } else {
                sessions[i].end = date
            }
        }
    }

    mutating func start(tagID: UUID, at date: Date = Date()) {
        stopRunning(at: date)
        sessions.append(TimeSession(tagID: tagID, start: date))
    }

    // MARK: 统计

    /// 某段时间内，每个标签（叶子）累计的秒数
    func totals(in interval: DateInterval, now: Date = Date()) -> [UUID: TimeInterval] {
        var result: [UUID: TimeInterval] = [:]
        for s in sessions {
            let end = s.end ?? now
            let a = max(s.start, interval.start)
            let b = min(end, interval.end)
            if b > a { result[s.tagID, default: 0] += b.timeIntervalSince(a) }
        }
        return result
    }

    /// 某标签今天的累计时长（含正在进行的这段）
    func todayTotal(_ tagID: UUID, now: Date = Date()) -> TimeInterval {
        totals(in: Calendar.app.dateInterval(of: .day, for: now)!, now: now)[tagID] ?? 0
    }

    func total(in interval: DateInterval, now: Date = Date()) -> TimeInterval {
        totals(in: interval, now: now).values.reduce(0, +)
    }
}

// MARK: - 配色（蓝 / 绿 / 青 / 灰 / 黑）

enum Palette {
    static let hexes: [String] = [
        "2F6FDE", // 蓝
        "5B9BF0", // 浅蓝
        "1FA67A", // 绿
        "6CCB9E", // 浅绿
        "17A2B8", // 青
        "0E5E6F", // 深青
        "8E9AA6", // 灰
        "4A5561", // 深灰
        "1C1F24", // 黑
        "3F51B5", // 靛蓝
    ]
    static let accent = Color(hex: "1FA67A")
    static let blue = Color(hex: "2F6FDE")
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: 1)
    }
}

// MARK: - 时间工具

enum TimeFmt {
    /// 1:02:03 或 12:03
    static func clock(_ t: TimeInterval) -> String {
        let s = Int(max(0, t))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    /// 1小时05分 / 3分20秒 / 45秒
    static func short(_ t: TimeInterval) -> String {
        let s = Int(max(0, t))
        if s >= 3600 { return "\(s / 3600)小时\(String(format: "%02d", (s % 3600) / 60))分" }
        if s >= 60 { return "\(s / 60)分\(String(format: "%02d", s % 60))秒" }
        return "\(s)秒"
    }
}

extension Calendar {
    /// 周一为一周第一天
    static var app: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }
}

// MARK: - 共享存储（App 与小组件通过 App Group 共用同一个 JSON 文件）

enum SharedStore {
    static var groupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String
    }

    static var directory: URL {
        if let g = groupID, !g.hasPrefix("$"),
           let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) {
            return url
        }
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StrawberryTimer", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var fileURL: URL { directory.appendingPathComponent("data.json") }

    static func load() -> AppData {
        guard let d = try? Data(contentsOf: fileURL) else { return .sample }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .secondsSince1970
        return (try? dec.decode(AppData.self, from: d)) ?? .sample
    }

    static func save(_ data: AppData) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        if let d = try? enc.encode(data) {
            try? d.write(to: fileURL, options: .atomic)
        }
    }

    static var modificationDate: Date? {
        (try? FileManager.default.attributesOfItem(atPath: fileURL.path))?[.modificationDate] as? Date
    }
}
