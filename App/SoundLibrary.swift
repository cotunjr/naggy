import AVFoundation
import Foundation
import Observation

struct AlarmSound: Codable, Identifiable, Hashable, Sendable {
    let file: String
    let name: String
    var id: String { file }
}

/// Bundled tones plus audio files the user imported into `Library/Sounds`, where the system looks for alarm sounds.
@MainActor @Observable
final class SoundLibrary {
    static let shared = SoundLibrary()

    /// AlarmKit has no "no sound" option, so silence is a file too.
    static let silent = "silence.caf"
    static let bundled = [
        AlarmSound(file: "sunrise.caf", name: String(localized: "Sunrise")),
        AlarmSound(file: "wood.caf", name: String(localized: "Wood")),
        AlarmSound(file: "musicbox.caf", name: String(localized: "Music Box")),
        AlarmSound(file: "bell.caf", name: String(localized: "Bell")),
        AlarmSound(file: "digital.caf", name: String(localized: "Digital")),
        AlarmSound(file: "siren.caf", name: String(localized: "Siren")),
    ]

    private(set) var imported: [AlarmSound] = []
    private var player: AVAudioPlayer?
    private static let key = "importedSounds"

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key) {
            imported = (try? JSONDecoder().decode([AlarmSound].self, from: data)) ?? []
        }
    }

    func name(of file: String?) -> String {
        switch file {
        case nil: String(localized: "Default")
        case Self.silent: String(localized: "Silent")
        default: (Self.bundled + imported).first { $0.file == file }?.name ?? String(localized: "Unknown sound")
        }
    }

    func importSound(from url: URL) async throws -> AlarmSound {
        let sound = AlarmSound(file: "\(UUID().uuidString).caf", name: url.deletingPathExtension().lastPathComponent)
        try await Self.convert(url, to: Self.importedURL(sound.file))
        imported.append(sound)
        try persist()
        return sound
    }

    func delete(_ sound: AlarmSound) throws {
        stopPreview()
        try FileManager.default.removeItem(at: Self.importedURL(sound.file))
        imported.removeAll { $0 == sound }
        try persist()
    }

    func preview(_ file: String) throws {
        let url = imported.contains { $0.file == file }
            ? Self.importedURL(file)
            : Bundle.main.url(forResource: file, withExtension: nil)!
        // Audible even with the ringer switched off, like the alarm itself.
        try AVAudioSession.sharedInstance().setCategory(.playback)
        player = try AVAudioPlayer(contentsOf: url)
        player?.play()
    }

    func stopPreview() {
        guard player != nil else { return }
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func persist() throws {
        UserDefaults.standard.set(try JSONEncoder().encode(imported), forKey: Self.key)
    }

    private static func importedURL(_ file: String) -> URL {
        URL.libraryDirectory.appending(path: "Sounds").appending(path: file)
    }

    /// Writes exactly 29 seconds of PCM: the system rejects sounds over 30 seconds, and shorter ones may ring only once.
    nonisolated static func convert(_ source: URL, to destination: URL) async throws {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        guard input.length > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 65536) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            let output = try AVAudioFile(forWriting: destination, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: format.sampleRate,
                AVNumberOfChannelsKey: format.channelCount,
                AVLinearPCMBitDepthKey: 16,
            ], commonFormat: format.commonFormat, interleaved: format.isInterleaved)

            var remaining = AVAudioFramePosition(format.sampleRate * 29)
            while remaining > 0 {
                if input.framePosition >= input.length { input.framePosition = 0 }
                try input.read(into: buffer, frameCount: AVAudioFrameCount(min(remaining, 65536)))
                guard buffer.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }
                try output.write(from: buffer)
                remaining -= AVAudioFramePosition(buffer.frameLength)
            }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}
