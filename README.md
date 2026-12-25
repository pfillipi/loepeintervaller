# Løpeintervaller

Intervalltimer for løpetrening i gruppetimer på treningssenteret, laget med React Native og Expo.

- Fem intensitetsnivåer: Hvile (hvit), Gange (blå), Rask gange (grønn), Løp (gul) og Raskt løp (rød)
- Diagram over økten der raskere nivåer har høyere søyler, og tid brukt på hvert nivå
- Redigerbart program med blokker for arbeid, restitusjon, repetisjoner og tempo
- Musikkliste med BPM som viser hvilken sang som skal spille
- Pip og talebeskjeder på norsk, og skjermen holdes på under økten
- Fire språk: norsk, engelsk, portugisisk og spansk (tekst og talebeskjeder)
- Lyst og mørkt utseende som følger systemet (dag/natt), eller valgt manuelt

## Om prosjektet

Løpeintervaller er en intervalltimer laget for løpetrening på tredemølle i gruppetimer på treningssenteret. Appen er utviklet i Norge og tar utgangspunkt i hvordan slike timer faktisk gjennomføres: korte og lange drag med pauser imellom, der intensiteten øker gjennom økten.

### Mål

- **Enkel å følge midt i økten:** store tall og tydelige farger som viser hva du skal gjøre nå, og hva som kommer etterpå.
- **Intensitet du ser med en gang:** fem nivåer fra hvile til raskt løp, fra hvit, blå, grønn og gul til rød, og et diagram som viser hele økten.
- **Hold fokus på løpingen:** pip og talebeskjeder på norsk forteller når du skal bytte tempo, så du slipper å se på skjermen.
- **Musikk som passer til intervallene:** en spilleliste med BPM viser hvilken sang som skal spille i hver del av økten.
- **Fleksibelt program:** lag og endre dine egne økter med blokker, repetisjoner og tempo.
- **Tilgjengelig overalt:** som app på iPhone og som nettside, fra samme kode.

### Teknologi og kvalitet

Bygget med React Native og Expo. Koden holdes ryddig med ESLint, Prettier og TypeScript, og alle endringer går gjennom pull requests: `development` → `review` → `main`.

## Test på iPhone uten utviklerkonto (Expo Go)

1. Installer **Node.js** (LTS-versjon) på datamaskinen: https://nodejs.org
2. Installer **Expo Go** på iPhone fra App Store.
3. Kjør dette i terminalen, i prosjektmappen:
   ```
   npm install
   npx expo start
   ```
4. Skann QR-koden i terminalen med **Kamera**-appen på iPhone, og trykk «Åpne i Expo Go».

iPhone og datamaskinen må være på samme Wi-Fi-nett. Hvis ikke, bruk `npx expo start --tunnel`.

Når du lagrer en endring i koden, oppdateres appen på iPhone med en gang.

## Sone: native iPhone-app (Swift)

Mappen `native/` inneholder **Sone**, en egen iPhone-app i Swift. Den teller ned i **Dynamic Island** og på låst skjerm, og piper og snakker oppå musikken også når iPhone er låst. Programmet, lydene, fargene og språkene er de samme som i Expo-versjonen, som fortsatt brukes til nettsiden.

- **Side 1:** programmet, tempo i minutter per kilometer og distanse
- **Side 2:** puls, pulssone, tid i sonen og snittpuls

Tempo og distanse kommer fra Helse. iPhone må være på kroppen for å måle distanse: ligger den på tredemøllen, står tempoet stille. Puls krever hodetelefoner eller et pulsbelte som måler puls. Pulssonene er de samme som på Apple Watch fra iOS 27.

Løpeturene samles i en historikk på telefonen. Med en valgfri konto kan de også ses på andre enheter. Kontoen må settes opp først, se [`supabase/README.md`](supabase/README.md).

Du trenger en Mac med Xcode 27 og en iPhone med iOS 26 eller nyere. En gratis Apple-konto er nok.

