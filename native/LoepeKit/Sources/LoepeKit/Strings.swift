import Foundation

public enum Language: String, Codable, CaseIterable, Hashable, Sendable {
    case nb, en, pt, es

    public var label: String {
        switch self {
        case .nb: "Norsk"
        case .en: "English"
        case .pt: "Português"
        case .es: "Español"
        }
    }

    public var speechCode: String {
        switch self {
        case .nb: "nb-NO"
        case .en: "en-US"
        case .pt: "pt-BR"
        case .es: "es-ES"
        }
    }

    /// Systemspråket hvis vi støtter det, ellers norsk.
    public static func preferred(from codes: [String] = Locale.preferredLanguages) -> Language {
        let code = codes.first?.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)
        return code.flatMap(Language.init(rawValue:)) ?? .nb
    }

    public var strings: Strings { Strings(language: self) }
}

/// All tekst i den native appen. Nye tekster må legges inn på alle fire språk.
public struct Strings: Sendable {
    let language: Language

    private func pick(_ nb: String, _ en: String, _ pt: String, _ es: String) -> String {
        switch language {
        case .nb: nb
        case .en: en
        case .pt: pt
        case .es: es
        }
    }

    public func zone(_ zone: Zone) -> String {
        switch zone {
        case .fastRun: pick("Raskt løp", "Fast run", "Corrida rápida", "Carrera rápida")
        case .run: pick("Løp", "Run", "Corrida", "Carrera")
        case .fastWalk: pick("Rask gange", "Fast walk", "Caminhada rápida", "Caminata rápida")
        case .walk: pick("Gange", "Walk", "Caminhada", "Caminata")
        case .rest: pick("Hvile", "Rest", "Descanso", "Descanso")
        }
    }

    /// Navnet på appen er likt på alle språk.
    public var title: String { "Sone" }
    public var ready: String { pick("Klar", "Ready", "Pronto", "Listo") }
    public var getReady: String { pick("Gjør deg klar", "Get ready", "Prepare-se", "Prepárate") }
    public var finished: String { pick("Ferdig", "Done", "Fim", "Fin") }
    public var sessionDone: String { pick("Økten er ferdig", "Session complete", "Treino concluído", "Sesión completada") }
    public var paused: String { pick("Pause", "Paused", "Pausado", "En pausa") }
    public var openApp: String { pick("Åpne appen", "Open the app", "Abra o app", "Abre la app") }

    public var start: String { pick("Start", "Start", "Iniciar", "Iniciar") }
    public var pause: String { pick("Pause", "Pause", "Pausar", "Pausa") }
    public var resume: String { pick("Fortsett", "Resume", "Continuar", "Reanudar") }
    public var back: String { pick("Tilbake", "Back", "Voltar", "Atrás") }
    public var skip: String { pick("Hopp over", "Skip", "Pular", "Saltar") }
    public var reset: String { pick("Nullstill", "Reset", "Reiniciar", "Reiniciar") }
    public var close: String { pick("Ferdig", "Done", "Concluir", "Listo") }

    public func block(_ number: Int, of count: Int) -> String {
        pick("Blokk \(number) av \(count)", "Block \(number) of \(count)", "Bloco \(number) de \(count)", "Bloque \(number) de \(count)")
    }
    public func rep(_ number: Int, of count: Int) -> String {
        pick("rep \(number) av \(count)", "rep \(number) of \(count)", "rep \(number) de \(count)", "rep \(number) de \(count)")
    }
    public func next(_ zone: Zone, _ seconds: Int) -> String {
        let label = pick("Neste", "Next", "Próximo", "Siguiente")
        return "\(label): \(self.zone(zone).lowercased()) \(formatTime(Double(seconds)))"
    }
    public var last: String { pick("Siste!", "Last one!", "Último!", "¡Último!") }
    public func left(_ time: String, of total: String) -> String {
        pick("\(time) igjen av \(total)", "\(time) left of \(total)", "\(time) restantes de \(total)", "\(time) restantes de \(total)")
    }
    public func total(_ time: String, blocks: Int) -> String {
        pick("Totalt \(time) · \(blocks) blokker", "Total \(time) · \(blocks) blocks", "Total \(time) · \(blocks) blocos", "Total \(time) · \(blocks) bloques")
    }

    public var chartTitle: String { pick("Treningsøkt", "Workout", "Treino", "Entrenamiento") }
    public var chartHint: String {
        pick("Høyere søyler er raskere. Bredden viser tid.",
             "Taller bars are faster. Width shows time.",
             "Barras mais altas são mais rápidas. A largura mostra o tempo.",
             "Las barras más altas son más rápidas. El ancho muestra el tiempo.")
    }

    public var program: String { pick("Program", "Program", "Programa", "Programa") }
    public var addBlock: String { pick("Legg til blokk", "Add block", "Adicionar bloco", "Añadir bloque") }
    public var loadPreset: String { pick("Last inn standardøkt", "Load default session", "Carregar treino padrão", "Cargar sesión predeterminada") }
    public var removeBlock: String { pick("Fjern blokk", "Remove block", "Remover bloco", "Quitar bloque") }
    public var work: String { pick("Arbeid", "Work", "Trabalho", "Trabajo") }
    public var recovery: String { pick("Restitusjon", "Recovery", "Recuperação", "Recuperación") }
    public var reps: String { pick("Repetisjoner", "Reps", "Repetições", "Repeticiones") }
    public var ownLastRecovery: String { pick("Egen siste restitusjon", "Different last recovery", "Última recuperação diferente", "Última recuperación distinta") }
    public var lastRecovery: String { pick("Siste restitusjon", "Last recovery", "Última recuperação", "Última recuperación") }
    public var workPace: String { pick("Arbeidstempo", "Work pace", "Ritmo do trabalho", "Ritmo de trabajo") }
    public var recoveryPace: String { pick("Restitusjonstempo", "Recovery pace", "Ritmo da recuperação", "Ritmo de recuperación") }

