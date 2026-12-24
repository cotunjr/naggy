@preconcurrency import AlarmKit
import ActivityKit
import Foundation
import Observation
import SwiftUI

struct SeriesMetadata: AlarmMetadata {}

/// Owns the saved series and keeps the system's alarms matching them.
@MainActor @Observable
final class AlarmStore {
    static let shared = AlarmStore()

    private(set) var series: [AlarmSeries] = []
    var errorMessage: String?
    var permissionDenied = false

    @ObservationIgnored private var queue: Task<Void, Never>?
    private let manager = AlarmManager.shared
    private let defaults = UserDefaults.standard
    private static let key = "series"
    private static let comebackDelay: TimeInterval = 30

    private init() {
        guard let data = defaults.data(forKey: Self.key) else { return }
        do {
            series = try JSONDecoder().decode([AlarmSeries].self, from: data)
        } catch {
            errorMessage = String(localized: "Saved series couldn't be read: \(error.localizedDescription)")
        }
    }

    // MARK: Operations

    func save(_ edited: AlarmSeries) async {
        await serialized { [self] in
            if let old = series.first(where: { $0.id == edited.id }) {
                // Titles are baked into scheduled alarms, so an edit replaces all of them.
                setEnabled(false, id: old.id)
                await syncReportingErrors(old.id)
            } else {
                series.append(edited)
            }
            guard let index = index(of: edited.id) else { return }
            let registrations = series[index].registrations
            series[index] = edited
            series[index].registrations = registrations
            series[index].isEnabled = false
            persist()
            await enable(edited.id)
        }
    }

    func setEnabled(_ enabled: Bool, for id: UUID) async {
        await serialized { [self] in
            if enabled {
                await enable(id)
            } else {
                setEnabled(false, id: id)
                await syncReportingErrors(id)
            }
        }
    }

    func delete(_ id: UUID) async {
        await serialized { [self] in
            setEnabled(false, id: id)
            guard await syncReportingErrors(id) else { return }
            series.removeAll { $0.id == id }
            persist()
        }
    }

    /// Silences whatever is ringing and the rest of the current run; later days stay scheduled.
    func finishRun(_ id: UUID) async {
        await serialized { [self] in
            guard let index = index(of: id) else { return }
            let now = Date.now
            stopRinging(series[index])
            series[index].comebackAt = nil
            if series[index].weekdays.isEmpty {
                series[index].isEnabled = false
            } else if let day = series[index].activeRunDay(at: now, calendar: .current) {
                series[index].skippedDay = day
                series[index].skipAfter = now
            }
            persist()
            await syncReportingErrors(id)
        }
    }

    /// Runs after the system stopped an alarm, whether from the screen or with a hardware button.
    func alarmStopped(in id: UUID) async {
        await serialized { [self] in
            if let index = index(of: id) {
                // Unanswered earlier alarms of the run would become audible again.
                stopRinging(series[index])
                if series[index].insists == true, series[index].hidesWakeButton != true {
                    series[index].comebackAt = .now.addingTimeInterval(Self.comebackDelay)
                    persist()
                }
            }
            await syncAll()
        }
    }

    private func stopRinging(_ series: AlarmSeries) {
        for alarm in (try? manager.alarms) ?? [] where alarm.state == .alerting && series.registrations[alarm.id] != nil {
            try? manager.stop(id: alarm.id)
        }
    }

    func refresh() async {
        await serialized { [self] in await syncAll() }
    }

    // MARK: Internals

    /// Runs operations one at a time: two interleaved syncs would schedule the same alarm twice.
    private func serialized(_ operation: @escaping @MainActor () async -> Void) async {
        let previous = queue
        let task = Task {
            await previous?.value
            await operation()
        }
        queue = task
        await task.value
    }

    private func enable(_ id: UUID) async {
        do {
            guard try await manager.requestAuthorization() == .authorized else {
                permissionDenied = true
                return
            }
            guard let index = index(of: id) else { return }
            series[index].anchorDay = series[index].weekdays.isEmpty
                ? series[index].nextRunDay(after: .now, calendar: .current) : nil
            series[index].comebackAt = nil
            series[index].skippedDay = nil
            series[index].skipAfter = nil
            setEnabled(true, id: id)
            try await sync(id)
        } catch {
            // Never leave a half-scheduled series looking enabled.
            setEnabled(false, id: id)
            await syncReportingErrors(id)
            errorMessage = describe(error)
        }
    }

