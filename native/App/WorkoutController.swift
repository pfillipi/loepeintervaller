import LoepeKit
import Observation
import UIKit

/// Kobler timeren til skjerm, lyd og Live Activity.
@MainActor
@Observable
final class WorkoutController {
    private(set) var engine = IntervalEngine()

    var blocks: [Block] = Storage.load(Storage.blocks) ?? .preset {
        didSet { Storage.save(blocks, Storage.blocks) }
    }
    var settings: AppSettings = Storage.load(Storage.settings) ?? AppSettings() {
        didSet {
            Storage.save(settings, Storage.settings)
            if settings.language != oldValue.language, engine.isActive { updateActivity() }
        }
    }

    @ObservationIgnored private let cues = CuePlayer()
    @ObservationIgnored private let activity = LiveActivityController()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var audioShutdown: Task<Void, Never>?

    init() {
        #if DEBUG
        // Brukes av bygget i GitHub Actions for å ta skjermbilder av en økt i gang.
        if UserDefaults.standard.bool(forKey: "autostart") {
            Task {
                try? await Task.sleep(for: .seconds(2))
                settings.countdown = false
                toggle()
            }
        }
        #endif
    }

    var strings: Strings { settings.language.strings }

    /// Økten som pågår, ellers programmet slik det er nå.
    var plan: [Segment] { engine.phase == .idle ? blocks.segments() : engine.plan }

    // MARK: Knapper

    func toggle() {
        let now = Date()
        if engine.isRunning {
            engine.pause(now: now)
            cues.stopSpeaking()
            stopTimer()
            updateActivity()
        } else if engine.isActive {
            engine.resume(now: now)
            startTimer()
            updateActivity()
        } else {
            let events = engine.start(blocks.segments(), countdown: settings.countdown, now: now)
            guard !events.isEmpty else { return }
            startTimer()
            if let state { activity.start(state) }
            handle(events)
        }
    }

    func skip() { handle(engine.skip(now: Date())) }
    func back() { handle(engine.back(now: Date())) }

    func reset() {
        engine.reset()
        cues.stopSpeaking()
        stopTimer()
        activity.end(nil)
    }

    // MARK: Timer

    private func startTimer() {
        audioShutdown?.cancel()
        cues.start()
        UIApplication.shared.isIdleTimerDisabled = true
        timer?.invalidate()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        UIApplication.shared.isIdleTimerDisabled = false
        // La siste pip og talebeskjed bli ferdig før lyden slås av.
        audioShutdown?.cancel()
        audioShutdown = Task { [cues] in
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { cues.stop() }
        }
    }

    private func tick() { handle(engine.tick(now: Date())) }

    private func handle(_ events: [IntervalEngine.Event]) {
        for event in events {
            switch event {
            case .preparing:
                say(strings.getReady)
                updateActivity()
            case .segmentStarted(let index):
                // Hopper man mens økten er på pause, skal den være stille.
                if engine.isRunning {
                    beep(.zone(engine.plan[index].zone))
                    say(strings.spokenCue(at: index, in: engine.plan))
                }
                updateActivity()
            case .countdown:
                beep(.tick)
            case .finished:
                beep(.done)
                say(strings.spokenDone)
                stopTimer()
                activity.end(state)
            }
        }
    }

    private func beep(_ sound: CuePlayer.Sound) {
        if settings.beeps { cues.play(sound) }
    }

    private func say(_ text: String) {
        if settings.voice { cues.speak(text, language: settings.language.speechCode) }
    }

    private var state: WorkoutActivityState? {
        WorkoutActivityState(engine: engine, language: settings.language)
    }

    private func updateActivity() {
        if let state { activity.update(state) }
    }
}
