import AVFoundation
import Testing
@testable import MultiAlarms

struct SoundLibraryTests {
    @Test(arguments: [3.0, 60.0]) func importAlwaysFillsTwentyNineSeconds(sourceSeconds: Double) async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appending(path: "a.m4a"), destination = folder.appending(path: "b.caf")
        try writeTone(to: source, seconds: sourceSeconds)

        try await SoundLibrary.convert(source, to: destination)

        let result = try AVAudioFile(forReading: destination)
        #expect(result.length == AVAudioFramePosition(result.fileFormat.sampleRate * 29))
    }

    @Test func unreadableFileLeavesNothingBehind() async throws {
        let source = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).mp3")
        let destination = source.appendingPathExtension("caf")
        try Data("not audio".utf8).write(to: source)
        defer { try? FileManager.default.removeItem(at: source) }

        await #expect(throws: (any Error).self) { try await SoundLibrary.convert(source, to: destination) }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    private func writeTone(to url: URL, seconds: Double) throws {
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2,
        ])
        let frames = AVAudioFrameCount(44100 * seconds)
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames)!
        buffer.frameLength = frames
        for channel in 0..<2 {
            for i in 0..<Int(frames) { buffer.floatChannelData![channel][i] = 0.5 * sin(Float(i) * 0.06) }
        }
        try file.write(from: buffer)
    }
}
