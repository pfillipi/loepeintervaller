export type Zone = "w" | "b" | "g" | "y" | "r";

export const ZONES: Record<
  Zone,
  { name: string; level: number; color: string; dark: boolean }
> = {
  r: { name: "Raskt løp", level: 5, color: "#f2332b", dark: false },
  y: { name: "Løp", level: 4, color: "#f7d533", dark: true },
  g: { name: "Rask gange", level: 3, color: "#3cb043", dark: false },
  b: { name: "Gange", level: 2, color: "#1f9cf0", dark: false },
  w: { name: "Hvile", level: 1, color: "#f4f6f8", dark: true },
};
export const ZONE_KEYS: Zone[] = ["r", "y", "g", "b", "w"];

export type Block = {
  run: number; // arbeid, sekunder
  rest: number; // restitusjon, sekunder
  reps: number;
  last: number | null; // siste restitusjon (null = samme som rest)
  z: Zone; // arbeidstempo
  rz: Zone; // restitusjonstempo
};

export type Track = { t: string; a: string; bpm: number | null; d: number };

export type Seg = {
  work: boolean;
  d: number;
  b: number;
  r: number;
  reps: number;
  z: Zone;
};

export const PRESET: Block[] = [
  { run: 240, rest: 0, reps: 1, last: null, z: "b", rz: "b" },
  { run: 120, rest: 60, reps: 5, last: null, z: "g", rz: "b" },
  { run: 90, rest: 45, reps: 5, last: null, z: "g", rz: "b" },
  { run: 60, rest: 30, reps: 5, last: 60, z: "y", rz: "b" },
  { run: 60, rest: 20, reps: 5, last: 60, z: "y", rz: "b" },
  { run: 45, rest: 10, reps: 5, last: 60, z: "r", rz: "b" },
  { run: 30, rest: 5, reps: 5, last: 60, z: "r", rz: "b" },
  { run: 240, rest: 0, reps: 1, last: null, z: "w", rz: "w" },
];

const T = (t: string, a: string, bpm: number, len: string): Track => ({
  t,
  a,
  bpm,
  d: mss(len),
});
export const TRACKS: Track[] = [
  T("Sweet Dreams", "Perfect Pitch", 136, "2:40"),
  T("Smells Like Teen Spirit", "Naeleck", 146, "2:40"),
  T("Cry For You - Techno Remix", "Consilium", 146, "2:22"),
  T("Shake It Off - Workout Remix", "Workout Music Tv", 160, "4:23"),
  T("Makeba - Ian Asher Remix", "Jain", 124, "2:05"),
  T("Manic Monday - 160 BPM Workout", "Workout Music", 160, "4:17"),
  T("Wake Me Up In Paris", "Anthony Keyrouz", 132, "2:16"),
  T("Firework - Workout Remix", "Workout Music Tv", 161, "4:12"),
  T("Last Night a DJ Saved My Life", "Groovezone", 126, "2:18"),
  T("Danger Zone - Workout Remix", "Workout Music Tv", 161, "4:38"),
  T("YEAH", "Dimitri Vegas & Like Mike", 146, "2:21"),
  T("Still They Ride", "Journey", 133, "3:50"),
  T("Wherever You Will Go", "The Calling", 113, "3:28"),
];

export function mss(v: string): number {
  const m = v.trim().match(/^(\d+):(\d{1,2})$/);
  return m ? +m[1] * 60 + +m[2] : Math.round(+v || 0);
}

export function fmt(s: number): string {
  s = Math.max(0, Math.ceil(s));
  return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
}

export function say(s: number): string {
  const m = Math.floor(s / 60),
    r = s % 60;
  return [
    m ? m + (m > 1 ? " minutter" : " minutt") : "",
    r ? r + " sekunder" : "",
  ]
    .filter(Boolean)
    .join(" og ");
}

export const lastOf = (b: Block) => (b.last == null ? b.rest : b.last);
export const durOf = (b: Block) =>
  (b.run + b.rest) * Math.max(1, b.reps) - b.rest + lastOf(b);

export function buildSegs(blocks: Block[]): Seg[] {
  const segs: Seg[] = [];
  blocks.forEach((b, bi) => {
    const reps = Math.max(1, b.reps || 1);
    for (let r = 1; r <= reps; r++) {
      if (b.run) segs.push({ work: true, d: b.run, b: bi, r, reps, z: b.z });
      const d = r === reps ? lastOf(b) : b.rest;
      if (d) segs.push({ work: false, d, b: bi, r, reps, z: b.rz });
    }
  });
  return segs;
}

export const total = (segs: Seg[]) => segs.reduce((a, s) => a + s.d, 0);
