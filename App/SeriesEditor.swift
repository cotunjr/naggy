import SwiftUI

struct SeriesEditor: View {
    @State var draft: AlarmSeries
    @State private var saving = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Start", selection: time(\.startMinute), displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: time(\.endMinute), displayedComponents: .hourAndMinute)
                    Stepper("Every \(draft.interval) min", value: $draft.interval, in: 1...60)
                }
                Section("Repeat") {
                    HStack(spacing: 4) {
                        ForEach(AlarmSeries.weekdayOrder, id: \.day) { day, name in
                            let selected = draft.weekdays.contains(day)
                            Button(name) { draft.weekdays.formSymmetricDifference([day]) }
                                .font(.footnote.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .foregroundStyle(selected ? .white : .primary)
                                .background(selected ? Color.orange : Color(.tertiarySystemFill), in: .capsule)
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    if draft.weekdays.isEmpty {
                        Text("With no day selected, it rings once.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    TextField("Label (optional)", text: $draft.label)
                    NavigationLink {
                        SoundPicker(selection: $draft.soundFile)
                    } label: {
                        LabeledContent("Sound", value: SoundLibrary.shared.name(of: draft.soundFile))
                    }
                } footer: {
                    if draft.soundFile == SoundLibrary.silent {
                        Text("The alarm appears on screen but makes no sound.")
                    }
                }
                Section {
                    Toggle("“I'm Up” silences the rest", isOn: Binding(
                        get: { draft.hidesWakeButton != true },
                        set: { draft.hidesWakeButton = !$0 }
                    ))
                    if draft.hidesWakeButton != true {
                        Toggle("Keep ringing until “I'm Up”", isOn: Binding(
                            get: { draft.insists == true },
                            set: { draft.insists = $0 }
                        ))
                    }
                } footer: {
                    if draft.hidesWakeButton == true {
                        Text("The “I'm Up” button is hidden. You stop every alarm one by one.")
                    } else if draft.insists == true {
                        Text("If you stop an alarm with ✕ or a side button, it rings again after 30 seconds. Only “I'm Up” ends it.")
                    } else {
                        Text("Tapping “I'm Up” also silences the day's remaining alarms.")
                    }
                }
                Section("Alarms: \(draft.offsets.count)") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 8) {
                        ForEach(draft.minutes, id: \.self) { Text($0.clock).font(.callout.monospacedDigit()) }
                    }
                }
            }
            .navigationTitle("Alarm series")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saving = true
                        Task {
                            await AlarmStore.shared.save(draft)
                            dismiss()
                        }
                    }
                }
            }
            .disabled(saving)
        }
        .tint(.orange)
        .interactiveDismissDisabled(saving)
    }

    private func time(_ path: WritableKeyPath<AlarmSeries, Int>) -> Binding<Date> {
        Binding {
            let minutes = draft[keyPath: path]
            return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now)!
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            draft[keyPath: path] = parts.hour! * 60 + parts.minute!
        }
    }
}
