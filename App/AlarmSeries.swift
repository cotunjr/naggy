import Foundation

/// One system alarm that a series needs.
enum AlarmRule: Codable, Hashable, Sendable {
    case weekly(hour: Int, minute: Int, weekdays: Set<Int>)
    case fixed(Date)
}

/// A run of alarms from `startMinute` to `endMinute`. Weekdays use `Calendar` numbering (1 = Sunday)
/// and name the day the run starts on, even when it crosses midnight.
struct AlarmSeries: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var label = ""
    var startMinute = 7 * 60 + 20
    var endMinute = 7 * 60 + 55
    var interval = 2
    var weekdays: Set<Int> = []
    var isEnabled = true
    // Optional because series saved by earlier versions lack these keys.
    /// Sound file name; nil plays the system's default alarm sound.
    var soundFile: String?
    /// Removes the "I'm Up" button, so every alarm has to be stopped on its own.
    var hidesWakeButton: Bool?
    /// Rings again shortly after every stop until "I'm Up" is tapped.
    var insists: Bool?
    /// When the alarm brought back by `insists` rings.
    var comebackAt: Date?

    /// Start day of a non-repeating run.
    var anchorDay: Date?
    /// Run whose alarms after `skipAfter` are silenced.
    var skippedDay: Date?
    var skipAfter: Date?
    /// System alarm IDs and the rule each was scheduled with.
    var registrations: [UUID: AlarmRule] = [:]

    var offsets: [Int] {
        let span = (endMinute - startMinute + 1440) % 1440
        return Array(stride(from: 0, through: span, by: interval))
    }

    var minutes: [Int] { offsets.map { (startMinute + $0) % 1440 } }

    func date(of offset: Int, onRunStarting day: Date, calendar: Calendar) -> Date {
        let total = startMinute + offset
        let day = calendar.date(byAdding: .day, value: total / 1440, to: day)!
        return calendar.date(bySettingHour: total / 60 % 24, minute: total % 60, second: 0, of: day)!
    }

    /// Start day of the next run that has not begun yet.
    func nextRunDay(after now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        let days = (0...7).map { calendar.date(byAdding: .day, value: $0, to: today)! }
        return days.first {
            (weekdays.isEmpty || weekdays.contains(calendar.component(.weekday, from: $0)))
                && date(of: 0, onRunStarting: $0, calendar: calendar) > now
        }!
    }

    /// Start day of the run in progress, if it still has alarms left to ring.
    func activeRunDay(at now: Date, calendar: Calendar) -> Date? {
        guard isEnabled else { return nil }
        let today = calendar.startOfDay(for: now)
        return [0, -1].map { calendar.date(byAdding: .day, value: $0, to: today)! }.first { day in
            let scheduled = weekdays.isEmpty
                ? day == anchorDay
                : weekdays.contains(calendar.component(.weekday, from: day))
            return scheduled && day != skippedDay
                && date(of: 0, onRunStarting: day, calendar: calendar) <= now
                && date(of: offsets.last!, onRunStarting: day, calendar: calendar) > now
        }
    }

    func isComebackPending(at now: Date) -> Bool { isEnabled && comebackAt.map { $0 > now } == true }

    func isFinished(at now: Date, calendar: Calendar) -> Bool {
        guard weekdays.isEmpty, let anchorDay, !isComebackPending(at: now) else { return false }
        return date(of: offsets.last!, onRunStarting: anchorDay, calendar: calendar) <= now
    }

    /// Every system alarm that should exist at `now`.
    func rules(at now: Date, calendar: Calendar) -> [AlarmRule] {
        guard isEnabled else { return [] }
        let comeback = comebackAt.flatMap { $0 > now ? AlarmRule.fixed($0) : nil }
        return (comeback.map { [$0] } ?? []) + scheduleRules(at: now, calendar: calendar)
    }

    private func scheduleRules(at now: Date, calendar: Calendar) -> [AlarmRule] {
        if weekdays.isEmpty {
            guard let anchorDay else { return [] }
            return offsets
                .map { date(of: $0, onRunStarting: anchorDay, calendar: calendar) }
                .filter { $0 > now }
                .map(AlarmRule.fixed)
        }

        var skip: (day: Date, after: Date)?
        if let skippedDay, let skipAfter,
           date(of: offsets.last!, onRunStarting: skippedDay, calendar: calendar) > now {
            skip = (skippedDay, skipAfter)
        }
        return offsets.flatMap { offset -> [AlarmRule] in
            guard let skip, date(of: offset, onRunStarting: skip.day, calendar: calendar) > skip.after else {
                return [weekly(offset, on: weekdays)]
            }
            // The system cannot skip one occurrence of a weekly alarm. Keep the other weekdays and pin next
            // week's occurrence, so nothing is lost even if the app never runs again before then.
            let others = weekdays.subtracting([calendar.component(.weekday, from: skip.day)])
            let nextWeek = calendar.date(byAdding: .day, value: 7, to: skip.day)!
            let pinned = AlarmRule.fixed(date(of: offset, onRunStarting: nextWeek, calendar: calendar))
            return others.isEmpty ? [pinned] : [weekly(offset, on: others), pinned]
        }
    }

    private func weekly(_ offset: Int, on days: Set<Int>) -> AlarmRule {
        let total = startMinute + offset
        let shifted = Set(days.map { ($0 - 1 + total / 1440) % 7 + 1 })
        return .weekly(hour: total / 60 % 24, minute: total % 60, weekdays: shifted)
    }
}
