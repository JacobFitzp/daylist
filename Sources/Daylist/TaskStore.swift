import Combine
import DaylistCore
import Foundation

/// The tasks, the day on screen, and undo.
@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var book = TaskBook()
    @Published private(set) var today = Day(Date())
    @Published var selectedDay = Day(Date())
    @Published var editingID: UUID?
    @Published var errorMessage: String?

    let preferences: Preferences
    let undoManager = UndoManager()
    private let file: TaskFile
    private var canSave = true
    private var cancellables: Set<AnyCancellable> = []

    init(file: TaskFile, preferences: Preferences) {
        self.file = file
        self.preferences = preferences
        do {
            let loaded = try file.load()
            book = loaded.book
            if let setAside = loaded.setAside {
                errorMessage = "Your saved tasks couldn’t be read. The old file was kept as \(setAside.lastPathComponent)."
            }
        } catch {
            // Saving now could replace tasks that are still on disk.
            canSave = false
            errorMessage = "Your saved tasks couldn’t be opened, so changes won’t be saved. \(error.localizedDescription)"
        }
        // @Published fires before the value changes, so read it on the next turn.
        // Views read `schedule` through the store, so tell them even when the selected day stays the same.
        preferences.$weekdays.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send(); self?.refreshToday(); self?.keepSelectionVisible() }
            .store(in: &cancellables)
        preferences.$carriesUnfinished.dropFirst().receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshToday() }
            .store(in: &cancellables)
        refreshToday()
        goToToday()
    }

    static var defaultFile: TaskFile {
        let folder = URL.applicationSupportDirectory.appending(path: "Daylist", directoryHint: .isDirectory)
        return TaskFile(url: folder.appending(path: "tasks.json"))
    }

    // MARK: Days

    var schedule: DaySchedule { preferences.schedule }

    /// Today, or the next day with a list when today has none.
    var currentDay: Day { schedule.firstIncluded(onOrAfter: today) }

    /// What is left today. A day without a list has nothing to do.
    var todaySummary: DaySummary { schedule.includes(today) ? book.summary(on: today) : DaySummary() }

    func goToToday() { selectedDay = currentDay }
    func goToNextDay() { selectedDay = schedule.next(after: selectedDay) }
    func goToPreviousDay() { selectedDay = schedule.previous(before: selectedDay) }
    func shiftWeek(by weeks: Int) { selectedDay = selectedDay.adding(7 * weeks) }

    func refreshToday() {
        let now = Day(Date())
        if now != today {
            let wasOnCurrentDay = selectedDay == currentDay
            today = now
            if wasOnCurrentDay { goToToday() }
        }
        if preferences.carriesUnfinished {
            var updated = book
            updated.carryUnfinished(to: currentDay, before: today)
            if updated != book {
                book = updated
                save()
            }
        }
    }

    private func keepSelectionVisible() {
        if !schedule.includes(selectedDay) { selectedDay = schedule.firstIncluded(onOrAfter: selectedDay) }
    }

    // MARK: Tasks

    var visibleTasks: [TaskItem] {
        let all = book.tasks(on: selectedDay)
        return preferences.hidesDone ? all.filter { !$0.isDone } : all
    }

    func add(_ title: String) { change("Add Task") { $0.add(title, on: self.selectedDay) } }
    func rename(_ id: UUID, to title: String) { change("Edit Task") { $0.rename(id, to: title) } }
    func toggleDone(_ id: UUID) { change("Complete Task") { $0.toggleDone(id) } }
    func toggleStar(_ id: UUID) { change("Mark as Important") { $0.toggleStar(id) } }
    func setLink(_ link: URL?, for id: UUID) { change(link == nil ? "Remove Link" : "Add Link") { $0.setLink(link, for: id) } }
    func delete(_ id: UUID) { change("Delete Task") { $0.delete(id) } }
    func move(_ id: UUID, to day: Day) { change("Move Task") { $0.move(id, to: day) } }

    /// `position` counts only the tasks on screen; hidden finished tasks keep their relative place.
    func reorder(_ id: UUID, toVisible position: Int) {
        let visible = visibleTasks
        guard visible.indices.contains(position), visible[position].id != id,
              let full = book.tasks(on: selectedDay).firstIndex(where: { $0.id == visible[position].id }) else { return }
        change("Reorder Tasks") { $0.reorder(id, to: full) }
    }

    /// Moves a task one place up or down among the tasks on screen.
    func nudge(_ id: UUID, by offset: Int) {
        let visible = visibleTasks
        guard let index = visible.firstIndex(where: { $0.id == id }) else { return }
        guard TaskBook.allowedPositions(for: id, in: visible).contains(index + offset) else { return }
        reorder(id, toVisible: index + offset)
    }

    private func change(_ name: String, _ edit: (inout TaskBook) -> Void) {
        var updated = book
        edit(&updated)
        apply(updated, name: name)
    }

    private func apply(_ updated: TaskBook, name: String) {
        guard updated != book else { return }
        let previous = book
        undoManager.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated { store.apply(previous, name: name) }
        }
        undoManager.setActionName(name)
        book = updated
        save()
    }

    private func save() {
        guard canSave else { return }
        do {
            try file.save(book)
        } catch {
            errorMessage = "Your last change couldn’t be saved. \(error.localizedDescription)"
        }
    }
}
