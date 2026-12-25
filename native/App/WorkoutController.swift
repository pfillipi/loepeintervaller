import LoepeKit
import Observation
import UIKit

/// Kobler timeren til skjerm, lyd og Live Activity.
@MainActor
@Observable
final class WorkoutController {
    private(set) var engine = IntervalEngine()
    private(set) var metrics = RunMetrics()
    /// Oppdateres av timeren, så gamle målinger forsvinner fra skjermen.
    private(set) var heartRate: Double?
    private(set) var pace: Double?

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
    @ObservationIgnored private let recorder = WorkoutRecorder()
    @ObservationIgnored private var finishedAt = Date()
    /// Starten på økten som ikke er lagret i historikken ennå.
    @ObservationIgnored private var startedAt: Date?
    @ObservationIgnored private var program: [Block] = []
    @ObservationIgnored var onRun: ((RunRecord) -> Void)?
    @ObservationIgnored private let activity = LiveActivityController()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var shutdown: Task<Void, Never>?
    @ObservationIgnored private var isStarting = false

    init() {
        recorder.onHeartRate = { [weak self] in self?.metrics.addHeartRate($0, at: $1) }
        recorder.onDistance = { [weak self] in self?.metrics.setDistance($0, at: $1) }
        recorder.onZones = { [weak self] in self?.metrics.zones = $0 }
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
            recorder.pause()
            metrics.pause()
            cues.stopSpeaking()
            stopTimer()
            updateActivity()
        } else if engine.isActive {
            engine.resume(now: now)
            recorder.resume()
            startTimer()
            updateActivity()
        } else if !isStarting {
            isStarting = true
            Task {
                await recorder.requestAccess()
                if hasSound {
                    // Trådløse hodetelefoner trenger et øyeblikk før første pip.
                    shutdown?.cancel()
                    cues.start()
                    try? await Task.sleep(for: .seconds(0.5))
                }
                isStarting = false
                begin()
            }
        }
    }

    private func begin() {
        let events = engine.start(blocks.segments(), countdown: settings.countdown ? settings.countdownSeconds : 0, now: Date())
        guard !events.isEmpty else {
            cues.stop()
            return
        }
        // Forrige økt kan vente på å bli lagret hvis man starter på nytt med en gang.
        recorder.finish(save: true, at: finishedAt)
        metrics = RunMetrics()
        startedAt = Date()
        program = blocks
        recorder.start()
        startTimer()
        if let state { activity.start(state) }
        handle(events)
    }

    /// Om brukeren har sagt nei til treningsøkter, slik at øya ikke kan følge med i bakgrunnen.
    var isBackgroundDenied: Bool { recorder.isDenied }

    func skip() { handle(engine.skip(now: Date())) }
    func back() { handle(engine.back(now: Date())) }

    func reset(save: Bool) {
        let end = engine.phase == .finished ? finishedAt : Date()
        engine.reset()
        cues.stopSpeaking()
        stopTimer()
        shutdown?.cancel()
        cues.stop()
        recorder.finish(save: save, at: end)
        if save { addToHistory(end: end, completed: false) }
        startedAt = nil
        metrics = RunMetrics()
        heartRate = nil
        pace = nil
        activity.end(nil)
    }

    // MARK: Timer

    private func startTimer() {
        shutdown?.cancel()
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
        // La siste pip og talebeskjed bli ferdig før alt slås av.
        shutdown?.cancel()
        shutdown = Task {
            try? await Task.sleep(for: .seconds(6))
            if Task.isCancelled { return }
            cues.stop()
            guard engine.phase == .finished else { return }
            activity.end(state)
            recorder.finish(save: true, at: finishedAt)
        }
    }

    private func tick() {
        let now = Date()
        handle(engine.tick(now: now))
        guard engine.isRunning else { return }
        metrics.tick(now: now)
        heartRate = metrics.heartRate(now: now)
        pace = metrics.pace(now: now)
        if hasSound, engine.remaining < 3.5 { cues.duck() }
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
                finishedAt = Date()
                addToHistory(end: finishedAt, completed: true)
                beep(.done)
                say(strings.spokenDone)
                updateActivity()
                stopTimer()
            }
        }
    }

    private func addToHistory(end: Date, completed: Bool) {
        guard let start = startedAt else { return }
        startedAt = nil
        onRun?(RunRecord(startedAt: start, endedAt: end, completed: completed, program: program, metrics: metrics))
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
