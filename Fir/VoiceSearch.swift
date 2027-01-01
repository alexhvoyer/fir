import AVFoundation
import Speech
import UIKit

/// Turns speech into the search field's text, on the device only. iOS gives an app no way to start the
/// keyboard's own dictation.
@MainActor @Observable
final class VoiceSearch {
    enum Phase: Equatable {
        case off, preparing, listening, finishing
        /// Why it isn't listening, short enough for the field.
        case failed(String)
    }

    private(set) var phase = Phase.off
    /// What has been said so far.
    private(set) var text = ""
    var isOn: Bool { [.preparing, .listening, .finishing].contains(phase) }

    /// The keyboard's language is the one spoken, as in dictation.
    @ObservationIgnored weak var field: UITextField?
    @ObservationIgnored private var language: String?
    @ObservationIgnored private var done: () -> Void = {}
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var pause: Task<Void, Never>?
    @ObservationIgnored private var run: Run?
    /// The last run letting go of the microphone; the next one waits, or it would lose the audio session to it.
    @ObservationIgnored private var closing: Task<Void, Never>?

    /// Speech ends a search after this long a silence.
    private static let pauseLength = Duration.seconds(1.5)
    /// Nothing said at all.
    private static let patience = Duration.seconds(6)

    private struct Run {
        let microphone = Microphone()
        let analyzer: SpeechAnalyzer
        let feed: AsyncStream<AnalyzerInput>.Continuation
    }

    /// `done` is called once, after a pause that follows some words.
    func start(done: @escaping () -> Void) {
        stop()
        self.done = done
        text = ""
        phase = .preparing
        language = keyboardLanguage
        work = Task { [closing] in
            await closing?.value
            do {
                try await listen()
            } catch where !Task.isCancelled {
                stop()
                phase = .failed(String(localized: "Can't listen now"))
            } catch {}
        }
    }

    /// Ends listening and opens nothing.
    func stop() {
        work?.cancel()
        pause?.cancel()
        (work, pause) = (nil, nil)
        phase = .off
        guard let run else { return }
        self.run = nil
        run.feed.finish()
        closing = Task {
            await run.microphone.stop()
            await run.analyzer.cancelAndFinishNow()
        }
    }

    /// Another keyboard language before the first word means the speech will be in it.
    func keyboardChanged() {
        guard phase == .preparing || phase == .listening, text.isEmpty, keyboardLanguage != language else { return }
        start(done: done)
    }

    private var keyboardLanguage: String {
        // The emoji keyboard's is "emoji".
        guard let mode = field?.textInputMode?.primaryLanguage, mode != "emoji" else { return Locale.preferredLanguages.first ?? "en-US" }
        return mode
    }

    private func listen() async throws {
        let spoken = Locale(identifier: language ?? keyboardLanguage)
        guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: spoken) else {
            try Task.checkCancellation()
            let name = Locale.current.localizedString(forLanguageCode: spoken.language.languageCode?.identifier ?? "") ?? ""
            phase = .failed(String(localized: "No voice search in \(name)"))
            return
        }
        // No punctuation: a search has no full stop.
        let transcriber = DictationTranscriber(locale: locale, contentHints: [.shortForm], transcriptionOptions: [],
                                               reportingOptions: [.volatileResults], attributeOptions: [])
        // The first use of a language downloads its model.
        try await AssetInventory.assetInstallationRequest(supporting: [transcriber])?.downloadAndInstall()
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw CocoaError(.featureUnsupported)
        }
        try Task.checkCancellation()
        let (input, feed) = AsyncStream<AnalyzerInput>.makeStream()
        let run = Run(analyzer: SpeechAnalyzer(modules: [transcriber]), feed: feed)
        self.run = run
        try await run.analyzer.start(inputSequence: input)
        try await run.microphone.start(format: format) { feed.yield(AnalyzerInput(buffer: $0)) }
        try Task.checkCancellation()
        phase = .listening
        finish(after: Self.patience)

        // A result replaces those it overlaps: `isFinal` can stay false to the end.
        var pieces: [(range: CMTimeRange, text: String)] = []
        for try await result in transcriber.results {
            try Task.checkCancellation()
            pieces.removeAll { $0.range.end > result.range.start }
            pieces.append((result.range, String(result.text.characters)))
            text = pieces.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
            if phase == .listening, !text.isEmpty { finish(after: Self.pauseLength) }
        }
        try Task.checkCancellation()
        let said = !text.isEmpty
        stop()
        if said { done() }
    }

    /// Restarted by every new word.
    private func finish(after silence: Duration) {
        pause?.cancel()
        pause = Task {
            try? await Task.sleep(for: silence)
            guard !Task.isCancelled, let run else { return }
            guard !text.isEmpty else { return stop() }
            phase = .finishing
            await run.microphone.stop()
            run.feed.finish()
            // The last words are settled now, which ends the results and with them `listen`.
            try? await run.analyzer.finalizeAndFinishThroughEndOfInput()
        }
    }

    // MARK: - Before the search opens

    static var isRefused: Bool { AVAudioApplication.shared.recordPermission == .denied }

    /// Waits for the unlock, then asks for the microphone; false when Fir was left. Asked with the search open,
    /// the prompt would bring up Lock Fir, which closes the search.
    static func clearTheWay() async -> Bool {
        guard await inFront() else { return false }
        guard AVAudioApplication.shared.recordPermission == .undetermined else { return true }
        _ = await AVAudioApplication.requestRecordPermission()
        return await inFront()
    }

    /// The caller cancels it when Fir goes to the background.
    private static func inFront() async -> Bool {
        while !Task.isCancelled {
            if UIApplication.shared.applicationState == .active, !LockWindow.isShown { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }
}

/// The microphone and the audio session, off the main thread, where they would hold up the keyboard.
private actor Microphone {
    private let engine = AVAudioEngine()
    private var stopped = false

    func start(format: AVAudioFormat, yield: @escaping @Sendable (AVAudioPCMBuffer) -> Void) throws {
        guard !stopped else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)
            let source = engine.inputNode.outputFormat(forBus: 0)
            guard source.sampleRate > 0, let converter = AVAudioConverter(from: source, to: format) else {
                throw CocoaError(.featureUnsupported)
            }
            engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: source) { buffer, _ in
                if let converted = Self.convert(buffer, with: converter, to: format) { yield(converted) }
            }
            engine.prepare()
            try engine.start()
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        // As at launch, for page audio.
        try? session.setCategory(.playback, mode: .moviePlayback)
    }

    private static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter, to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate).rounded(.up))
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var given = false
        converter.convert(to: output, error: nil) { _, status in
            status.pointee = given ? .noDataNow : .haveData
            defer { given = true }
            return given ? nil : buffer
        }
        return output.frameLength > 0 ? output : nil
    }
}
