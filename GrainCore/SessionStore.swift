import Foundation

final class SessionStore {
    enum StoreError: LocalizedError {
        case unreadableFileInPlace

        var errorDescription: String? {
            "The old data file can't be read or moved, so nothing is being saved."
        }
    }

    let url: URL
    private var canOverwrite = true

    init(url: URL) {
        self.url = url
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Grain/data.json")
    }

    func load(now: Date) -> (data: GrainData, notice: String?) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return (.empty(at: now), nil)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let contents = try? Data(contentsOf: url),
           let data = try? decoder.decode(GrainData.self, from: contents),
           data.version == GrainData.currentVersion {
            return (data, nil)
        }

        let backup = url.deletingLastPathComponent()
            .appending(path: "data-backup-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(4)).json")
        do {
            try FileManager.default.moveItem(at: url, to: backup)
            return (.empty(at: now), "Your data couldn't be read. It was kept as \(backup.lastPathComponent).")
        } catch {
            canOverwrite = false
            return (.empty(at: now), nil)
        }
    }

    func save(_ data: GrainData) throws {
        guard canOverwrite else { throw StoreError.unreadableFileInPlace }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(data).write(to: url, options: .atomic)
    }
}
