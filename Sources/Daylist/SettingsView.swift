import DaylistCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var preferences: Preferences
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var calendar: Calendar { .gregorianLocal }
    private var orderedWeekdays: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 6) {
                    ForEach(orderedWeekdays, id: \.self) { weekday in
                        Toggle(calendar.shortStandaloneWeekdaySymbols[weekday - 1], isOn: binding(for: weekday))
                            .toggleStyle(.button)
                            .frame(maxWidth: .infinity)
                            .disabled(preferences.weekdays == [weekday])
                            .accessibilityLabel(calendar.standaloneWeekdaySymbols[weekday - 1])
                    }
                }
                HStack {
                    Button("Every Day") { preferences.weekdays = DaySchedule.everyDay }
                    Button("Weekdays Only") { preferences.weekdays = DaySchedule.weekdaysOnly }
                }
            } header: {
                Text("Days")
            } footer: {
                Text("Tasks on a day you turn off are kept, and come back when you turn it on again.")
                    .foregroundStyle(.secondary)
            }
            Section("Tasks") {
                Toggle("Move unfinished tasks to today", isOn: $preferences.carriesUnfinished)
                Toggle("Hide finished tasks", isOn: $preferences.hidesDone)
            }
            Section("General") {
                Toggle("Show number of tasks in the menu bar", isOn: $preferences.showsCount)
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                if let loginError { Text(loginError).font(.callout).foregroundStyle(.secondary) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { opensAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func binding(for weekday: Int) -> Binding<Bool> {
        Binding(get: { preferences.weekdays.contains(weekday) }, set: { isOn in
            if isOn { preferences.weekdays.insert(weekday) }
            else if preferences.weekdays.count > 1 { preferences.weekdays.remove(weekday) }
        })
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "This couldn’t be changed. \(error.localizedDescription)"
        }
        let status = SMAppService.mainApp.status
        opensAtLogin = status == .enabled
        if status == .requiresApproval {
            loginError = "Allow Daylist in System Settings, under General, Login Items."
        }
    }
}
