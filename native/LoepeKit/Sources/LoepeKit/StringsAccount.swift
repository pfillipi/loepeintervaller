/// Tekst for historikk og konto.
extension Strings {
    public var history: String { pick("Løpeturer", "Runs", "Corridas", "Carreras") }
    public var noRuns: String { pick("Ingen løpeturer ennå", "No runs yet", "Nenhuma corrida ainda", "Aún no hay carreras") }
    public var time: String { pick("Tid", "Time", "Tempo", "Tiempo") }
    public var distanceLabel: String { pick("Distanse", "Distance", "Distância", "Distancia") }
    public var averagePaceLabel: String { pick("Snittempo", "Average pace", "Ritmo médio", "Ritmo medio") }
    public var averagePulseLabel: String { pick("Snittpuls", "Average heart rate", "Média de batimentos", "Pulso medio") }
    public var timeInZones: String { pick("Tid i pulssoner", "Time in heart rate zones", "Tempo nas zonas cardíacas", "Tiempo en zonas de pulso") }
    public var deleteRun: String { pick("Slett løpetur", "Delete run", "Excluir corrida", "Eliminar carrera") }

    public var account: String { pick("Konto", "Account", "Conta", "Cuenta") }
    public var signIn: String { pick("Logg inn", "Sign in", "Entrar", "Iniciar sesión") }
    public var signUp: String { pick("Opprett konto", "Sign up", "Criar conta", "Crear cuenta") }
    public var signOut: String { pick("Logg ut", "Sign out", "Sair", "Cerrar sesión") }
    public var accountInfo: String {
        pick("Med en konto kan du se løpeturene dine på andre enheter. Appen virker også uten.",
             "With an account you can see your runs on other devices. The app also works without one.",
             "Com uma conta, você vê suas corridas em outros aparelhos. O app também funciona sem ela.",
             "Con una cuenta puedes ver tus carreras en otros dispositivos. La app también funciona sin ella.")
    }
    public var email: String { pick("E-post", "Email", "E-mail", "Correo electrónico") }
    public var sendCode: String { pick("Send kode", "Send code", "Enviar código", "Enviar código") }
    public var code: String { pick("Kode", "Code", "Código", "Código") }
    public func codeSent(to email: String) -> String {
        pick("Vi har sendt en kode til \(email).", "We sent a code to \(email).",
             "Enviamos um código para \(email).", "Hemos enviado un código a \(email).")
    }
    public var confirm: String { pick("Bekreft", "Confirm", "Confirmar", "Confirmar") }
    public var otherEmail: String { pick("Bruk en annen e-post", "Use another email", "Usar outro e-mail", "Usar otro correo") }

    public var consentTitle: String { pick("Hva kan vi lagre?", "What may we store?", "O que podemos guardar?", "¿Qué podemos guardar?") }
    public var consentRuns: String {
        pick("Lagre løpeturene mine i kontoen: tidspunkt, varighet, distanse og program.",
             "Store my runs in the account: time, duration, distance and program.",
             "Guardar minhas corridas na conta: horário, duração, distância e programa.",
             "Guardar mis carreras en la cuenta: hora, duración, distancia y programa.")
    }
    public var consentHeart: String {
        pick("Lagre også pulsen min: snittpuls og tid i pulssoner.",
             "Also store my heart rate: average and time in zones.",
             "Guardar também meus batimentos: média e tempo nas zonas.",
             "Guardar también mi pulso: media y tiempo en zonas.")
    }
    public var consentFooter: String {
        pick("Dette er helseopplysninger, og bare du kan se dem i appen. Pulsen er valgfri. Løpeturene som allerede ligger på denne iPhonen, blir med. Du kan ombestemme deg eller slette kontoen når som helst.",
             "This is health data, and only you can see it in the app. Heart rate is optional. Runs already on this iPhone are included. You can change your mind or delete the account at any time.",
             "São dados de saúde, e só você pode vê-los no app. Os batimentos são opcionais. As corridas que já estão neste iPhone também entram. Você pode mudar de ideia ou excluir a conta quando quiser.",
             "Son datos de salud, y solo tú puedes verlos en la app. El pulso es opcional. También se incluyen las carreras que ya están en este iPhone. Puedes cambiar de opinión o eliminar la cuenta cuando quieras.")
    }
    public var heartInAccount: String { pick("Lagre puls i kontoen", "Store heart rate in the account", "Guardar batimentos na conta", "Guardar el pulso en la cuenta") }
    public var heartInAccountFooter: String {
        pick("Slår du av, slettes pulsen fra kontoen. Den blir liggende på denne iPhonen.",
             "Turning this off deletes heart rate from the account. It stays on this iPhone.",
             "Ao desativar, os batimentos são excluídos da conta. Eles continuam neste iPhone.",
             "Al desactivarlo, el pulso se elimina de la cuenta. Permanece en este iPhone.")
    }
    public var acceptAndContinue: String { pick("Godta og fortsett", "Accept and continue", "Aceitar e continuar", "Aceptar y continuar") }
    public var privacy: String { pick("Personvern", "Privacy", "Privacidade", "Privacidad") }
    public var syncNow: String { pick("Synkroniser nå", "Sync now", "Sincronizar agora", "Sincronizar ahora") }
    public func waitingToSync(_ count: Int) -> String {
        pick("\(count) venter på å bli lagret i kontoen", "\(count) waiting to be saved to the account",
             "\(count) aguardando para salvar na conta", "\(count) en espera de guardarse en la cuenta")
    }
    public var allSynced: String { pick("Alt er lagret i kontoen", "Everything is saved to the account", "Tudo está salvo na conta", "Todo está guardado en la cuenta") }
    public var deleteAccount: String { pick("Slett konto", "Delete account", "Excluir conta", "Eliminar cuenta") }
    public var deleteAccountInfo: String {
        pick("Kontoen og alt som er lagret i den, slettes for godt. Løpeturene på denne iPhonen og i Helse blir værende.",
             "The account and everything stored in it are permanently deleted. Runs on this iPhone and in Health remain.",
             "A conta e tudo o que está nela serão excluídos para sempre. As corridas neste iPhone e no app Saúde continuam.",
             "La cuenta y todo lo que contiene se eliminan para siempre. Las carreras de este iPhone y de Salud permanecen.")
    }

    public func message(for error: Error) -> String {
        switch error as? CloudError {
        case .noAccount:
            pick("Fant ingen konto med denne e-posten. Velg Opprett konto.", "No account with this email. Choose Sign up.",
                 "Não há conta com este e-mail. Escolha Criar conta.", "No hay ninguna cuenta con este correo. Elige Crear cuenta.")
        case .wrongCode:
            pick("Koden er feil eller utløpt.", "The code is wrong or has expired.",
                 "O código está errado ou expirou.", "El código es incorrecto o ha caducado.")
        case .tooManyAttempts:
            pick("For mange forsøk. Vent litt og prøv igjen.", "Too many attempts. Wait a moment and try again.",
                 "Muitas tentativas. Espere um pouco e tente de novo.", "Demasiados intentos. Espera un momento e inténtalo de nuevo.")
        case .signedOut:
            pick("Du er logget ut. Logg inn på nytt.", "You have been signed out. Sign in again.",
                 "Sua sessão terminou. Entre de novo.", "Se ha cerrado la sesión. Vuelve a iniciarla.")
        case .server, nil:
            pick("Fikk ikke kontakt. Prøv igjen senere.", "Could not connect. Try again later.",
                 "Não foi possível conectar. Tente mais tarde.", "No se pudo conectar. Inténtalo más tarde.")
        }
    }
}
