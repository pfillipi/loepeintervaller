import Foundation

/// Adressen og den offentlige nøkkelen til Supabase-prosjektet. Begge er ment å ligge
/// i appen: det er reglene i databasen som beskytter dataene. Legg aldri inn
/// `secret`- eller `service_role`-nøkkelen her.
///
/// Er de tomme, skjules alt om konto.
enum SupabaseConfig {
    static let url = ""
    static let publishableKey = ""

    static var isReady: Bool { URL(string: url)?.host != nil && !publishableKey.isEmpty }
}
