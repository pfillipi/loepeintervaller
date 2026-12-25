import AVFoundation
import LoepeKit

/// Pip og talebeskjeder, spilt oppå musikk fra andre apper.
///
/// Lydmotoren går hele økten, også mellom pipene. iOS lar ikke en app slå på lyden
/// når skjermen er låst, så den må allerede være i gang. Musikk fra andre apper
/// dempes bare mens pip og talebeskjeder spilles.
@MainActor
final class CuePlayer {
    enum Sound: Hashable {
        case tick, done, zone(Zone)

        static let all: [Sound] = [.tick, .done] + Zone.allCases.map(Sound.zone)

        var fileName: String {
            switch self {
            case .tick: "tick"
            case .done: "done"
            case .zone(let zone): "zone_\(zone.rawValue)"
            }
        }
    }

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let speech = AVSpeechSynthesizer()
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var shouldRun = false
    private var isDucking = false
    private var restore: Task<Void, Never>?

    init() {
        speech.usesApplicationAudioSession = true
        for sound in Sound.all { buffers[sound] = Self.load(sound.fileName) }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: buffers[.tick]?.format)

        // Start lyden igjen etter en telefonsamtale, eller når hodetelefoner kobles til eller fra.
        let center = NotificationCenter.default
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard type == AVAudioSession.InterruptionType.ended.rawValue else { return }
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
    }

    func start() {
        shouldRun = true
        activate()
    }

    func stop() {
        shouldRun = false
        restore?.cancel()
        isDucking = false
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func activate() {
        do {
            try applyCategory()
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
            player.play()
        } catch {
            // Uten lyd virker timeren fortsatt på skjermen.
            print("Kunne ikke starte lyden: \(error)")
        }
    }

    private func applyCategory() throws {
        try AVAudioSession.sharedInstance().setCategory(
            .playback, mode: .default, options: isDucking ? [.mixWithOthers, .duckOthers] : [.mixWithOthers])
    }

    /// Demper musikken fra nå og til det har vært stille litt lenger enn det lengste
    /// pipet. Kalles også litt før 3-2-1, så musikken er dempet når pipene kommer.
    func duck() {
        guard shouldRun else { return }
        if !isDucking {
            isDucking = true
            try? applyCategory()
        }
        restore?.cancel()
        restore = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(1.5))
                if Task.isCancelled { return }
            } while self?.speech.isSpeaking == true
            guard let self else { return }
            self.isDucking = false
            try? self.applyCategory()
        }
    }

    func play(_ sound: Sound) {
        guard let buffer = buffers[sound] else { return }
        duck()
        if !engine.isRunning { restartIfNeeded() }
        guard engine.isRunning else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
    }

    func speak(_ text: String, language: String) {
        speech.stopSpeaking(at: .immediate)
        duck()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        speech.speak(utterance)
    }

    func stopSpeaking() { speech.stopSpeaking(at: .immediate) }

    private func restartIfNeeded() {
        if shouldRun { activate() }
    }

    /// Filene er laget med lavt nivå. Løft dem så de høres over musikk.
    private static func amplify(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData else { return }
        for channel in 0..<Int(buffer.format.channelCount) {
            let samples = UnsafeMutableBufferPointer(start: channels[channel], count: Int(buffer.frameLength))
            let peak = samples.reduce(0) { max($0, abs($1)) }
            guard peak > 0 else { continue }
            for index in samples.indices { samples[index] *= 0.95 / peak }
        }
    }

    private static func load(_ name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "sounds"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(
                  pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil
        else {
            assertionFailure("Mangler lydfilen \(name).wav")
            return nil
        }
        amplify(buffer)
        return buffer
    }
}
