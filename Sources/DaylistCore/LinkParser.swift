import Foundation

public enum LinkParser {
    private static let blockedSchemes: Set<String> = ["file", "javascript", "data", "about", "blob"]

    /// Reads copied text as one link. Text that merely contains a link is not a link.
    public static func link(from text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 8192,
              text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }

        if let range = text.range(of: "://") {
            let scheme = text[..<range.lowerBound].lowercased()
            guard let first = scheme.unicodeScalars.first, ("a"..."z").contains(first),
                  scheme.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || ("0"..."9").contains($0) || "+-.".unicodeScalars.contains($0) }),
                  !blockedSchemes.contains(scheme), let url = URL(string: text) else { return nil }
            if scheme == "http" || scheme == "https" {
                guard let host = url.host, !host.isEmpty else { return nil }
            }
            return url
        }
        if text.lowercased().hasPrefix("mailto:"), text.contains("@") { return URL(string: text) }
        // Only "www." counts without a scheme: "notes.md" and "report.pdf" look like domains too.
        if text.lowercased().hasPrefix("www."), text.dropFirst(4).contains(".") {
            return URL(string: "https://" + text)
        }
        return nil
    }

    /// A short name for a link, such as "github.com/apple/swift".
    public static func label(for url: URL) -> String {
        guard var host = url.host, !host.isEmpty else {
            return url.absoluteString.replacingOccurrences(of: "mailto:", with: "")
        }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        let path = url.path == "/" ? "" : url.path
        return host + path
    }
}
