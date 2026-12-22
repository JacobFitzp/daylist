import AppKit
import DaylistCore

/// How the menu bar item looks: a tick when today is clear, a list when tasks are left,
/// and an orange star beside the list when one of them is important.
struct StatusIcon {
    var summary: DaySummary
    var isWaitingForLink: Bool
    var showsCount: Bool

    private var symbol: String {
        if isWaitingForLink { return "link" }
        return summary.openCount == 0 ? "checkmark.circle" : "checklist"
    }

    private var label: String {
        if isWaitingForLink { return "Daylist, waiting for a link" }
        switch summary.openCount {
        case 0: return "Daylist, nothing left today"
        case 1: return summary.hasImportant ? "Daylist, 1 important task left today" : "Daylist, 1 task left today"
        default: return "Daylist, \(summary.openCount) tasks left today" + (summary.hasImportant ? ", some important" : "")
        }
    }

    @MainActor
    func apply(to button: NSStatusBarButton) {
        // Symbols are template images, so macOS keeps them readable on any menu bar.
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.attributedTitle = title
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    /// The parts after the icon. The star is the only colour.
    private var title: NSAttributedString {
        let title = NSMutableAttributedString()
        if summary.hasImportant, let star = Self.star {
            let attachment = NSTextAttachment()
            attachment.image = star
            title.append(NSAttributedString(string: " "))
            title.append(NSAttributedString(attachment: attachment))
        }
        if showsCount, summary.openCount > 0 {
            title.append(NSAttributedString(string: " \(summary.openCount)"))
        }
        title.addAttribute(.font, value: NSFont.menuBarFont(ofSize: 0), range: NSRange(location: 0, length: title.length))
        return title
    }

    private static let star: NSImage? = {
        let style = NSImage.SymbolConfiguration(pointSize: 10, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.systemOrange]))
        return NSImage(systemSymbolName: "star.fill", accessibilityDescription: nil)?.withSymbolConfiguration(style)
    }()
}
