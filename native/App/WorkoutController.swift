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
    @ObservationIgnored private let background = BackgroundSession()
    @ObservationIgnored private let activity = LiveActivityController()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var shutdown: Task<Void, Never>?
    @ObservationIgnored private var isStarting = false

    init() {
        // iOS kan ha avvist oppdateringen mens lyden var på, så send den en gang til.
        cues.onIdle = { [weak self] in
            guard let self, self.engine.isRunning else { return }
            self.updateActivity()
        }
        background.onFailure = { [weak self] in
            guard let self, self.engine.isRunning else { return }
            self.cues.start(alwaysOn: true)
        }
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
        } else if !isStarting {
            isStarting = true
            Task {
                await background.requestAccess()
                if hasSound {
                    cues.warmUp()
                    try? await Task.sleep(for: .seconds(0.5))
                }
                isStarting = false
                begin()
            }
        }
    }

    private func begin() {
        let events = engine.start(blocks.segments(), countdown: settings.countdown ? settings.countdownSeconds : 0, now: Date())
        guard !events.isEmpty else { return }
        startTimer()
        if let state { activity.start(state) }
        handle(events)
    }

    /// Om brukeren har sagt nei til treningsøkter, slik at øya ikke kan følge med i bakgrunnen.
    var isBackgroundDenied: Bool { background.isDenied }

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
        shutdown?.cancel()
        cues.start(alwaysOn: !background.start())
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
        // La siste pip og talebeskjed bli ferdig før alt slås av.
        shutdown?.cancel()
        shutdown = Task {
            try? await Task.sleep(for: .seconds(6))
            if Task.isCancelled { return }
            cues.stop()
            if engine.phase == .finished { activity.end(state) } else { updateActivity() }
            background.stop()
        }
    }

    private func tick() {
        handle(engine.tick(now: Date()))
        if hasSound, engine.isRunning, engine.remaining < 4.5 { cues.warmUp() }
    }

    private var hasSound: Bool { settings.beeps || settings.voice }

    private func handle(_ events: [IntervalEngine.Event]) {
        for event in events {
            switch event {
            case .preparing:
                // Er nedtellingen kort, ville stemmen dekket over pipene.
                if engine.phaseDuration >= 5 || !settings.beeps { say(strings.getReady) }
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
                updateActivity()
                stopTimer()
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
