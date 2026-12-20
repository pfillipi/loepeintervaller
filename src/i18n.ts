import { getLocales } from "expo-localization";
import type { Zone } from "./data";

export type Lang = "nb" | "en" | "pt" | "es";

export const LANGS: { code: Lang; label: string }[] = [
  { code: "nb", label: "Norsk" },
  { code: "en", label: "English" },
  { code: "pt", label: "Português" },
  { code: "es", label: "Español" },
];

export const SPEECH_LANG: Record<Lang, string> = {
  nb: "nb-NO",
  en: "en-US",
  pt: "pt-BR",
  es: "es-ES",
};

/** Systemspråket hvis vi støtter det, ellers norsk. */
export function deviceLang(): Lang {
  try {
    const code = getLocales()[0]?.languageCode ?? "";
    if (code === "nb" || code === "no" || code === "nn") return "nb";
    if (code === "en" || code === "pt" || code === "es") return code;
  } catch {}
  return "nb";
}

export type Strings = {
  title: string;
  zones: Record<Zone, string>;
  ready: string;
  getReady: string;
  done: string;
  sessionDone: string;
  pressStart: string;
  start: string;
  pause: string;
  resume: string;
  back: string;
  skip: string;
  reset: string;
  beeps: string;
  voice: string;
  countdown: string;
  block: (n: number, of: number) => string;
  rep: (r: number, of: number) => string;
  first: string;
  next: string;
  inBlock: (n: number) => string;
  last: string;
  left: (a: string, of: string) => string;
  remaining: string;
  total: (t: string, blocks: number) => string;
  chartTitle: string;
  chartSub: string;
  steps: string;
  program: string;
  programHint: string;
  addBlock: string;
  loadPreset: string;
  work: string;
  recovery: string;
  reps: string;
  lastRecovery: string;
  workPace: string;
  recoveryPace: string;
  removeBlock: (n: number) => string;
  music: string;
  musicSummary: (songs: number, music: string, session: string) => string;
  fit: string;
  tooShort: (d: string) => string;
  tooLong: (d: string) => string;
  song: string;
  artist: string;
  length: string;
  addSong: string;
  musicHint: string;
  moveUp: (t: string) => string;
  remove: (t: string) => string;
  settings: string;
  language: string;
  appearance: string;
  themeAuto: string;
  themeLight: string;
  themeDark: string;
  // Talebeskjeder
  say: (sec: number) => string;
  vBlock: (n: number, zone: string, dur: string) => string;
  vNext: (zone: string, next: string, dur: string) => string;
  vGetReady: string;
  vDone: string;
};

const dur = (
  s: number,
  min: string,
  mins: string,
  secs: string,
  and: string,
) => {
  const m = Math.floor(s / 60),
    r = s % 60;
  return [m ? `${m} ${m > 1 ? mins : min}` : "", r ? `${r} ${secs}` : ""]
    .filter(Boolean)
    .join(` ${and} `);
};

const nb: Strings = {
  title: "Løpeintervaller",
  zones: { r: "Raskt løp", y: "Løp", g: "Rask gange", b: "Gange", w: "Hvile" },
  ready: "KLAR",
  getReady: "GJØR DEG KLAR",
  done: "FERDIG",
  sessionDone: "Økten er ferdig",
  pressStart: "Trykk Start",
  start: "Start",
  pause: "Pause",
  resume: "Fortsett",
  back: "◀ Tilbake",
  skip: "Hopp over ▶",
  reset: "Nullstill",
  beeps: "Pip",
  voice: "Talebeskjeder",
  countdown: "10 s nedtelling",
  block: (n, of) => `Blokk ${n} av ${of}`,
  rep: (r, of) => `rep ${r} av ${of}`,
  first: "Først",
  next: "Neste",
  inBlock: (n) => `(blokk ${n})`,
  last: "Siste!",
  left: (a, of) => `${a} igjen av ${of}`,
  remaining: "igjen",
  total: (t, b) => `Totalt ${t} · ${b} blokker`,
  chartTitle: "Treningsøkt",
  chartSub: "Høyere søyler er raskere. Bredden viser tid.",
  steps: "steg",
  program: "Program",
  programHint:
    "Tider i sekunder. Hver blokk gjentar arbeid + restitusjon. «Siste restitusjon» erstatter restitusjonen etter siste repetisjon (tomt = samme tid).",
  addBlock: "+ Legg til blokk",
  loadPreset: "Last inn standardøkt",
  work: "Arbeid (s)",
  recovery: "Restitusjon (s)",
  reps: "Repetisjoner",
  lastRecovery: "Siste restitusjon (s)",
  workPace: "Arbeidstempo",
  recoveryPace: "Restitusjonstempo",
  removeBlock: (n) => `Fjern blokk ${n}`,
  music: "Musikk",
  musicSummary: (n, m, s) => `${n} sanger · ${m} musikk til en økt på ${s}`,
  fit: "passer bra",
  tooShort: (d) => `${d} for kort: legg til en sang eller to`,
  tooLong: (d) => `${d} lengre enn økten`,
  song: "Sang",
  artist: "Artist",
  length: "Lengde 3:30",
  addSong: "+ Legg til sang",
  musicHint:
    "Start musikken og timeren samtidig, så viser timeren hvilken sang som skal spille.",
  moveUp: (t) => `Flytt ${t} opp`,
  remove: (t) => `Fjern ${t}`,
  settings: "Innstillinger",
  language: "Språk",
  appearance: "Utseende",
  themeAuto: "Følg systemet",
  themeLight: "Lys",
  themeDark: "Mørk",
  say: (s) => dur(s, "minutt", "minutter", "sekunder", "og"),
  vBlock: (n, z, d) => `Blokk ${n}. ${z}, ${d}`,
  vNext: (z, n, d) => `${z}. Neste: ${n} ${d}`,
  vGetReady: "Gjør deg klar",
  vDone: "Økten er ferdig. Bra jobba!",
};

