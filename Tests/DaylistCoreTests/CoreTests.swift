import XCTest
@testable import DaylistCore

private let tuesday = Day(year: 2026, month: 12, day: 22)

private func calendar(firstWeekday: Int = 2, zone: String = "Europe/London") -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: zone)!
    c.firstWeekday = firstWeekday
    return c
}

final class DayTests: XCTestCase {
    func testTextForm() {
        XCTAssertEqual(tuesday.description, "2026-12-22")
        XCTAssertEqual(Day("2026-12-22"), tuesday)
        XCTAssertNil(Day("2026-13-01"))
        XCTAssertNil(Day("hello"))
    }

    func testAddingCrossesYearAndClockChange() {
        XCTAssertEqual(Day(year: 2026, month: 12, day: 31).adding(1), Day(year: 2027, month: 1, day: 1))
        let c = calendar()
        XCTAssertEqual(Day(year: 2026, month: 3, day: 28).adding(1, calendar: c), Day(year: 2026, month: 3, day: 29))
        XCTAssertEqual(Day(year: 2026, month: 3, day: 29).adding(1, calendar: c), Day(year: 2026, month: 3, day: 30))
    }

    func testWeekdaysOnly() {
        let s = DaySchedule(weekdays: DaySchedule.weekdaysOnly, calendar: calendar())
        let friday = Day(year: 2026, month: 12, day: 25), monday = Day(year: 2026, month: 12, day: 28)
        XCTAssertEqual(s.next(after: friday), monday)
        XCTAssertEqual(s.previous(before: monday), friday)
        XCTAssertEqual(s.firstIncluded(onOrAfter: friday.adding(1)), monday)
        XCTAssertEqual(s.week(containing: tuesday).map(\.day), [21, 22, 23, 24, 25])
    }

    func testWeekStart() {
        let sundayFirst = DaySchedule(weekdays: DaySchedule.everyDay, calendar: calendar(firstWeekday: 1))
        XCTAssertEqual(sundayFirst.week(containing: tuesday).map(\.day), [20, 21, 22, 23, 24, 25, 26])
        let mondayFirst = DaySchedule(weekdays: DaySchedule.everyDay, calendar: calendar())
        XCTAssertEqual(mondayFirst.week(containing: Day(year: 2026, month: 12, day: 27)).map(\.day),
                       [21, 22, 23, 24, 25, 26, 27])
    }

    func testEmptyScheduleFallsBackToEveryDay() {
        XCTAssertEqual(DaySchedule(weekdays: []).weekdays, DaySchedule.everyDay)
    }
}

final class TaskBookTests: XCTestCase {
    private func book(_ titles: String..., starred: Set<String> = []) -> TaskBook {
        TaskBook(tasks: titles.map { TaskItem(title: $0, day: tuesday, isStarred: starred.contains($0)) })
    }
    private func titles(_ b: TaskBook, _ day: Day = tuesday) -> [String] { b.tasks(on: day).map(\.title) }
    private func id(_ b: TaskBook, _ title: String) -> UUID { b.tasks.first { $0.title == title }!.id }

    func testEachDayHasItsOwnList() {
        var b = TaskBook()
        b.add("today", on: tuesday)
        b.add("tomorrow", on: tuesday.adding(1))
        XCTAssertEqual(titles(b), ["today"])
        XCTAssertEqual(titles(b, tuesday.adding(1)), ["tomorrow"])
    }

    func testBlankTitles() {
        var b = TaskBook()
        XCTAssertNil(b.add("  \n ", on: tuesday))
        b.add(" keep\nme ", on: tuesday)
        XCTAssertEqual(titles(b), ["keep me"])
        b.rename(b.tasks[0].id, to: "   ")
        XCTAssertEqual(titles(b), ["keep me"])
    }

    func testStarLiftsAndUnstarReturns() {
        var b = book("a", "b", "c")
        b.toggleStar(id(b, "c"))
        XCTAssertEqual(titles(b), ["c", "a", "b"])
        b.toggleStar(id(b, "c"))
        XCTAssertEqual(titles(b), ["a", "b", "c"])
    }

    func testReorderStaysInsideGroup() {
        var b = book("a", "S1", "b", "S2", "c", starred: ["S1", "S2"])
        XCTAssertEqual(titles(b), ["S1", "S2", "a", "b", "c"])
        b.reorder(id(b, "c"), to: 0)
        XCTAssertEqual(titles(b), ["S1", "S2", "c", "a", "b"])
        b.reorder(id(b, "S1"), to: 4)
        XCTAssertEqual(titles(b), ["S2", "S1", "c", "a", "b"])
        b.reorder(id(b, "a"), to: 4)
        XCTAssertEqual(titles(b), ["S2", "S1", "c", "b", "a"])
    }

    func testReorderLeavesOtherDaysAlone() {
        var b = TaskBook()
        for t in ["a", "b"] { b.add(t, on: tuesday); b.add(t.uppercased(), on: tuesday.adding(1)) }
        b.reorder(id(b, "b"), to: 0)
        XCTAssertEqual(titles(b), ["b", "a"])
        XCTAssertEqual(titles(b, tuesday.adding(1)), ["A", "B"])
    }

