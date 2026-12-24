import AppIntents
import Foundation

struct AlarmStoppedIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop alarm"
    static let isDiscoverable = false

    @Parameter(title: "Series") var seriesID: String

    init() {}
    init(seriesID: UUID) { self.seriesID = seriesID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: seriesID) { await AlarmStore.shared.alarmStopped(in: id) }
        return .result()
    }
}

struct FinishRunIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "I'm Up"
    static let isDiscoverable = false

    @Parameter(title: "Series") var seriesID: String

    init() {}
    init(seriesID: UUID) { self.seriesID = seriesID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: seriesID) { await AlarmStore.shared.finishRun(id) }
        return .result()
    }
}
