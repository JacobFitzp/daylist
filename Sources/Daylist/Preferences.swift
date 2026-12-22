import DaylistCore
import Foundation

@MainActor
final class Preferences: ObservableObject {
    private let defaults: UserDefaults

    /// 1 is Sunday and 7 is Saturday.
    @Published var weekdays: Set<Int> { didSet { defaults.set(weekdays.sorted(), forKey: "weekdays") } }
    @Published var carriesUnfinished: Bool { didSet { defaults.set(carriesUnfinished, forKey: "carriesUnfinished") } }
    @Published var hidesDone: Bool { didSet { defaults.set(hidesDone, forKey: "hidesDone") } }
    @Published var showsCount: Bool { didSet { defaults.set(showsCount, forKey: "showsCount") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = Set(defaults.array(forKey: "weekdays") as? [Int] ?? [])
        weekdays = saved.isEmpty ? DaySchedule.everyDay : saved
        carriesUnfinished = defaults.bool(forKey: "carriesUnfinished")
        hidesDone = defaults.bool(forKey: "hidesDone")
        showsCount = defaults.bool(forKey: "showsCount")
    }

    var schedule: DaySchedule { DaySchedule(weekdays: weekdays) }
}