    func testCarryUnfinished() {
        var b = TaskBook(tasks: [
            TaskItem(title: "yesterday", day: tuesday.adding(-1)),
            TaskItem(title: "older", day: tuesday.adding(-3)),
            TaskItem(title: "done", day: tuesday.adding(-1), isDone: true),
            TaskItem(title: "today", day: tuesday),
            TaskItem(title: "future", day: tuesday.adding(1)),
        ])
        b.carryUnfinished(to: tuesday, before: tuesday)
        XCTAssertEqual(titles(b), ["today", "older", "yesterday"])
        XCTAssertEqual(titles(b, tuesday.adding(-1)), ["done"])
        XCTAssertEqual(titles(b, tuesday.adding(1)), ["future"])
        let once = b
        b.carryUnfinished(to: tuesday, before: tuesday)
        XCTAssertEqual(b, once)
    }

    func testSummaryCountsOnlyUnfinishedTasksThatDay() {
        var b = book("a", "S", starred: ["S"])
        let later = b.add("later", on: tuesday.adding(1))!
        b.toggleStar(later.id)
        XCTAssertEqual(b.summary(on: tuesday), DaySummary(openCount: 2, hasImportant: true))
        b.toggleDone(id(b, "S"))
        XCTAssertEqual(b.summary(on: tuesday), DaySummary(openCount: 1, hasImportant: false))
        b.toggleDone(id(b, "a"))
        XCTAssertEqual(b.summary(on: tuesday), DaySummary())
        XCTAssertEqual(b.summary(on: tuesday.adding(1)), DaySummary(openCount: 1, hasImportant: true))
    }

    func testOpenCountSkipsDone() {
        var b = book("a", "b")
        b.toggleDone(id(b, "a"))
        XCTAssertEqual(b.openCount(on: tuesday), 1)
    }
}

final class DragTests: XCTestCase {
    let heights = [30.0, 50, 30, 30]

    func testTarget() {
        func t(_ from: Int, _ by: Double, _ allowed: ClosedRange<Int> = 0...3) -> Int {
            DragReorder.target(from: from, translation: by, heights: heights, allowed: allowed)
        }
        XCTAssertEqual(t(0, 24), 0)
        XCTAssertEqual(t(0, 26), 1)
        XCTAssertEqual(t(0, 66), 2)
        XCTAssertEqual(t(0, 999), 3)
        XCTAssertEqual(t(3, -16), 2)
        XCTAssertEqual(t(3, -999), 0)
        XCTAssertEqual(t(3, -999, 2...3), 2)
        XCTAssertEqual(t(0, 999, 0...1), 1)
    }

    func testShift() {
        XCTAssertEqual((0..<4).map { DragReorder.shift(for: $0, from: 0, target: 2, draggedHeight: 30) }, [0, -30, -30, 0])
        XCTAssertEqual((0..<4).map { DragReorder.shift(for: $0, from: 3, target: 1, draggedHeight: 30) }, [0, 30, 30, 0])
    }
}

final class LinkTests: XCTestCase {
    func testAccepts() {
        XCTAssertEqual(LinkParser.link(from: " https://example.com/a?b=c#d \n")?.absoluteString, "https://example.com/a?b=c#d")
        XCTAssertEqual(LinkParser.link(from: "www.example.com/x")?.absoluteString, "https://www.example.com/x")
        XCTAssertNotNil(LinkParser.link(from: "slack://channel?id=1"))
        XCTAssertNotNil(LinkParser.link(from: "mailto:a@example.com"))
        XCTAssertNotNil(LinkParser.link(from: "http://localhost:3000/x"))
    }

    func testRejects() {
        for text in ["", "hello", "notes.md", "see https://example.com now", "https://", "file:///etc/hosts",
                     "javascript:alert(1)", "javascript://x", "https://a.com\nhttps://b.com", "1a://b"] {
            XCTAssertNil(LinkParser.link(from: text), text)
        }
    }

    func testLabel() {
        XCTAssertEqual(LinkParser.label(for: URL(string: "https://www.example.com/")!), "example.com")
        XCTAssertEqual(LinkParser.label(for: URL(string: "https://github.com/apple/swift?x=1")!), "github.com/apple/swift")
        XCTAssertEqual(LinkParser.label(for: URL(string: "mailto:a@example.com")!), "a@example.com")
    }
}

final class TaskFileTests: XCTestCase {
    private var folder: URL!
    override func setUp() { folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    func testRoundTrip() throws {
        let file = TaskFile(url: folder.appendingPathComponent("tasks.json"))
        XCTAssertEqual(try file.load().book, TaskBook())
        let book = TaskBook(tasks: [TaskItem(title: "a", day: tuesday, isStarred: true, link: URL(string: "https://example.com"))])
        try file.save(book)
        XCTAssertEqual(try file.load().book, book)
    }

    func testUnreadableFileIsKept() throws {
        let file = TaskFile(url: folder.appendingPathComponent("tasks.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: file.url)
        let result = try file.load()
        XCTAssertEqual(result.book, TaskBook())
        XCTAssertEqual(try String(contentsOf: XCTUnwrap(result.setAside), encoding: .utf8), "not json")
    }
}
