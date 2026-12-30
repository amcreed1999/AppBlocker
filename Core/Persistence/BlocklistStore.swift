import Foundation

/// Local JSON persistence for the single per-device blocklist.
public protocol BlocklistStoring: Sendable {
    func load() throws -> Blocklist
    func save(_ blocklist: Blocklist) throws
}

public struct FileBlocklistStore: BlocklistStoring, @unchecked Sendable {
    public let fileURL: URL
    // Encoder/decoder are not Sendable; this store is used as an existential
    // `any BlocklistStoring` and only touched from the main-actor view model.
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder
        self.decoder = JSONDecoder()
    }

    public static func defaultStore(appSupportSubdirectory: String = "AppBlocker") throws -> FileBlocklistStore {
        let fm = FileManager.default
        let base = try fm.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent(appSupportSubdirectory, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return FileBlocklistStore(fileURL: dir.appendingPathComponent("blocklist.json"))
    }

    public func load() throws -> Blocklist {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return Blocklist()
        }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(Blocklist.self, from: data)
    }

    public func save(_ blocklist: Blocklist) throws {
        let data = try encoder.encode(blocklist)
        try data.write(to: fileURL, options: [.atomic])
    }
}

/// Single-threaded in-memory store for previews and unit tests.
public final class InMemoryBlocklistStore: BlocklistStoring, @unchecked Sendable {
    private var value: Blocklist

    public init(_ value: Blocklist = Blocklist()) {
        self.value = value
    }

    public func load() throws -> Blocklist {
        value
    }

    public func save(_ blocklist: Blocklist) throws {
        value = blocklist
    }
}
