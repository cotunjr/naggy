import SwiftUI

struct SeriesListView: View {
    @State private var store = AlarmStore.shared
    @State private var editing: AlarmSeries?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.series) { series in
                    SeriesRow(series: series) { editing = series }
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                Task { await store.delete(series.id) }
                            }
                        }
                }
            }
            .overlay {
                if store.series.isEmpty {
                    ContentUnavailableView {
                        Label("No alarm series", systemImage: "alarm")
                    } description: {
                        Text("Pick a start, an end and an interval. All alarms are set at once.")
                    } actions: {
                        Button("Create series") { editing = AlarmSeries() }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Naggy")
            .toolbar {
                Button("New series", systemImage: "plus") { editing = AlarmSeries() }
            }
        }
        .sheet(item: $editing) { SeriesEditor(draft: $0) }
        .alert("Alarm permission is off", isPresented: $store.permissionDenied) {
            Button("Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow alarms in Settings so your series can ring.")
        }
        .alert("Error", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(store.errorMessage ?? "")
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { Task { await store.refresh() } }
        }
    }
}

private struct SeriesRow: View {
    let series: AlarmSeries
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button(action: edit) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(series.startMinute.clock) – \(series.endMinute.clock)")
                            .font(.system(size: 34, weight: .light).monospacedDigit())
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        Text(details).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Toggle("Enabled", isOn: Binding(
                    get: { series.isEnabled },
                    set: { enabled in Task { await AlarmStore.shared.setEnabled(enabled, for: series.id) } }
                ))
                .labelsHidden()
            }
            .opacity(series.isEnabled ? 1 : 0.5)

            TimelineView(.everyMinute) { context in
                if series.hidesWakeButton != true,
                   series.isComebackPending(at: context.date)
                    || series.activeRunDay(at: context.date, calendar: .current) != nil {
                    Button("I'm up, silence the rest", systemImage: "sun.max.fill") {
                        Task { await AlarmStore.shared.finishRun(series.id) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var details: String {
        var parts = [
            String(localized: "Every \(series.interval) min"),
            String(localized: "Alarms: \(series.offsets.count)"),
            series.repeatSummary,
        ]
        if series.soundFile != nil { parts.append(SoundLibrary.shared.name(of: series.soundFile)) }
        if !series.label.isEmpty { parts.insert(series.label, at: 0) }
        return parts.joined(separator: " · ")
    }
}

extension Int {
    /// Minutes since midnight as a 12- or 24-hour time, whichever the user prefers.
    var clock: String {
        Date(timeIntervalSince1970: Double(self) * 60)
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: .gmt))
    }
}

extension AlarmSeries {
    var repeatSummary: String {
        switch weekdays {
        case []:
            guard isEnabled, let anchorDay else { return String(localized: "Once") }
            return anchorDay.formatted(.dateTime.day().month().weekday(.abbreviated))
        case Set(1...7): return String(localized: "Every day")
        case Set(2...6): return String(localized: "Weekdays")
        case [1, 7]: return String(localized: "Weekends")
        default: return Self.weekdayOrder.filter { weekdays.contains($0.day) }.map(\.name).joined(separator: " ")
        }
    }

    /// Weekdays in the order and language of the user's calendar.
    static var weekdayOrder: [(day: Int, name: String)] {
        let calendar = Calendar.current
        return (0..<7).map { offset in
            let index = (calendar.firstWeekday - 1 + offset) % 7
            return (index + 1, calendar.shortStandaloneWeekdaySymbols[index])
        }
    }
}