    public var settings: String { pick("Innstillinger", "Settings", "Configurações", "Ajustes") }
    public var beeps: String { pick("Pip", "Beeps", "Bipes", "Pitidos") }
    public var voice: String { pick("Talebeskjeder", "Voice cues", "Avisos de voz", "Avisos de voz") }
    public var countdown: String { pick("Nedtelling før start", "Countdown before start", "Contagem antes de iniciar", "Cuenta atrás antes de empezar") }
    public var duration: String { pick("Varighet", "Duration", "Duração", "Duración") }
    public var languageLabel: String { pick("Språk", "Language", "Idioma", "Idioma") }
    public var appearance: String { pick("Utseende", "Appearance", "Aparência", "Apariencia") }
    public var themeAuto: String { pick("Følg systemet", "Follow system", "Seguir o sistema", "Seguir el sistema") }
    public var themeLight: String { pick("Lys", "Light", "Claro", "Claro") }
    public var themeDark: String { pick("Mørk", "Dark", "Escuro", "Oscuro") }

    public var backgroundDenied: String {
        pick("Dynamic Island og låst skjerm oppdateres bare hvis appen får lagre treningsøkter: Innstillinger → Apper → Helse → Datatilgang og enheter.",
             "The Dynamic Island and Lock Screen only update if the app may save workouts: Settings → Apps → Health → Data Access & Devices.",
             "A Dynamic Island e a tela bloqueada só se atualizam se o app puder salvar treinos: Ajustes → Apps → Saúde → Acesso a Dados e Dispositivos.",
             "La Dynamic Island y la pantalla bloqueada solo se actualizan si la app puede guardar entrenamientos: Ajustes → Apps → Salud → Acceso a datos y dispositivos.")
    }

    // MARK: Løpetur og puls

    public var paceNow: String { pick("min/km nå", "min/km now", "min/km agora", "min/km ahora") }
    public var averagePace: String { pick("min/km snitt", "min/km average", "min/km média", "min/km media") }
    public var distance: String { pick("km", "km", "km", "km") }
    public var pulse: String { pick("slag/min", "beats/min", "batimentos/min", "latidos/min") }
    public var averagePulse: String { pick("snittpuls", "average pulse", "média de pulso", "pulso medio") }
    public var timeInZone: String { pick("i sonen", "in zone", "na zona", "en la zona") }
    public func heartZone(_ number: Int) -> String {
        pick("Sone \(number)", "Zone \(number)", "Zona \(number)", "Zona \(number)")
    }
    public var waitingForPulse: String {
        pick("Venter på puls fra hodetelefoner eller pulsbelte",
             "Waiting for pulse from headphones or a heart rate strap",
             "Aguardando pulso de fones ou cinta cardíaca",
             "Esperando el pulso de auriculares o banda cardíaca")
    }
    public var endTitle: String { pick("Avslutte økten?", "End the workout?", "Encerrar o treino?", "¿Terminar la sesión?") }
    public var saveToHealth: String { pick("Lagre i Helse", "Save to Health", "Salvar no app Saúde", "Guardar en Salud") }
    public var discard: String { pick("Forkast", "Discard", "Descartar", "Descartar") }
    public var cancel: String { pick("Avbryt", "Cancel", "Cancelar", "Cancelar") }

    // MARK: Talebeskjeder

    public func spokenDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60, rest = seconds % 60
        var parts: [String] = []
        if minutes > 0 {
            let unit = minutes == 1
                ? pick("minutt", "minute", "minuto", "minuto")
                : pick("minutter", "minutes", "minutos", "minutos")
            parts.append("\(minutes) \(unit)")
        }
        if rest > 0 { parts.append("\(rest) \(pick("sekunder", "seconds", "segundos", "segundos"))") }
        return parts.joined(separator: " \(pick("og", "and", "e", "y")) ")
    }

    public var spokenDone: String {
        pick("Økten er ferdig. Bra jobba!", "Session complete. Great work!",
             "Treino concluído. Mandou bem!", "Sesión completada. ¡Buen trabajo!")
    }

    /// Det som sies når et steg begynner: hele blokken først, neste blokk på slutten, ellers bare tempoet.
    public func spokenCue(at index: Int, in plan: [Segment]) -> String {
        let segment = plan[index]
        let name = zone(segment.zone)
        if segment.isWork, segment.rep == 1 {
            let label = pick("Blokk", "Block", "Bloco", "Bloque")
            return "\(label) \(segment.block + 1). \(name), \(spokenDuration(segment.duration))"
        }
        if !segment.isWork, segment.rep == segment.reps, index + 1 < plan.count {
            let next = plan[index + 1]
            let label = pick("Neste", "Next", "Próximo", "Siguiente")
            return "\(name). \(label): \(zone(next.zone).lowercased()) \(spokenDuration(next.duration))"
        }
        return name
    }
}
