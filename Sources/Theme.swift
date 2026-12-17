import SwiftUI

/// 「清爽白 · 柔和大圆角」设计规范
enum Theme {
    static let window     = Color.white
    static let sidebar    = Color(hex: "F5F7F9")
    static let line       = Color(hex: "E6EAEE")
    static let card       = Color(hex: "F5F7FA")   // 普通卡片底色（无描边）
    static let cardInner  = Color.white            // 卡片里的白色区块
    static let hero       = Color(hex: "EAF2FE")   // 当前计时大卡片
    static let ink        = Color(hex: "1C1F24")   // 主文字 / 黑色按钮
    static let muted      = Color(hex: "4A5561")
    static let sub        = Color(hex: "5F6B76")   // 次要文字
    static let faint      = Color(hex: "D7DEE5")
    static let blue       = Color(hex: "2F6FDE")
    static let blueText   = Color(hex: "1F4FA8")
    static let navActive  = Color(hex: "DDEBFB")
    static let green      = Color(hex: "1FA67A")

    static let cardRadius: CGFloat = 22
    static let heroRadius: CGFloat = 26
    static let chipRadius: CGFloat = 16

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// MARK: - 卡片

struct SoftCard: ViewModifier {
    var fill: Color = Theme.card
    var radius: CGFloat = Theme.cardRadius
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
    }
}

extension View {
    func softCard(fill: Color = Theme.card, radius: CGFloat = Theme.cardRadius, padding: CGFloat = 20) -> some View {
        modifier(SoftCard(fill: fill, radius: radius, padding: padding))
    }
    /// 兼容旧调用
    func card() -> some View { softCard() }
}

// MARK: - 按钮样式

/// 黑色胶囊按钮（停止、保存等主要操作）
struct InkCapsuleStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 14 : 22)
            .padding(.vertical, compact ? 7 : 12)
            .background(Capsule().fill(Theme.ink.opacity(configuration.isPressed ? 0.8 : 1)))
            .contentShape(Capsule())
    }
}

/// 浅灰胶囊按钮（次要操作）
struct SoftCapsuleStyle: ButtonStyle {
    var tint: Color = Theme.ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color(hex: "EBEFF3").opacity(configuration.isPressed ? 0.6 : 1)))
            .contentShape(Capsule())
    }
}

/// 圆形图标按钮
struct CircleIconStyle: ButtonStyle {
    var size: CGFloat = 30
    var fill: Color = Color(hex: "EBEFF3")
    var tint: Color = Theme.muted
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Circle().fill(fill.opacity(configuration.isPressed ? 0.6 : 1)))
            .contentShape(Circle())
    }
}

// MARK: - 胶囊分段选择器

struct PillPicker<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let value = options[i].0
                let label = options[i].1
                let on = selection == value
                Button { selection = value } label: {
                    Text(label)
                        .font(.system(size: 13, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Theme.blueText : Theme.muted)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Capsule().fill(on ? Color.white : Color.clear))
                        .shadow(color: .black.opacity(on ? 0.06 : 0), radius: 2, y: 1)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Color(hex: "EBEFF3")))
    }
}

// MARK: - 页面标题

struct PageHeader: View {
    var title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.ink)
            if let subtitle { Text(subtitle).font(.system(size: 13)).foregroundStyle(Theme.sub) }
        }
    }
}

/// 软方块标签按钮（点一下开始，再点停止）
struct TagChip: View {
    let label: String
    let color: Color
    let time: TimeInterval
    let active: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: active ? "stop.fill" : "play.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(active ? .white : color)
                Text(label)
                    .font(.system(size: 14, weight: active ? .semibold : .regular))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(TimeFmt.clock(time))
                    .font(Theme.mono(12, .regular))
                    .foregroundStyle(active ? .white.opacity(0.85) : Theme.sub)
            }
            .foregroundStyle(active ? .white : Theme.ink)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                    .fill(active ? color : color.opacity(hover ? 0.16 : 0.10))
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
