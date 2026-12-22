import Foundation

/// The one JSON file on this Mac that holds every task.
public struct TaskFile {
    private struct Contents: Codable {
        var version = 1
        var tasks: [TaskItem]
    }

    public let url: URL

    public init(url: URL) { self.url = url }

    /// An unreadable file is set aside, never overwritten. `setAside` says where it went.
    public func load() throws -> (book: TaskBook, setAside: URL?) {
        guard FileManager.default.fileExists(atPath: url.path) else { return (TaskBook(), nil) }
        let data = try Data(contentsOf: url)
        do {
            return (TaskBook(tasks: try JSONDecoder().decode(Contents.self, from: data).tasks), nil)
        } catch {
            let backup = url.deletingPathExtension()
                .appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try FileManager.default.moveItem(at: url, to: backup)
            return (TaskBook(), backup)
        }
    }

    public func save(_ book: TaskBook) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(Contents(tasks: book.tasks)).write(to: url, options: .atomic)
    }
}
