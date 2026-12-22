import Foundation

public struct TaskItem: Identifiable, Codable, Equatable {
    public var id: UUID
    public var title: String
    public var day: Day
    public var isDone: Bool
    public var isStarred: Bool
    public var link: URL?

    public init(id: UUID = UUID(), title: String, day: Day,
                isDone: Bool = false, isStarred: Bool = false, link: URL? = nil) {
        self.id = id
        self.title = title
        self.day = day
        self.isDone = isDone
        self.isStarred = isStarred
        self.link = link
    }
}

/// What is left to do on one day.
public struct DaySummary: Equatable {
    public var openCount = 0
    /// True when at least one unfinished task is starred.
    public var hasImportant = false

    public init(openCount: Int = 0, hasImportant: Bool = false) {
        self.openCount = openCount
        self.hasImportant = hasImportant
    }
}

/// Every task, in the user's own order. Starred tasks are lifted to the top only when a day
/// is read, so removing a star puts the task back where it was.
public struct TaskBook: Codable, Equatable {
    public private(set) var tasks: [TaskItem]

    public init(tasks: [TaskItem] = []) { self.tasks = tasks }

    public func tasks(on day: Day) -> [TaskItem] {
        let all = tasks.filter { $0.day == day }
        return all.filter(\.isStarred) + all.filter { !$0.isStarred }
    }

    public func openCount(on day: Day) -> Int {
        tasks.reduce(0) { $0 + ($1.day == day && !$1.isDone ? 1 : 0) }
    }

    public func summary(on day: Day) -> DaySummary {
        let open = tasks.filter { $0.day == day && !$0.isDone }
        return DaySummary(openCount: open.count, hasImportant: open.contains(where: \.isStarred))
    }

    public subscript(id: UUID) -> TaskItem? { tasks.first { $0.id == id } }

    /// Returns nil, and adds nothing, when the title is blank.
    @discardableResult
    public mutating func add(_ title: String, on day: Day) -> TaskItem? {
        guard let title = Self.clean(title) else { return nil }
        let task = TaskItem(title: title, day: day)
        tasks.append(task)
        return task
    }

    /// A blank title keeps the old one, so clearing a field by accident loses nothing.
    public mutating func rename(_ id: UUID, to title: String) {
        guard let title = Self.clean(title) else { return }
        update(id) { $0.title = title }
    }

    public mutating func toggleDone(_ id: UUID) { update(id) { $0.isDone.toggle() } }
    public mutating func toggleStar(_ id: UUID) { update(id) { $0.isStarred.toggle() } }
    public mutating func setLink(_ link: URL?, for id: UUID) { update(id) { $0.link = link } }
    public mutating func delete(_ id: UUID) { tasks.removeAll { $0.id == id } }

    /// Moves a task to the end of another day's list.
    public mutating func move(_ id: UUID, to day: Day) {
        guard let index = tasks.firstIndex(where: { $0.id == id }), tasks[index].day != day else { return }
        var task = tasks.remove(at: index)
        task.day = day
        tasks.append(task)
    }

    /// Moves a task to `position` in its day's list. The position is clamped so that starred
    /// tasks stay above the rest.
    public mutating func reorder(_ id: UUID, to position: Int) {
        guard let task = self[id] else { return }
        let visible = tasks(on: task.day)
        let range = Self.allowedPositions(for: id, in: visible)
        let target = min(max(position, range.lowerBound), range.upperBound) - range.lowerBound

        let slots = tasks.indices.filter { tasks[$0].day == task.day && tasks[$0].isStarred == task.isStarred }
        var group = slots.map { tasks[$0] }
        group.removeAll { $0.id == id }
        group.insert(task, at: target)
        for (slot, item) in zip(slots, group) { tasks[slot] = item }
    }

    /// The positions a task can take in its day's list: those of its own starred or unstarred group.
    public static func allowedPositions(for id: UUID, in visible: [TaskItem]) -> ClosedRange<Int> {
        guard let task = visible.first(where: { $0.id == id }) else { return 0...0 }
        let starred = visible.filter(\.isStarred).count
        return task.isStarred ? 0...(starred - 1) : starred...(visible.count - 1)
    }

    /// Moves unfinished tasks from earlier days to `day`, oldest first.
    public mutating func carryUnfinished(to day: Day, before today: Day) {
        let late = tasks.filter { !$0.isDone && $0.day < today && $0.day != day }
        for task in late.enumerated().sorted(by: { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }) {
            move(task.element.id, to: day)
        }
    }

    private mutating func update(_ id: UUID, _ change: (inout TaskItem) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        change(&tasks[index])
    }

    private static func clean(_ title: String) -> String? {
        let title = title.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }
}