const en: Strings = {
  title: "Run Intervals",
  zones: { r: "Fast run", y: "Run", g: "Fast walk", b: "Walk", w: "Rest" },
  ready: "READY",
  getReady: "GET READY",
  done: "DONE",
  sessionDone: "Session complete",
  pressStart: "Press Start",
  start: "Start",
  pause: "Pause",
  resume: "Resume",
  back: "◀ Back",
  skip: "Skip ▶",
  reset: "Reset",
  beeps: "Beeps",
  voice: "Voice cues",
  countdown: "10 s get-ready",
  block: (n, of) => `Block ${n} of ${of}`,
  rep: (r, of) => `rep ${r} of ${of}`,
  first: "First",
  next: "Next",
  inBlock: (n) => `(block ${n})`,
  last: "Last one!",
  left: (a, of) => `${a} left of ${of}`,
  remaining: "left",
  total: (t, b) => `Total ${t} · ${b} blocks`,
  chartTitle: "Workout",
  chartSub: "Taller bars are faster. Width shows time.",
  steps: "steps",
  program: "Program",
  programHint:
    "Times in seconds. Each block repeats work + recovery. “Last recovery” replaces the recovery after the final rep (empty = same time).",
  addBlock: "+ Add block",
  loadPreset: "Load default session",
  work: "Work (s)",
  recovery: "Recovery (s)",
  reps: "Reps",
  lastRecovery: "Last recovery (s)",
  workPace: "Work pace",
  recoveryPace: "Recovery pace",
  removeBlock: (n) => `Remove block ${n}`,
  music: "Music",
  musicSummary: (n, m, s) => `${n} songs · ${m} of music for a ${s} session`,
  fit: "a good fit",
  tooShort: (d) => `${d} short: add a song or two`,
  tooLong: (d) => `${d} longer than the session`,
  song: "Song",
  artist: "Artist",
  length: "Length 3:30",
  addSong: "+ Add song",
  musicHint:
    "Start the music and the timer at the same time, and the timer shows which song should be playing.",
  moveUp: (t) => `Move ${t} up`,
  remove: (t) => `Remove ${t}`,
  settings: "Settings",
  language: "Language",
  appearance: "Appearance",
  themeAuto: "Follow system",
  themeLight: "Light",
  themeDark: "Dark",
  say: (s) => dur(s, "minute", "minutes", "seconds", "and"),
  vBlock: (n, z, d) => `Block ${n}. ${z}, ${d}`,
  vNext: (z, n, d) => `${z}. Next: ${n} ${d}`,
  vGetReady: "Get ready",
  vDone: "Session complete. Great work!",
};

