# Supabase for Sone

Kontoen i iPhone-appen bruker Supabase til innlogging og lagring. Uten oppsettet under virker appen som før, men uten konto.

1. Lag et prosjekt på [supabase.com](https://supabase.com) med en region i EU.
2. Åpne **SQL Editor**, lim inn filen i `migrations/` og trykk **Run**.
3. Under **Authentication → Emails** må malene **Magic Link** og **Confirm signup** vise koden: `{{ .Token }}`. Uten den får brukeren en lenke i stedet.
4. Koble til egen SMTP, for eksempel Resend. Den innebygde e-posten sender bare til medlemmer av prosjektet.
5. Legg **Project URL** og **publishable key** i `native/App/Account/SupabaseConfig.swift`.

Legg aldri `secret`- eller `service_role`-nøkkelen i appen eller i repoet.

## Hva som beskytter dataene

- Row Level Security: hver bruker ser og endrer bare sine egne rader.
- Løpeturer kan ikke lagres før brukeren har samtykket.
- Databasen fjerner puls som sendes uten samtykke, og sletter den når samtykket trekkes.
- `delete_account()` sletter kontoen og alt som hører til.