    private func syncAll() async {
        for id in series.map(\.id) { await syncReportingErrors(id) }
        // Alarms scheduled right before a crash may belong to no series.
        let known = Set(series.flatMap(\.registrations.keys))
        for alarm in (try? manager.alarms) ?? [] where !known.contains(alarm.id) {
            try? manager.cancel(id: alarm.id)
        }
    }

    @discardableResult
    private func syncReportingErrors(_ id: UUID) async -> Bool {
        do {
            try await sync(id)
            return true
        } catch {
            errorMessage = describe(error)
            return false
        }
    }

    /// Cancels alarms the series no longer needs and schedules the missing ones, leaving the rest untouched.
    private func sync(_ id: UUID) async throws {
        guard let index = index(of: id) else { return }
        let states = Dictionary(uniqueKeysWithValues: try manager.alarms.map { ($0.id, $0.state) })
        let now = Date.now
        let wanted = series[index].rules(at: now, calendar: .current)

        for (alarmID, rule) in series[index].registrations {
            if let state = states[alarmID] {
                let ringing = state == .alerting && series[index].isEnabled
                if wanted.contains(rule) || ringing { continue }
                try manager.cancel(id: alarmID)
            }
            series[index].registrations[alarmID] = nil
        }
        if series[index].isFinished(at: now, calendar: .current), series[index].registrations.isEmpty {
            series[index].isEnabled = false
        }
        persist()

        let present = Set(series[index].registrations.values)
        for rule in wanted where !present.contains(rule) {
            let alarmID = UUID()
            // Recorded first, so a crash mid-call cannot lose track of a scheduled alarm.
            series[index].registrations[alarmID] = rule
            persist()
            do {
                _ = try await manager.schedule(id: alarmID, configuration: configuration(for: series[index], rule: rule))
            } catch {
                series[index].registrations[alarmID] = nil
                persist()
                throw error
            }
        }
    }

    private func configuration(for series: AlarmSeries, rule: AlarmRule) -> AlarmManager.AlarmConfiguration<SeriesMetadata> {
        let title: LocalizedStringResource = series.label.isEmpty ? "Alarm" : "\(series.label)"
        let hasWakeButton = series.hidesWakeButton != true
        let alert = AlarmPresentation.Alert(
            title: title,
            secondaryButton: hasWakeButton
                ? AlarmButton(text: "I'm Up", textColor: .white, systemImageName: "sun.max.fill") : nil,
            secondaryButtonBehavior: hasWakeButton ? .custom : nil
        )
        return .alarm(
            schedule: rule.schedule,
            attributes: AlarmAttributes(presentation: AlarmPresentation(alert: alert), metadata: SeriesMetadata(), tintColor: .orange),
            stopIntent: AlarmStoppedIntent(seriesID: series.id),
            secondaryIntent: hasWakeButton ? FinishRunIntent(seriesID: series.id) : nil,
            sound: series.soundFile.map { .named($0) } ?? .default
        )
    }

    private func setEnabled(_ enabled: Bool, id: UUID) {
        guard let index = index(of: id) else { return }
        series[index].isEnabled = enabled
        persist()
    }

    private func index(of id: UUID) -> Int? { series.firstIndex { $0.id == id } }

    private func persist() {
        do {
            defaults.set(try JSONEncoder().encode(series), forKey: Self.key)
        } catch {
            errorMessage = describe(error)
        }
    }

    private func describe(_ error: Error) -> String {
        if case AlarmManager.AlarmError.maximumLimitReached = error {
            return String(localized: "iOS reached its alarm limit. Use a longer interval or turn off another series.")
        }
        return String(localized: "The alarms couldn't be updated: \(error.localizedDescription)")
    }
}

private extension AlarmRule {
    var schedule: Alarm.Schedule {
        switch self {
        case .fixed(let date):
            return .fixed(date)
        case .weekly(let hour, let minute, let weekdays):
            let names: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
            return .relative(.init(
                time: .init(hour: hour, minute: minute),
                repeats: .weekly(weekdays.sorted().map { names[$0 - 1] })
            ))
        }
    }
}