Første gang du starter en økt, spør iPhone om tilgang til Helse. Uten tilgang til treningsøkter fortsetter pipene, men nedtellingen i øya stopper ved neste stegbytte. Ferdige økter lagres i Helse. Avslutter du før tiden, velger du selv om økten skal lagres.

1. Åpne `native/Loepeintervaller.xcodeproj` i Xcode.
2. Legg til Apple-kontoen din under **Xcode → Settings → Accounts**.
3. Velg prosjektet øverst til venstre, og deretter **Signing & Capabilities**. Velg ditt **Team** for begge målene: `Loepeintervaller` og `LoepeintervallerLiveActivity`.
4. Koble til iPhone med kabel, og slå på **Innstillinger → Personvern og sikkerhet → Utviklermodus**.
5. Velg iPhone øverst i Xcode og trykk **Run** (⌘R).
6. Første gang: godkjenn deg selv på iPhone under **Innstillinger → Generelt → VPN og enhetsadministrering**.

Sier Xcode at `no.loepeintervaller.app` er opptatt, bytter du til din egen **Bundle Identifier** på begge målene. Den andre må være lik den første, pluss `.liveactivity`.

Med gratis konto må appen installeres på nytt fra Xcode etter 7 dager.

| Mappe                  | Innhold                                              |
| ---------------------- | ---------------------------------------------------- |
| `native/LoepeKit/`     | Timer, program og tekster, med tester (`swift test`) |
| `native/App/`          | Skjermbilder, lyd og styring av økten                |
| `native/LiveActivity/` | Visningen i Dynamic Island og på låst skjerm         |
| `assets/sounds/`       | Pipene, delt med Expo-versjonen                      |

## Nettversjon på Vercel

Prosjektet har allerede en `vercel.json`. Gå til Vercel og velg **Add New → Project**, importer repoet `loepeintervaller` og trykk **Deploy**. Hver gang du pusher til `main`, publiserer Vercel den nye versjonen.

Slik tester du nettversjonen lokalt: `npx expo start --web`.

På iPhone åpner du Vercel-adressen i Safari og velger **Del → Legg til på Hjem-skjerm**.

## Tips

- **Norsk stemme:** Innstillinger → Tilgjengelighet → Opplest innhold → Stemmer → Norsk (last ned en stemme).
- **Musikk:** spill musikken i en annen app; timeren spiller pipene over musikken.
- **I Expo Go** må timeren være åpen på skjermen. Hvis du låser iPhone, tar timeren igjen tiden når du kommer tilbake, og hopper til riktig steg.
- **I nettversjonen** slår iPhone av pipene når lydløs-modus er på. Stemmen og timeren fungerer som vanlig.

## Arbeidsflyt og kodekvalitet

Endringer går alltid gjennom pull requests i denne rekkefølgen:

```
development → review → main
```

- Alt arbeid gjøres i `development`.
- PR fra `development` til `review` for gjennomgang.
- PR fra `review` til `main` for produksjon (Vercel publiserer `main`).

Hver PR må bestå disse sjekkene i GitHub Actions: **ESLint**, **Prettier**, **TypeScript** og **Branch flow** (som stopper PR-er som hopper over et steg). Endringer i `native/` blir i tillegg testet og bygget med Xcode (**iOS**).

Lokalt kjører **Husky** og **lint-staged** ESLint og Prettier på filene før hver commit.

| Kommando               | Hva den gjør                |
| ---------------------- | --------------------------- |
| `npm run lint`         | Kjør ESLint                 |
| `npm run lint:fix`     | Rett ESLint-feil automatisk |
| `npm run format`       | Formater alt med Prettier   |
| `npm run format:check` | Sjekk formatering           |
| `npm run typecheck`    | Sjekk TypeScript            |

## Senere: TestFlight

Krever Apple Developer-konto (99 USD per år). Deretter:

```
npx eas-cli@latest build --platform ios
npx eas-cli@latest submit --platform ios
```
