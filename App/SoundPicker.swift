import SwiftUI

struct SoundPicker: View {
    @Binding var selection: String?
    @State private var library = SoundLibrary.shared
    @State private var importing = false
    @State private var converting = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                row(nil, name: String(localized: "Default"))
                row(SoundLibrary.silent, name: String(localized: "Silent"))
            } footer: {
                Text("Default is the iPhone's own alarm sound and has no preview.")
            }
            Section("Built-in sounds") {
                ForEach(SoundLibrary.bundled) { row($0.file, name: $0.name) }
            }
            Section {
                ForEach(library.imported) { sound in
                    row(sound.file, name: sound.name)
                        .swipeActions {
                            if !isUsed(sound) {
                                Button("Delete", systemImage: "trash", role: .destructive) { report { try library.delete(sound) } }
                            }
                        }
                }
                Button("Add sound file", systemImage: "plus") { importing = true }
                    .disabled(converting)
            } header: {
                Text("My files")
            } footer: {
                Text("MP3, M4A, WAV… The alarm plays the first 29 seconds. A sound used by a series can't be deleted.")
            }
        }
        .navigationTitle("Sound")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
            converting = true
            Task {
                do {
                    let sound = try await library.importSound(from: result.get())
                    selection = sound.file
                    try library.preview(sound.file)
                } catch {
                    errorMessage = error.localizedDescription
                }
                converting = false
            }
        }
        .alert("This sound can't be used", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onDisappear { library.stopPreview() }
    }

    private func row(_ file: String?, name: String) -> some View {
        Button {
            selection = file
            library.stopPreview()
            if let file, file != SoundLibrary.silent { report { try library.preview(file) } }
        } label: {
            HStack {
                Text(name).foregroundStyle(Color.primary)
                Spacer()
                if selection == file { Image(systemName: "checkmark").fontWeight(.semibold) }
            }
        }
        .accessibilityAddTraits(selection == file ? .isSelected : [])
    }

    private func isUsed(_ sound: AlarmSound) -> Bool {
        selection == sound.file || AlarmStore.shared.series.contains { $0.soundFile == sound.file }
    }

    private func report(_ action: () throws -> Void) {
        do { try action() } catch { errorMessage = error.localizedDescription }
    }
}
