# Løpeintervaller

Timer de intervalos de corrida para aulas na academia, feito em React Native + Expo.

- 5 níveis: Hvile (branco), Gange (azul), Rask gange (verde), Løp (amarelo), Raskt løp (vermelho)
- Gráfico da sessão, com barras mais altas para os níveis mais rápidos
- Programa editável (blocos com trabalho, restituição, repetições e ritmo)
- Lista de músicas com BPM, mostrando qual música deve estar tocando
- Bipes e avisos falados em norueguês; a tela fica acesa durante o treino

## Testar no iPhone sem conta de desenvolvedor (Expo Go)

1. Instale o **Node.js** (versão LTS) no computador: https://nodejs.org
2. Instale o **Expo Go** no iPhone, pela App Store.
3. No terminal, dentro desta pasta:
   ```
   npm install
   npx expo start
   ```
4. Leia o QR code que aparece no terminal com a **Câmera** do iPhone e toque em "Abrir no Expo Go".

O iPhone e o computador precisam estar na mesma rede Wi-Fi. Se não estiverem, use `npx expo start --tunnel`.

Ao salvar uma mudança no código, o app atualiza no iPhone na hora.

## Dicas

- **Voz em norueguês:** Ajustes → Acessibilidade → Conteúdo Falado → Vozes → Norsk (baixe uma voz).
- **Música:** toque a música em outro app; o timer toca os bipes por cima.
- **No Expo Go**, o timer precisa ficar aberto na tela. Se você bloquear o iPhone, ao voltar ele recupera o tempo e pula para a etapa certa.

## Versão web na Vercel

O projeto já tem um `vercel.json`. Na Vercel: **Add New → Project → Import** o repositório `loepeintervaller` e clique em **Deploy**. A cada push no `main`, a Vercel publica a nova versão.

Para testar a versão web no computador: `npx expo start --web`.

No iPhone, abra o endereço da Vercel no Safari e use **Compartilhar → Adicionar à Tela de Início**.

## Mais tarde: TestFlight

Exige a conta Apple Developer (US$ 99 por ano). Depois é só:
```
npm install -g eas-cli
eas build --platform ios
eas submit --platform ios
```