const pt: Strings = {
  title: "Intervalos de Corrida",
  zones: {
    r: "Corrida rápida",
    y: "Corrida",
    g: "Caminhada rápida",
    b: "Caminhada",
    w: "Descanso",
  },
  ready: "PRONTO",
  getReady: "PREPARE-SE",
  done: "FIM",
  sessionDone: "Treino concluído",
  pressStart: "Toque em Iniciar",
  start: "Iniciar",
  pause: "Pausar",
  resume: "Continuar",
  back: "◀ Voltar",
  skip: "Pular ▶",
  reset: "Reiniciar",
  beeps: "Bipes",
  voice: "Avisos de voz",
  countdown: "10 s de preparação",
  block: (n, of) => `Bloco ${n} de ${of}`,
  rep: (r, of) => `rep ${r} de ${of}`,
  first: "Primeiro",
  next: "Próximo",
  inBlock: (n) => `(bloco ${n})`,
  last: "Último!",
  left: (a, of) => `${a} restantes de ${of}`,
  remaining: "restantes",
  total: (t, b) => `Total ${t} · ${b} blocos`,
  chartTitle: "Treino",
  chartSub: "Barras mais altas são mais rápidas. A largura mostra o tempo.",
  steps: "etapas",
  program: "Programa",
  programHint:
    "Tempos em segundos. Cada bloco repete trabalho + recuperação. “Última recuperação” substitui a recuperação depois da última repetição (vazio = mesmo tempo).",
  addBlock: "+ Adicionar bloco",
  loadPreset: "Carregar treino padrão",
  work: "Trabalho (s)",
  recovery: "Recuperação (s)",
  reps: "Repetições",
  lastRecovery: "Última recuperação (s)",
  workPace: "Ritmo do trabalho",
  recoveryPace: "Ritmo da recuperação",
  removeBlock: (n) => `Remover bloco ${n}`,
  music: "Música",
  musicSummary: (n, m, s) =>
    `${n} músicas · ${m} de música para um treino de ${s}`,
  fit: "encaixa bem",
  tooShort: (d) => `faltam ${d}: adicione uma ou duas músicas`,
  tooLong: (d) => `${d} a mais que o treino`,
  song: "Música",
  artist: "Artista",
  length: "Duração 3:30",
  addSong: "+ Adicionar música",
  musicHint:
    "Comece a música e o timer ao mesmo tempo, e o timer mostra qual música deve estar tocando.",
  moveUp: (t) => `Mover ${t} para cima`,
  remove: (t) => `Remover ${t}`,
  settings: "Configurações",
  language: "Idioma",
  appearance: "Aparência",
  themeAuto: "Seguir o sistema",
  themeLight: "Claro",
  themeDark: "Escuro",
  say: (s) => dur(s, "minuto", "minutos", "segundos", "e"),
  vBlock: (n, z, d) => `Bloco ${n}. ${z}, ${d}`,
  vNext: (z, n, d) => `${z}. Próximo: ${n} ${d}`,
  vGetReady: "Prepare-se",
  vDone: "Treino concluído. Mandou bem!",
};

const es: Strings = {
  title: "Intervalos de Carrera",
  zones: {
    r: "Carrera rápida",
    y: "Carrera",
    g: "Caminata rápida",
    b: "Caminata",
    w: "Descanso",
  },
  ready: "LISTO",
  getReady: "PREPÁRATE",
  done: "FIN",
  sessionDone: "Sesión completada",
  pressStart: "Pulsa Iniciar",
  start: "Iniciar",
  pause: "Pausa",
  resume: "Reanudar",
  back: "◀ Atrás",
  skip: "Saltar ▶",
  reset: "Reiniciar",
  beeps: "Pitidos",
  voice: "Avisos de voz",
  countdown: "10 s de preparación",
  block: (n, of) => `Bloque ${n} de ${of}`,
  rep: (r, of) => `rep ${r} de ${of}`,
  first: "Primero",
  next: "Siguiente",
  inBlock: (n) => `(bloque ${n})`,
  last: "¡Último!",
  left: (a, of) => `${a} restantes de ${of}`,
  remaining: "restantes",
  total: (t, b) => `Total ${t} · ${b} bloques`,
  chartTitle: "Entrenamiento",
  chartSub: "Las barras más altas son más rápidas. El ancho muestra el tiempo.",
  steps: "pasos",
  program: "Programa",
  programHint:
    "Tiempos en segundos. Cada bloque repite trabajo + recuperación. «Última recuperación» sustituye la recuperación tras la última repetición (vacío = mismo tiempo).",
  addBlock: "+ Añadir bloque",
  loadPreset: "Cargar sesión predeterminada",
  work: "Trabajo (s)",
  recovery: "Recuperación (s)",
  reps: "Repeticiones",
  lastRecovery: "Última recuperación (s)",
  workPace: "Ritmo de trabajo",
  recoveryPace: "Ritmo de recuperación",
  removeBlock: (n) => `Quitar bloque ${n}`,
  music: "Música",
  musicSummary: (n, m, s) =>
    `${n} canciones · ${m} de música para una sesión de ${s}`,
  fit: "encaja bien",
  tooShort: (d) => `faltan ${d}: añade una o dos canciones`,
  tooLong: (d) => `${d} más que la sesión`,
  song: "Canción",
  artist: "Artista",
  length: "Duración 3:30",
  addSong: "+ Añadir canción",
  musicHint:
    "Inicia la música y el temporizador a la vez, y el temporizador muestra qué canción debería sonar.",
  moveUp: (t) => `Subir ${t}`,
  remove: (t) => `Quitar ${t}`,
  settings: "Ajustes",
  language: "Idioma",
  appearance: "Apariencia",
  themeAuto: "Seguir el sistema",
  themeLight: "Claro",
  themeDark: "Oscuro",
  say: (s) => dur(s, "minuto", "minutos", "segundos", "y"),
  vBlock: (n, z, d) => `Bloque ${n}. ${z}, ${d}`,
  vNext: (z, n, d) => `${z}. Siguiente: ${n} ${d}`,
  vGetReady: "Prepárate",
  vDone: "Sesión completada. ¡Buen trabajo!",
};

export const STRINGS: Record<Lang, Strings> = { nb, en, pt, es };
