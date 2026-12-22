import DaylistCore
import SwiftUI

struct TaskList: View {
    @EnvironmentObject private var store: TaskStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tasks: [TaskItem]
    let finishedCount: Int

    @State private var heights: [UUID: CGFloat] = [:]
    @State private var drag: Drag?

    private struct Drag: Equatable {
        var id: UUID
        var from: Int
        var target: Int
        var translation: CGFloat
    }

    var body: some View {
        if tasks.isEmpty {
            empty
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                        TaskRow(task: task)
                            .background(GeometryReader { proxy in
                                Color.clear.preference(key: RowHeights.self, value: [task.id: proxy.size.height])
                            })
                            .background(drag?.id == task.id
                                ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 6))
                            .shadow(color: .black.opacity(drag?.id == task.id ? 0.2 : 0), radius: 4, y: 1)
                            .offset(y: offset(for: index, id: task.id))
                            .zIndex(drag?.id == task.id ? 1 : 0)
                            .animation(reduceMotion || drag?.id == task.id ? nil : .snappy(duration: 0.18), value: drag?.target)
                            .gesture(reorderGesture(task.id, at: index), including: store.editingID == task.id ? .subviews : .all)
                    }
                }
                .padding(.horizontal, 6).padding(.vertical, 6)
                .onPreferenceChange(RowHeights.self) { heights = $0 }
                .animation(reduceMotion || drag != nil ? nil : .snappy(duration: 0.2), value: tasks.map(\.id))
            }
            .id(store.selectedDay)
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: finishedCount > 0 ? "checkmark.circle" : "checklist")
                .font(.largeTitle).foregroundStyle(.tertiary)
            Text(finishedCount > 0 ? "All Done" : "No Tasks").font(.headline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func offset(for index: Int, id: UUID) -> CGFloat {
        guard let drag else { return 0 }
        if drag.id == id { return drag.translation }
        return DragReorder.shift(for: index, from: drag.from, target: drag.target, draggedHeight: heights[drag.id] ?? 0)
    }

    private func reorderGesture(_ id: UUID, at index: Int) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                let from = drag?.from ?? index
                let target = DragReorder.target(
                    from: from, translation: value.translation.height,
                    heights: tasks.map { heights[$0.id] ?? 0 },
                    allowed: TaskBook.allowedPositions(for: id, in: tasks))
                drag = Drag(id: id, from: from, target: target, translation: value.translation.height)
            }
            .onEnded { _ in
                guard let finished = drag else { return }
                drag = nil
                store.reorder(finished.id, toVisible: finished.target)
            }
    }
}

private struct RowHeights: PreferenceKey {
    static let defaultValue: [UUID: CGFloat] = [:]
    static func reduce(value: inout [UUID: CGFloat], nextValue: () -> [UUID: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

struct TaskRow: View {
    @EnvironmentObject private var store: TaskStore
    @EnvironmentObject private var catcher: LinkCatcher
    let task: TaskItem

    @State private var isHovered = false
    @State private var draft = ""
    @State private var isDrafting = false
    @FocusState private var isFocused: Bool

    private var isEditing: Bool { store.editingID == task.id }
    private var isWaiting: Bool { catcher.waitingID == task.id }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button { store.toggleDone(task.id) } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Mark as Not Done" : "Mark as Done")

            VStack(alignment: .leading, spacing: 3) {
                title
                if isWaiting { waitingLabel } else if let link = task.link { linkButton(link) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            iconButton("link", isWaiting ? "Stop Waiting for a Link" : task.link == nil ? "Add Link" : "Replace Link",
                       tint: isWaiting ? .accentColor : .secondary, isVisible: isHovered || isWaiting) {
                catcher.toggle(for: task.id)
            }
            iconButton(task.isStarred ? "star.fill" : "star", task.isStarred ? "Remove Star" : "Mark as Important",
                       tint: task.isStarred ? .yellow : .secondary, isVisible: isHovered || task.isStarred) {
                store.toggleStar(task.id)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(isHovered || isEditing ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear),
                    in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .contextMenu { menu }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Move Up") { store.nudge(task.id, by: -1) }
        .accessibilityAction(named: "Move Down") { store.nudge(task.id, by: 1) }
    }

    @ViewBuilder private var title: some View {
        if isEditing {
            TextField("Task", text: $draft, axis: .vertical)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onAppear {
                    draft = task.title
                    isDrafting = true
                    isFocused = true
                }
                .onSubmit { finishEditing(saving: true) }
                .onExitCommand { finishEditing(saving: false) }
                .onChange(of: isFocused) { _, focused in if !focused { finishEditing(saving: true) } }
                .onDisappear { finishEditing(saving: true) }
        } else {
            Text(task.title)
                .strikethrough(task.isDone)
                .foregroundStyle(task.isDone ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { store.editingID = task.id }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Edits the task")
        }
    }

    /// Runs once per edit, whether it ends with Return, Escape, a click elsewhere or a change of day.
    private func finishEditing(saving: Bool) {
        guard isDrafting else { return }
        isDrafting = false
        if saving { store.rename(task.id, to: draft) }
        if isEditing { store.editingID = nil }
    }

    private var waitingLabel: some View {
        HStack(spacing: 5) {
            if catcher.isBlocked {
                Text("Allow Daylist to paste from other apps in System Settings, under Privacy & Security.")
            } else {
                ProgressView().controlSize(.mini)
                Text(catcher.sawOtherText ? "That wasn’t a link. Copy a link to add it." : "Copy a link to add it here")
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func linkButton(_ link: URL) -> some View {
        Button { NSWorkspace.shared.open(link) } label: {
            Label(LinkParser.label(for: link), systemImage: "link")
                .font(.caption).lineLimit(1).truncationMode(.middle)
        }
        .buttonStyle(.link)
        .help(link.absoluteString)
        .accessibilityHint("Opens the link")
    }

    private func iconButton(_ symbol: String, _ label: String, tint: Color, isVisible: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(tint).frame(width: 18, height: 18).contentShape(Rectangle())
        }
        .buttonStyle(.plain).opacity(isVisible ? 1 : 0).help(label).accessibilityLabel(label)
    }

    @ViewBuilder private var menu: some View {
        Button("Edit") { store.editingID = task.id }
        Button(task.isStarred ? "Remove Star" : "Mark as Important") { store.toggleStar(task.id) }
        Divider()
        if let link = task.link {
            Button("Open Link") { NSWorkspace.shared.open(link) }
            Button("Replace Link") { catcher.toggle(for: task.id) }
            Button("Remove Link") { store.setLink(nil, for: task.id) }
        } else {
            Button("Add Link") { catcher.toggle(for: task.id) }
        }
        Divider()
        Menu("Move to") {
            ForEach(moveTargets) { day in
                Button(day == store.currentDay && day == store.today ? "Today"
                       : day.date().formatted(.dateTime.weekday(.wide).day().month())) {
                    store.move(task.id, to: day)
                }
            }
        }
        Divider()
        Button("Delete", role: .destructive) { store.delete(task.id) }
    }

    /// The next seven days that have a list, from today on.
    private var moveTargets: [Day] {
        var days = [store.currentDay]
        while days.count < 7 { days.append(store.schedule.next(after: days[days.count - 1])) }
        return days.filter { $0 != task.day }
    }
}
