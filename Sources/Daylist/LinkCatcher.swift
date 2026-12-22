import AppKit
import DaylistCore

/// Waits for the next link the user copies and attaches it to one task.
/// The clipboard is only watched between pressing Add Link and getting a link.
@MainActor
final class LinkCatcher: ObservableObject {
    @Published private(set) var waitingID: UUID?
    /// True once something that isn't a link was copied while waiting.
    @Published private(set) var sawOtherText = false
    @Published private(set) var isBlocked = false

    private let store: TaskStore
    private let pasteboard = NSPasteboard.general
    private var changeCount = 0
    private var deadline = Date.distantPast
    private var timer: Timer?

    init(store: TaskStore) { self.store = store }

    func toggle(for id: UUID) {
        if waitingID == id { cancel() } else { start(for: id) }
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        waitingID = nil
        sawOtherText = false
        isBlocked = false
    }

    private func start(for id: UUID) {
        cancel()
        waitingID = id
        changeCount = pasteboard.changeCount
        deadline = Date().addingTimeInterval(180)
        let timer = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func check() {
        guard let id = waitingID else { return }
        guard Date() < deadline, store.book[id] != nil else { return cancel() }
        guard pasteboard.changeCount != changeCount else { return }
        changeCount = pasteboard.changeCount

        if #available(macOS 15.4, *), pasteboard.accessBehavior == .alwaysDeny {
            isBlocked = true
            return
        }
        // Password managers mark what they copy as concealed. Never read it.
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        if pasteboard.types?.contains(concealed) == true { return }

        // Some apps copy a link's title as the text and the address as a URL, so look at both.
        let texts = [pasteboard.string(forType: .URL), pasteboard.string(forType: .string)].compactMap { $0 }
        if let link = texts.lazy.compactMap(LinkParser.link(from:)).first {
            store.setLink(link, for: id)
            cancel()
        } else {
            sawOtherText = true
        }
    }
}
