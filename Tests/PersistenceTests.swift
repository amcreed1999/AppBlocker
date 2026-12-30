import Testing
import Foundation
@testable import AppBlockerCore

@Suite("Blocklist persistence")
struct PersistenceTests {
    @Test("Round-trips schedules and empty app list")
    func roundTrip() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppBlockerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = FileBlocklistStore(fileURL: dir.appendingPathComponent("blocklist.json"))
        var list = Blocklist(name: "Distractions")
        list.schedules = [
            ScheduleWindow(
                name: "Morning",
                weekdays: Weekday.weekdays,
                start: TimeOfDay(hour: 10, minute: 0),
                end: TimeOfDay(hour: 12, minute: 0)
            ),
        ]
        #expect(BlockedDomain.insert("https://www.Reddit.com/r/x", into: &list.websites))
        try store.save(list)

        let loaded = try store.load()
        #expect(loaded.name == "Distractions")
        #expect(loaded.schedules.count == 1)
        #expect(loaded.schedules[0].name == "Morning")
        #expect(loaded.appTokens.isEmpty)
        #expect(loaded.websites == ["reddit.com"])
    }

    @Test("Missing file returns a default empty blocklist")
    func missingFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).json")
        let store = FileBlocklistStore(fileURL: url)
        let loaded = try store.load()
        #expect(loaded.schedules.isEmpty)
        #expect(loaded.name == "Distractions")
    }
}
