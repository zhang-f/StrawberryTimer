import SwiftUI

struct TagsPage: View {
    @EnvironmentObject var store: TimerStore
    @State private var newMain = ""
    @State private var pendingDelete: TagItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "标签", subtitle: "主标签下可以有任意多个子标签。例如：科研 → egodual、subtask。")

                HStack(spacing: 10) {
                    SoftField(placeholder: "新主标签名称，例如：科研", text: $newMain, onSubmit: addMain)
                    Button { addMain() } label: { Label("添加主标签", systemImage: "plus") }
                        .buttonStyle(InkCapsuleStyle(compact: true))
                        .disabled(newMain.trimmingCharacters(in: .whitespaces).isEmpty)
                        .opacity(newMain.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
                }
                .frame(maxWidth: 560)

                ForEach(store.data.mainTags) { main in
                    MainTagEditor(main: main, onDelete: { pendingDelete = $0 })
                }
            }
            .padding(.horizontal, 34)
            .padding(.top, 34)
            .padding(.bottom, 28)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .alert("删除「\(pendingDelete?.name ?? "")」？",
               isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
               presenting: pendingDelete) { t in
            Button("删除", role: .destructive) { store.deleteTag(t.id) }
            Button("取消", role: .cancel) {}
        } message: { t in
            Text(t.parentID == nil
                 ? "会同时删除它的所有子标签，以及这些标签下的全部计时记录，无法恢复。"
                 : "会同时删除这个子标签下的全部计时记录，无法恢复。")
        }
    }

    private func addMain() {
        let n = newMain.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        store.addTag(name: n, parent: nil)
        newMain = ""
    }
}

struct MainTagEditor: View {
    @EnvironmentObject var store: TimerStore
    let main: TagItem
    let onDelete: (TagItem) -> Void
    @State private var newChild = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TagRow(tag: main, isMain: true, onDelete: onDelete)
            let kids = store.data.children(of: main.id)
            if !kids.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(kids.enumerated()), id: \.element.id) { i, child in
                        if i > 0 { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 42) }
                        TagRow(tag: child, isMain: false, onDelete: onDelete)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                .padding(.leading, 26)
            }
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.system(size: 12)).foregroundStyle(Theme.sub)
                SoftField(placeholder: "添加子标签…", text: $newChild, onSubmit: addChild)
                    .frame(maxWidth: 280)
                Button("添加", action: addChild)
                    .buttonStyle(SoftCapsuleStyle(tint: Theme.blueText))
                    .disabled(newChild.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.leading, 26)
        }
        .softCard(padding: 20)
    }

    private func addChild() {
        let n = newChild.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        store.addTag(name: n, parent: main.id)
        newChild = ""
    }
}

struct TagRow: View {
    @EnvironmentObject var store: TimerStore
    let tag: TagItem
    let isMain: Bool
    let onDelete: (TagItem) -> Void
    @State private var name = ""
    @State private var showColors = false

    var body: some View {
        HStack(spacing: 10) {
            Button { showColors.toggle() } label: {
                Circle().fill(Color(hex: tag.colorHex))
                    .frame(width: isMain ? 18 : 14, height: isMain ? 18 : 14)
                    .frame(width: 22, height: 22)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("颜色")
            .popover(isPresented: $showColors, arrowEdge: .bottom) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 5), spacing: 8) {
                    ForEach(Palette.hexes, id: \.self) { hex in
                        Button {
                            store.setColor(tag.id, hex: hex)
                            showColors = false
                        } label: {
                            Circle().fill(Color(hex: hex)).frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.white, lineWidth: hex == tag.colorHex ? 3 : 0))
                                .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
            }

            TextField("名称", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: isMain ? 17 : 14, weight: isMain ? .semibold : .regular))
                .foregroundStyle(Theme.ink)
                .onSubmit { commitName() }
                .onChange(of: name) { _, _ in commitName() }

            Spacer()

            if isMain {
                Button { store.moveMainTag(tag.id, by: -1) } label: { Image(systemName: "arrow.up") }
                    .buttonStyle(CircleIconStyle(size: 26, fill: .white)).help("上移")
                Button { store.moveMainTag(tag.id, by: 1) } label: { Image(systemName: "arrow.down") }
                    .buttonStyle(CircleIconStyle(size: 26, fill: .white)).help("下移")
            }
            Button { onDelete(tag) } label: { Image(systemName: "trash") }
                .buttonStyle(CircleIconStyle(size: 26, fill: isMain ? .white : Theme.card, tint: Color(hex: "C0392B"))).help("删除")
        }
        .onAppear { name = tag.name }
    }

    private func commitName() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if !n.isEmpty, n != tag.name { store.rename(tag.id, to: n) }
    }
}

/// 白色圆角输入框
struct SoftField: View {
    let placeholder: String
    @Binding var text: String
    var onSubmit: () -> Void = {}
    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            .onSubmit(onSubmit)
    }
}
