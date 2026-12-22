import DaylistCore
import SwiftUI

/// The popover: a week to pick a day from, and that day's list.
struct DayView: View {
    static let size = CGSize(width: 340, height: 460)

    @EnvironmentObject private var store: TaskStore
    @EnvironmentObject private var preferences: Preferences
    @EnvironmentObject private var catcher: LinkCatcher
    let openSettings: () -> Void

    @State private var newTitle = ""
    @FocusState private var isAdding: Bool

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 14).padding(.top, 12)
            WeekStrip().padding(.horizontal, 10).padding(.vertical, 8)
            Divider()
            if let message = store.errorMessage { errorBanner(message) }
            TaskList(tasks: store.visibleTasks, finishedCount: finishedCount)
            Divider()
            addField
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(shortcuts)
        .onAppear { isAdding = true }
    }

    private var finishedCount: Int {
        store.book.tasks(on: store.selectedDay).filter(\.isDone).count
    }

    private var header: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.title2.weight(.bold))
                Text(store.selectedDay.date(), format: .dateTime.day().month(.wide).year())
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if store.selectedDay != store.currentDay {
                Button("Today") { store.goToToday() }.controlSize(.small)
            }
            Menu {
                Button("Settings…", action: openSettings).keyboardShortcut(",")
                Divider()
                Button("Quit Daylist") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("More")
        }
    }

    private var title: String {
        switch store.selectedDay {
        case store.today: "Today"
        case store.today.adding(1): "Tomorrow"
        case store.today.adding(-1): "Yesterday"
        default: store.selectedDay.date().formatted(.dateTime.weekday(.wide))
        }
    }

    private var addField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle.fill").foregroundStyle(.tint).font(.title3)
            TextField("New Task", text: $newTitle)
                .textFieldStyle(.plain)
                .focused($isAdding)
                .onSubmit {
                    store.add(newTitle)
                    newTitle = ""
                    isAdding = true
                }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .contentShape(Rectangle())
        .onTapGesture { isAdding = true }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
            Text(message).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button { store.errorMessage = nil } label: { Image(systemName: "xmark") }
                .buttonStyle(.plain).accessibilityLabel("Dismiss")
        }
        .padding(10)
        .background(.quaternary)
    }

    private var shortcuts: some View {
        Group {
            Button("Previous Day") { store.goToPreviousDay() }.keyboardShortcut("[")
            Button("Next Day") { store.goToNextDay() }.keyboardShortcut("]")
            Button("Today") { store.goToToday() }.keyboardShortcut("t")
            Button("New Task") { isAdding = true }.keyboardShortcut("n")
        }
        .opacity(0).accessibilityHidden(true)
    }
}

struct WeekStrip: View {
    @EnvironmentObject private var store: TaskStore

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", "Previous Week", -1)
            ForEach(store.schedule.week(containing: store.selectedDay)) { day in
                DayCell(day: day, isSelected: day == store.selectedDay, isToday: day == store.today,
                        openCount: store.book.openCount(on: day)) { store.selectedDay = day }
            }
            arrow("chevron.right", "Next Week", 1)
        }
    }

    private func arrow(_ symbol: String, _ label: String, _ weeks: Int) -> some View {
        Button { store.shiftWeek(by: weeks) } label: {
            Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .frame(width: 18, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}

private struct DayCell: View {
    let day: Day
    let isSelected: Bool
    let isToday: Bool
    let openCount: Int
    let select: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            VStack(spacing: 3) {
                Text(day.date(), format: .dateTime.weekday(.abbreviated))
                    .font(.caption2).foregroundStyle(.secondary)
                Text("\(day.day)")
                    .font(.callout.weight(isToday || isSelected ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .frame(width: 26, height: 26)
                    .background {
                        if isSelected { Circle().fill(.tint) } else if isHovered { Circle().fill(.quaternary) }
                    }
                Circle().fill(.secondary).frame(width: 4, height: 4).opacity(openCount > 0 ? 1 : 0)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(day.date(), format: .dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(openCount == 1 ? "1 task to do" : "\(openCount) tasks to do")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
