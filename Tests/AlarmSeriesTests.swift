import Foundation
import Testing
@testable import MultiAlarms

struct AlarmSeriesTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    // 2026-12-24 is a Thursday (weekday 5).
    func at(_ day: Int, _ hour: Int, _ minute: Int, second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
    }

    @Test func seriesSavedByFirstVersionStillLoads() throws {
        let json = #"{"id":"C9C0B44F-B034-4DE6-92BB-A46151AA7CEB","label":"","startMinute":440,"endMinute":475,"interval":2,"weekdays":[2],"isEnabled":true,"registrations":[]}"#
        let series = try JSONDecoder().decode(AlarmSeries.self, from: Data(json.utf8))
        #expect(series.soundFile == nil)
        #expect(series.hidesWakeButton != true)
        #expect(series.isEnabled)
    }

    @Test func endTimeOffTheIntervalIsNotOvershot() {
        let minutes = AlarmSeries().minutes
        #expect(minutes.count == 18)
        #expect(minutes.last == 7 * 60 + 54)
    }

    @Test func oneShotCreatedMidWindowMovesWholeRunToTomorrow() {
        var series = AlarmSeries()
        series.anchorDay = series.nextRunDay(after: at(24, 7, 30), calendar: calendar)
        let rules = series.rules(at: at(24, 7, 30), calendar: calendar)
        #expect(rules.count == 18)
        #expect(rules.first == .fixed(at(25, 7, 20)))
    }

    @Test func runCrossingMidnightShiftsWeekday() {
        let series = AlarmSeries(startMinute: 23 * 60 + 50, endMinute: 10, interval: 10, weekdays: [7])
        #expect(series.rules(at: at(24, 12, 0), calendar: calendar) == [
            .weekly(hour: 23, minute: 50, weekdays: [7]),
            .weekly(hour: 0, minute: 0, weekdays: [1]),
            .weekly(hour: 0, minute: 10, weekdays: [1]),
        ])
        #expect(series.activeRunDay(at: at(27, 0, 5), calendar: calendar) == at(26, 0, 0))
    }

    @Test func comebackOutlivesLastAlarmOfOneShotRun() {
        var series = AlarmSeries(endMinute: 7 * 60 + 20)
        series.anchorDay = at(24, 0, 0)
        let now = at(24, 7, 20, second: 5), comeback = at(24, 7, 20, second: 35)
        #expect(series.isFinished(at: now, calendar: calendar))
        series.comebackAt = comeback
        #expect(!series.isFinished(at: now, calendar: calendar))
        #expect(series.rules(at: now, calendar: calendar) == [.fixed(comeback)])
        #expect(series.rules(at: comeback, calendar: calendar).isEmpty)
        #expect(series.isFinished(at: comeback, calendar: calendar))
    }

    @Test func wakingUpSkipsOnlyTheRestOfToday() {
        var series = AlarmSeries(endMinute: 7 * 60 + 24, weekdays: [5, 6])
        let now = at(24, 7, 22, second: 10)
        series.skippedDay = series.activeRunDay(at: now, calendar: calendar)
        series.skipAfter = now
        let full = [20, 22, 24].map { AlarmRule.weekly(hour: 7, minute: $0, weekdays: [5, 6]) }

        #expect(series.rules(at: now, calendar: calendar) == [
            full[0], full[1],
            .weekly(hour: 7, minute: 24, weekdays: [6]),
            .fixed(at(31, 7, 24)),
        ])
        #expect(series.activeRunDay(at: now, calendar: calendar) == nil)
        #expect(series.rules(at: at(24, 7, 24), calendar: calendar) == full)
    }
}
