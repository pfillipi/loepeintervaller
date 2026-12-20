# Løpeintervaller

Intervalltimer for løpetrening i gruppetimer på treningssenteret, laget med React Native og Expo.

- Fem intensitetsnivåer: Hvile (hvit), Gange (blå), Rask gange (grønn), Løp (gul) og Raskt løp (rød)
- Diagram over økten der raskere nivåer har høyere søyler, og tid brukt på hvert nivå
- Redigerbart program med blokker for arbeid, restitusjon, repetisjoner og tempo
- Musikkliste med BPM som viser hvilken sang som skal spille
- Pip og talebeskjeder på norsk, og skjermen holdes på under økten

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

## Senere: TestFlight

Krever Apple Developer-konto (99 USD per år). Deretter:
```
npx eas-cli@latest build --platform ios
npx eas-cli@latest submit --platform ios
```
