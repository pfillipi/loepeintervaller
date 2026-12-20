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

Hver PR må bestå disse sjekkene i GitHub Actions: **ESLint**, **Prettier**, **TypeScript** og **Branch flow** (som stopper PR-er som hopper over et steg).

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
