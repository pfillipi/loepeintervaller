import AVFoundation
import LoepeKit

/// Pip og talebeskjeder, spilt oppå musikk fra andre apper.
///
/// Lydmotoren går hele økten, også mellom pipene. Det er den som lar timeren
/// fortsette når skjermen er låst (`UIBackgroundModes: audio`).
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
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            if !engine.isRunning { try engine.start() }
            player.play()
        } catch {
            // Uten lyd virker timeren fortsatt på skjermen.
            print("Kunne ikke starte lyden: \(error)")
        }
    }

    func stop() {
        shouldRun = false
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func play(_ sound: Sound) {
        guard let buffer = buffers[sound] else { return }
        if !engine.isRunning { restartIfNeeded() }
        guard engine.isRunning else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
    }

    func speak(_ text: String, language: String) {
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        speech.speak(utterance)
    }

    func stopSpeaking() { speech.stopSpeaking(at: .immediate) }

    private func restartIfNeeded() {
        if shouldRun { start() }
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
        return buffer
    }
}
