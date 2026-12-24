import AVFoundation
import LoepeKit

/// Pip og talebeskjeder, spilt oppå musikk fra andre apper.
///
/// Normalt er lyden bare på mens noe spilles, fordi iOS stopper oppdateringer av
/// Live Activity så lenge en app spiller i bakgrunnen. Uten en treningsøkt
/// (`BackgroundSession`) må lyden stå på hele tiden for at timeren skal fortsette.
///
/// Musikk fra andre apper dempes mens pip og talebeskjeder spilles.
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
    private var alwaysOn = false
    private var idle: Task<Void, Never>?
    /// Kalles når lyden er slått av igjen etter et pip eller en talebeskjed.
    var onIdle: (() -> Void)?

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

    func start(alwaysOn: Bool) {
        self.alwaysOn = alwaysOn
        if alwaysOn { activate() }
    }

    func stop() {
        alwaysOn = false
        idle?.cancel()
        deactivate()
    }

    private func activate() {
        do {
            let session = AVAudioSession.sharedInstance()
            // Står lyden alltid på, ville demping vart hele økten.
            try session.setCategory(
                .playback, mode: .default, options: alwaysOn ? [.mixWithOthers] : [.mixWithOthers, .duckOthers])
            try session.setActive(true)
            if !engine.isRunning { try engine.start() }
            player.play()
        } catch {
            // Uten lyd virker timeren fortsatt på skjermen.
            print("Kunne ikke starte lyden: \(error)")
        }
    }

    private func deactivate() {
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Slår på lyden litt før den trengs. Det tar et øyeblikk, særlig med trådløse
    /// hodetelefoner, og pipene er så korte at de ellers kan forsvinne.
    func warmUp() {
        if !engine.isRunning { activate() }
        deactivateWhenIdle()
    }

    func play(_ sound: Sound) {
        guard let buffer = buffers[sound] else { return }
        if !engine.isRunning { activate() }
        guard engine.isRunning else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        deactivateWhenIdle()
    }

    func speak(_ text: String, language: String) {
        speech.stopSpeaking(at: .immediate)
        if !engine.isRunning { activate() }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        speech.speak(utterance)
        deactivateWhenIdle()
    }

    func stopSpeaking() { speech.stopSpeaking(at: .immediate) }

    private func restartIfNeeded() {
        if alwaysOn { activate() }
    }

    /// Venter litt lenger enn det lengste pipet, så 3-2-1 ikke slår lyden av og på.
    private func deactivateWhenIdle() {
        guard !alwaysOn else { return }
        idle?.cancel()
        idle = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(1.5))
                if Task.isCancelled { return }
            } while self?.speech.isSpeaking == true
            guard let self, !self.alwaysOn else { return }
            self.deactivate()
            self.onIdle?()
        }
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
