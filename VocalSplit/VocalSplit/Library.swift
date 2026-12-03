import Foundation

struct StemFile: Identifiable, Hashable {
    let url: URL
    let kind: StemKind?
    var id: URL { url }

    var title: String { kind?.title ?? url.deletingPathExtension().lastPathComponent }

    var size: Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }
}

struct SplitSession: Identifiable, Hashable {
    let folder: URL
    let name: String
    let date: Date
    let stems: [StemFile]
    var id: URL { folder }
}

enum Library {
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var workDirectory: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("work", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func safeName(_ raw: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = raw.components(separatedBy: bad).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let short = String(cleaned.prefix(60))
        return short.isEmpty ? "صدا" : short
    }

    static func newSessionFolder(base: String) throws -> URL {
        let fm = FileManager.default
        var name = safeName(base)
        var url = documents.appendingPathComponent(name, isDirectory: true)
        var n = 2
        while fm.fileExists(atPath: url.path) {
            name = "\(safeName(base)) (\(Persian.number(n)))"
            url = documents.appendingPathComponent(name, isDirectory: true)
            n += 1
        }
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func stemURL(in folder: URL, base: String, kind: StemKind) -> URL {
        folder.appendingPathComponent("\(safeName(base)) - \(kind.fileTag).wav")
    }

    static func load(folder: URL) -> SplitSession? {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey]) else { return nil }
        let order = StemKind.allCases
        let stems = files
            .filter { ["wav", "m4a", "caf"].contains($0.pathExtension.lowercased()) }
            .map { StemFile(url: $0, kind: StemKind.from(fileName: $0.lastPathComponent)) }
            .sorted { (order.firstIndex(of: $0.kind ?? .other) ?? 9) < (order.firstIndex(of: $1.kind ?? .other) ?? 9) }
        guard !stems.isEmpty else { return nil }
        let date = (try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date.distantPast
        return SplitSession(folder: folder, name: folder.lastPathComponent, date: date, stems: stems)
    }

    static func sessions() -> [SplitSession] {
        let fm = FileManager.default
        guard let folders = try? fm.contentsOfDirectory(
            at: documents,
            includingPropertiesForKeys: [.isDirectoryKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        return folders
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true && $0.lastPathComponent != "Inbox" }
            .compactMap(load(folder:))
            .sorted { $0.date > $1.date }
    }

    static func delete(_ session: SplitSession) {
        try? FileManager.default.removeItem(at: session.folder)
    }

    static func clearWork() {
        try? FileManager.default.removeItem(at: workDirectory)
    }
}
