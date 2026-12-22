import AppKit
import Combine
import DaylistCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences()
    private lazy var store = TaskStore(file: TaskStore.defaultFile, preferences: preferences)
    private lazy var catcher = LinkCatcher(store: store)

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var settingsWindow: NSWindow?
    private var outsideClicks: Any?
    private var closedAt = Date.distantPast
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "Daylist"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        statusItem.button?.imagePosition = .imageLeading

        // The app closes the popover itself, so that it can stay open while the user copies a link.
        popover.behavior = .applicationDefined
        popover.contentViewController = NSHostingController(
            rootView: DayView(openSettings: { [weak self] in self?.showSettings() })
                .environmentObject(store)
                .environmentObject(preferences)
                .environmentObject(catcher))
        popover.contentSize = NSSize(width: DayView.size.width, height: DayView.size.height)

        store.objectWillChange.merge(with: preferences.objectWillChange, catcher.objectWillChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &cancellables)
        updateStatusItem()

        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.store.refreshToday() }
                .store(in: &cancellables)
        }
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.store.refreshToday() }
            .store(in: &cancellables)

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.handleKey(event) ?? false } ? nil : event
        }
    }

    func applicationDidResignActive(_ notification: Notification) {
        if catcher.waitingID == nil { closePopover() }
    }

    /// Opening the app again from Finder or Spotlight shows the list.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showPopover()
        return false
    }

    // MARK: Menu bar item

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let waiting = catcher.waitingID != nil
        button.image = NSImage(systemSymbolName: waiting ? "link" : "checklist",
                               accessibilityDescription: waiting ? "Daylist, waiting for a link" : "Daylist")
        let open = store.book.openCount(on: store.currentDay)
        button.title = preferences.showsCount && open > 0 ? " \(open)" : ""
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true {
            closePopover()
            showStatusMenu()
        } else if popover.isShown {
            closePopover()
        } else if Date().timeIntervalSince(closedAt) > 0.25 {
            // The outside-click monitor may have just closed it for this same click.
            showPopover()
        }
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Daylist", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    // MARK: Popover

    private func showPopover() {
        guard let button = statusItem.button, !popover.isShown else { return }
        store.refreshToday()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.catcher.waitingID == nil else { return }
                self.closePopover()
            }
        }
    }

    private func closePopover() {
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        guard popover.isShown else { return }
        // Ends any edit in progress, which saves it.
        popover.contentViewController?.view.window?.makeFirstResponder(nil)
        popover.performClose(nil)
        closedAt = Date()
    }

    /// Returns true when the key was used.
    private func handleKey(_ event: NSEvent) -> Bool {
        guard popover.isShown, event.window === popover.contentViewController?.view.window else { return false }
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if event.keyCode == 53, flags.isEmpty { // Escape
            if catcher.waitingID != nil {
                catcher.cancel()
            } else if store.editingID != nil {
                return false // The text field reverts the edit.
            } else {
                closePopover()
            }
            return true
        }
        return false
    }

    // MARK: Settings

    @objc func showSettings() {
        closePopover()
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(
                rootView: SettingsView().environmentObject(preferences)))
            window.title = "Daylist Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Menus

    /// A menu bar app shows no menus, but these still supply the standard shortcuts.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        appMenu.addItem(withTitle: "Quit Daylist", action: #selector(NSApplication.terminate), keyEquivalent: "q")

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: #selector(undoChange), keyEquivalent: "z").target = self
        edit.addItem(withTitle: "Redo", action: #selector(redoChange), keyEquivalent: "Z").target = self
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")

        for menu in [appMenu, edit, window] {
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }

    /// Typing is undone first, then changes to tasks.
    private var activeUndoManager: UndoManager {
        if let text = NSApp.keyWindow?.firstResponder as? NSTextView,
           let manager = text.undoManager, manager.canUndo || manager.canRedo {
            return manager
        }
        return store.undoManager
    }

    @objc private func undoChange() {
        let manager = activeUndoManager
        (manager.canUndo ? manager : store.undoManager).undo()
    }

    @objc private func redoChange() {
        let manager = activeUndoManager
        (manager.canRedo ? manager : store.undoManager).redo()
    }
}
