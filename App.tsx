import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  Pressable,
  ScrollView,
  StyleSheet,
  Switch,
  Text,
  TextInput,
  View,
} from "react-native";
import { SafeAreaProvider, SafeAreaView } from "react-native-safe-area-context";
import { StatusBar } from "expo-status-bar";
import AsyncStorage from "@react-native-async-storage/async-storage";
import { activateKeepAwakeAsync, deactivateKeepAwake } from "expo-keep-awake";
import {
  Block,
  PRESET,
  Seg,
  Track,
  TRACKS,
  ZONES,
  ZONE_KEYS,
  Zone,
  buildSegs,
  durOf,
  fmt,
  mss,
  say,
  total,
} from "./src/data";
import {
  beepDone,
  beepTick,
  beepZone,
  initSound,
  speak,
  stopSpeech,
} from "./src/sound";

const K_BLOCKS = "loep.blocks.v1";
const K_TRACKS = "loep.tracks.v1";
const K_OPTS = "loep.opts.v1";

export default function App() {
  return (
    <SafeAreaProvider>
      <StatusBar style="dark" />
      <Main />
    </SafeAreaProvider>
  );
}

function Main() {
  const [blocks, setBlocks] = useState<Block[]>(PRESET);
  const [tracks, setTracks] = useState<Track[]>(TRACKS);
  const [opts, setOpts] = useState({ beep: true, voice: true, pre: true });
  const [loaded, setLoaded] = useState(false);

  // --- lagring ---
  useEffect(() => {
    (async () => {
      try {
        const [b, t, o] = await Promise.all(
          [K_BLOCKS, K_TRACKS, K_OPTS].map((k) => AsyncStorage.getItem(k)),
        );
        if (b) setBlocks(JSON.parse(b));
        if (t) setTracks(JSON.parse(t));
        if (o) setOpts(JSON.parse(o));
      } catch {}
      setLoaded(true);
    })();
    initSound();
  }, []);
  useEffect(() => {
    if (loaded)
      AsyncStorage.setItem(K_BLOCKS, JSON.stringify(blocks)).catch(() => {});
  }, [blocks, loaded]);
  useEffect(() => {
    if (loaded)
      AsyncStorage.setItem(K_TRACKS, JSON.stringify(tracks)).catch(() => {});
  }, [tracks, loaded]);
  useEffect(() => {
    if (loaded)
      AsyncStorage.setItem(K_OPTS, JSON.stringify(opts)).catch(() => {});
  }, [opts, loaded]);

  // --- timer ---
  const draft = useMemo(() => buildSegs(blocks), [blocks]);
  const [plan, setPlan] = useState<Seg[] | null>(null); // fryst plan mens økten pågår
  const segs = plan ?? draft;
  const [idx, setIdx] = useState(-1); // -1 klar, -2 nedtelling, >= segs.length ferdig
  const [left, setLeft] = useState(0);
  const [running, setRunning] = useState(false);
  const st = useRef({
    idx: -1,
    endAt: 0,
    left: 0,
    lastBeep: -1,
    plan: [] as Seg[],
  });
  const awake = useRef(false);
  const optsRef = useRef(opts);
  useEffect(() => {
    optsRef.current = opts;
  }, [opts]);

  const sync = () => {
    setIdx(st.current.idx);
    setLeft(st.current.left);
  };

  const cue = (i: number) => {
    const p = st.current.plan,
      s = p[i],
      o = optsRef.current;
    if (!s) return;
    if (o.beep) beepZone(s.z);
    if (!o.voice) return;
    let txt = ZONES[s.z].name;
    if (s.work && s.r === 1)
      txt = `Blokk ${s.b + 1}. ${ZONES[s.z].name}, ${say(s.d)}`;
    const n = p[i + 1];
    if (!s.work && s.r === s.reps && n)
      txt = `${ZONES[s.z].name}. Neste: ${ZONES[n.z].name.toLowerCase()} ${say(n.d)}`;
    speak(txt);
  };

  const finish = useCallback(() => {
    const c = st.current;
    c.idx = c.plan.length;
    c.left = 0;
    setRunning(false);
    if (optsRef.current.beep) beepDone();
    if (optsRef.current.voice) speak("Økten er ferdig. Bra jobba!");
    sync();
  }, []);

  const goTo = useCallback(
    (i: number, from = Date.now()) => {
      const c = st.current;
      if (i >= c.plan.length) {
        finish();
        return;
      }
      c.idx = i;
      c.left = c.plan[i].d;
      c.endAt = from + c.left * 1000;
      c.lastBeep = -1;
      cue(i);
      sync();
    },
    [finish],
  );

  const tick = useCallback(() => {
    const c = st.current,
      now = Date.now();
    c.left = (c.endAt - now) / 1000;
    // tar igjen tapt tid (f.eks. etter at skjermen har vært låst)
    while (c.left <= 0) {
      const next = c.idx === -2 ? 0 : c.idx + 1;
      if (next >= c.plan.length) {
        finish();
        return;
      }
      const end = c.endAt;
      c.idx = next;
      c.endAt = end + c.plan[next].d * 1000;
      c.left = (c.endAt - now) / 1000;
      c.lastBeep = -1;
      if (c.left > 0) cue(next);
    }
    const sec = Math.ceil(c.left);
    if (sec >= 1 && sec <= 3 && sec !== c.lastBeep) {
      c.lastBeep = sec;
      if (optsRef.current.beep) beepTick();
    }
    sync();
  }, [finish]);

  useEffect(() => {
    if (!running) {
      if (awake.current) {
        awake.current = false;
        try {
          Promise.resolve(deactivateKeepAwake("timer")).catch(() => {});
        } catch {}
      }
      return;
    }
    awake.current = true;
    activateKeepAwakeAsync("timer").catch(() => {});
    const h = setInterval(tick, 200);
    return () => clearInterval(h);
  }, [running, tick]);

  const onStart = () => {
    initSound();
    const c = st.current;
    if (running) {
      c.left = Math.max(0, (c.endAt - Date.now()) / 1000);
      setRunning(false);
      sync();
      return;
    }
    if (c.idx === -1 || c.idx >= c.plan.length) {
      c.plan = draft;
      setPlan(draft);
      if (opts.pre) {
        c.idx = -2;
        c.left = 10;
        c.endAt = Date.now() + 10000;
        c.lastBeep = -1;
        if (opts.voice) speak("Gjør deg klar");
        sync();
      } else goTo(0);
    } else c.endAt = Date.now() + c.left * 1000;
    setRunning(true);
  };
  const onSkip = () => {
    const c = st.current;
    if (c.idx === -1) {
      c.plan = draft;
      setPlan(draft);
    }
    goTo(Math.max(0, c.idx + 1));
  };
  const onBack = () => {
    const c = st.current;
    if (c.idx >= 0) goTo(Math.max(0, c.idx - 1));
  };
  const onReset = () => {
    const c = st.current;
    setRunning(false);
    stopSpeech();
    c.idx = -1;
    c.left = 0;
    c.plan = [];
    setPlan(null);
    sync();
  };

  // --- utledet ---
  const sum = total(segs);
  const done =
    idx < 0
      ? 0
      : idx >= segs.length
        ? sum
        : segs.slice(0, idx).reduce((a, s) => a + s.d, 0) +
          (segs[idx].d - Math.max(0, left));
  const cur = idx >= 0 ? segs[idx] : undefined;
  const nxt = idx >= 0 ? segs[idx + 1] : undefined;

  const starts = useMemo(
    () => tracks.map((_, i) => tracks.slice(0, i).reduce((a, t) => a + t.d, 0)),
    [tracks],
  );
  const musicLen = tracks.reduce((a, t) => a + t.d, 0);
  const songI =
    idx >= 0 && idx < segs.length
      ? tracks.findIndex((t, i) => done >= starts[i] && done < starts[i] + t.d)
      : -1;
  const song = songI >= 0 ? tracks[songI] : undefined;

  let phase = "KLAR",
    big = fmt(segs[0]?.d ?? 0),
    meta = `Blokk 1 av ${blocks.length}`,
    next = "Trykk Start";
  let bg = "#2a303b",
    dark = false;
  if (idx === -2) {
    phase = "GJØR DEG KLAR";
    big = fmt(left);
    meta = segs[0]
      ? `Først: ${ZONES[segs[0].z].name.toLowerCase()} ${fmt(segs[0].d)}`
      : "";
    next = "";
    bg = ZONES.w.color;
    dark = true;
  } else if (idx >= segs.length) {
    phase = "FERDIG";
    big = "0:00";
    meta = "Økten er ferdig";
    next = "";
    bg = "#0f766e";
  } else if (cur) {
    phase = ZONES[cur.z].name.toUpperCase();
    big = fmt(left);
    bg = ZONES[cur.z].color;
    dark = ZONES[cur.z].dark;
    meta =
      `Blokk ${cur.b + 1} av ${new Set(segs.map((s) => s.b)).size}` +
      (cur.reps > 1 ? ` · rep ${cur.r} av ${cur.reps}` : "");
    next = nxt
      ? `Neste: ${ZONES[nxt.z].name.toLowerCase()} ${fmt(nxt.d)}` +
        (nxt.b !== cur.b ? ` (blokk ${nxt.b + 1})` : "")
      : "Siste!";
  }
  const fg = dark ? "#111" : "#fff";

  return (
    <SafeAreaView style={s.safe} edges={["top", "left", "right"]}>
      <ScrollView
        contentContainerStyle={s.page}
        keyboardShouldPersistTaps="handled"
      >
        <Text style={s.h1}>Løpeintervaller</Text>
        <Text style={s.mute}>
          {idx >= 0 && idx < segs.length
            ? `${fmt(sum - done)} igjen av ${fmt(sum)}`
            : `Totalt ${fmt(sum)} · ${blocks.length} blokker`}
        </Text>

        {/* Timer */}
        <View style={[s.panel, { backgroundColor: bg }]}>
          <Text style={[s.phase, { color: fg }]}>{phase}</Text>
          <Text
            style={[s.big, { color: fg }]}
            adjustsFontSizeToFit
            numberOfLines={1}
          >
            {big}
          </Text>
          <Text style={[s.meta, { color: fg }]}>{meta}</Text>
          {!!next && <Text style={[s.next, { color: fg }]}>{next}</Text>}
          {!!song && (
            <Text style={[s.next, { color: fg }]}>
              ♪ {song.t}
              {song.a ? ` – ${song.a}` : ""} ·{" "}
              {fmt(starts[songI] + song.d - done)} igjen
            </Text>
          )}
          <View
            style={[
              s.bar,
              {
                backgroundColor: dark
                  ? "rgba(0,0,0,.15)"
                  : "rgba(255,255,255,.3)",
              },
            ]}
          >
            <View
              style={{
                width: `${sum ? (done / sum) * 100 : 0}%`,
                height: "100%",
                backgroundColor: fg,
                borderRadius: 6,
              }}
            />
          </View>
        </View>

        <View style={s.ctl}>
          <Btn label="◀ Tilbake" onPress={onBack} />
          <Btn
            label={
              running
                ? "Pause"
                : idx === -1 || idx >= segs.length
                  ? "Start"
                  : "Fortsett"
            }
            onPress={onStart}
            main
          />
          <Btn label="Hopp over ▶" onPress={onSkip} />
        </View>
        <View style={s.ctl}>
          <Btn label="Nullstill" onPress={onReset} />
        </View>

        <View style={s.opts}>
          <Toggle
            label="Pip"
            value={opts.beep}
            onChange={(v) => setOpts({ ...opts, beep: v })}
          />
          <Toggle
            label="Talebeskjeder"
            value={opts.voice}
            onChange={(v) => setOpts({ ...opts, voice: v })}
          />
          <Toggle
            label="10 s nedtelling"
            value={opts.pre}
            onChange={(v) => setOpts({ ...opts, pre: v })}
          />
        </View>

        <Chart
          segs={segs}
          idx={idx}
          tracks={tracks}
          starts={starts}
          songI={songI}
        />

        <Text style={s.h2}>Program</Text>
        <Text style={s.hint}>
          Tider i sekunder. Hver blokk gjentar arbeid + restitusjon. «Siste
          restitusjon» erstatter restitusjonen etter siste repetisjon (tomt =
          samme tid).
        </Text>
        {blocks.map((b, i) => (
          <BlockCard
            key={i}
            i={i}
            b={b}
            onChange={(nb) =>
              setBlocks(blocks.map((x, j) => (j === i ? nb : x)))
            }
            onDelete={() => setBlocks(blocks.filter((_, j) => j !== i))}
          />
        ))}
        <View style={s.row}>
          <Btn
            label="+ Legg til blokk"
            onPress={() =>
              setBlocks([
                ...blocks,
                { run: 60, rest: 30, reps: 5, last: null, z: "y", rz: "b" },
              ])
            }
          />
          <Btn label="Last inn standardøkt" onPress={() => setBlocks(PRESET)} />
        </View>

        <Music
          tracks={tracks}
          setTracks={setTracks}
          starts={starts}
          songI={songI}
          sum={sum}
          musicLen={musicLen}
        />
        <View style={{ height: 40 }} />
      </ScrollView>
    </SafeAreaView>
  );
}

// ---------- komponenter ----------

function Btn({
  label,
  onPress,
  main,
}: {
  label: string;
  onPress: () => void;
  main?: boolean;
}) {
  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [
        s.btn,
        main && s.btnMain,
        pressed && { opacity: 0.7 },
      ]}
      accessibilityRole="button"
    >
      <Text style={[s.btnTxt, main && { color: "#fff", fontSize: 18 }]}>
        {label}
      </Text>
    </Pressable>
  );
}

function Toggle({
  label,
  value,
  onChange,
}: {
  label: string;
  value: boolean;
  onChange: (v: boolean) => void;
}) {
  return (
    <View style={s.toggle}>
      <Switch value={value} onValueChange={onChange} />
      <Text style={s.mute}>{label}</Text>
    </View>
  );
}

function Chart({
  segs,
  idx,
  tracks,
  starts,
  songI,
}: {
  segs: Seg[];
  idx: number;
  tracks: Track[];
  starts: number[];
  songI: number;
}) {
  const sum = total(segs) || 1;
  const per: Partial<Record<Zone, number>> = {};
  segs.forEach((x) => (per[x.z] = (per[x.z] ?? 0) + x.d));
  const mx = Math.max(1, ...Object.values(per).map(Number));
  return (
    <View style={s.chart}>
      <Text style={s.chartH}>Treningsøkt</Text>
      <Text style={s.chartSub}>
        Høyere søyler er raskere. Bredden viser tid.
      </Text>
      <View style={s.plot}>
        <View style={s.levels}>
          {ZONE_KEYS.map((k) => (
            <View
              key={k}
              style={[s.dot, { backgroundColor: ZONES[k].color }]}
            />
          ))}
        </View>
        <View style={s.bars}>
          {segs.map((x, i) => (
            <View
              key={i}
              style={{
                flex: x.d,
                height: `${ZONES[x.z].level * 20}%`,
                backgroundColor: ZONES[x.z].color,
                opacity: idx >= 0 && i < idx ? 0.35 : 1,
                borderRightWidth: 1,
                borderColor: "#25282d",
                ...(i === idx ? { borderWidth: 2, borderColor: "#fff" } : null),
              }}
            />
          ))}
        </View>
      </View>
      <View style={s.musRow}>
        <Text style={s.note}>♪</Text>
        <View style={s.mus}>
          {tracks.map((t, i) =>
            starts[i] < sum ? (
              <View
                key={i}
                style={{
                  width: `${(Math.min(t.d, sum - starts[i]) / sum) * 100}%`,
                  backgroundColor: i === songI ? "#1ed760" : "#cfd5dc",
                  opacity: songI >= 0 && i < songI ? 0.4 : 1,
                  borderRightWidth: 1,
                  borderColor: "#25282d",
                  justifyContent: "center",
                  paddingHorizontal: 3,
                }}
              >
                <Text numberOfLines={1} style={{ fontSize: 10, color: "#111" }}>
                  {t.t}
                </Text>
              </View>
            ) : null,
          )}
        </View>
      </View>
      <Text style={s.stats}>
        ⏱ {fmt(total(segs))} {segs.length} steg
      </Text>
      {ZONE_KEYS.map((k) => (
        <View key={k} style={s.zt}>
          <View style={s.ztName}>
            <View style={[s.dot, { backgroundColor: ZONES[k].color }]} />
            <Text style={{ color: "#dfe3e8" }}>{ZONES[k].name}</Text>
          </View>
          <View style={s.ztTrack}>
            <View
              style={{
                width: `${((per[k] ?? 0) / mx) * 100}%`,
                height: "100%",
                borderRadius: 8,
                backgroundColor: ZONES[k].color,
              }}
            />
          </View>
          <Text style={s.ztTime}>{fmt(per[k] ?? 0)}</Text>
        </View>
      ))}
    </View>
  );
}

function Num({
  label,
  value,
  onChange,
  placeholder,
}: {
  label: string;
  value: number | null;
  onChange: (v: number | null) => void;
  placeholder?: string;
}) {
  return (
    <View style={s.field}>
      <Text style={s.label}>{label}</Text>
      <TextInput
        style={s.input}
        keyboardType="number-pad"
        value={value == null ? "" : String(value)}
        placeholder={placeholder}
        onChangeText={(t) =>
          onChange(t.trim() === "" ? null : Math.max(0, parseInt(t, 10) || 0))
        }
      />
    </View>
  );
}

function ZonePick({
  label,
  value,
  onChange,
}: {
  label: string;
  value: Zone;
  onChange: (z: Zone) => void;
}) {
  return (
    <View style={s.fieldWide}>
      <Text style={s.label}>
        {label}: {ZONES[value].name}
      </Text>
      <View style={s.chips}>
        {ZONE_KEYS.map((k) => (
          <Pressable
            key={k}
            onPress={() => onChange(k)}
            accessibilityLabel={ZONES[k].name}
            style={[
              s.chip,
              { backgroundColor: ZONES[k].color },
              value === k && s.chipOn,
            ]}
          />
        ))}
      </View>
    </View>
  );
}

function BlockCard({
  i,
  b,
  onChange,
  onDelete,
}: {
  i: number;
  b: Block;
  onChange: (b: Block) => void;
  onDelete: () => void;
}) {
  const set = (p: Partial<Block>) => onChange({ ...b, ...p });
  return (
    <View
      style={[
        s.card,
        { borderLeftColor: b.z === "w" ? "#c9ced6" : ZONES[b.z].color },
      ]}
    >
      <View style={s.cardHead}>
        <Text style={s.cardN}>{i + 1}</Text>
        <Text style={[s.mute, { flex: 1 }]}>
          {fmt(b.run)} {ZONES[b.z].name.toLowerCase()}
          {b.rest
            ? ` / ${fmt(b.rest)} ${ZONES[b.rz].name.toLowerCase()}`
            : ""}{" "}
          × {Math.max(1, b.reps)} = {fmt(durOf(b))}
        </Text>
        <Pressable
          onPress={onDelete}
          style={s.x}
          accessibilityLabel={`Fjern blokk ${i + 1}`}
        >
          <Text style={s.btnTxt}>✕</Text>
        </Pressable>
      </View>
      <View style={s.fields}>
        <Num
          label="Arbeid (s)"
          value={b.run}
          onChange={(v) => set({ run: v ?? 0 })}
        />
        <Num
          label="Restitusjon (s)"
          value={b.rest}
          onChange={(v) => set({ rest: v ?? 0 })}
        />
        <Num
          label="Repetisjoner"
          value={b.reps}
          onChange={(v) => set({ reps: Math.max(1, v ?? 1) })}
        />
        <Num
          label="Siste restitusjon (s)"
          value={b.last}
          placeholder={String(b.rest)}
          onChange={(v) => set({ last: v })}
        />
        <ZonePick
          label="Arbeidstempo"
          value={b.z}
          onChange={(z) => set({ z })}
        />
        <ZonePick
          label="Restitusjonstempo"
          value={b.rz}
          onChange={(rz) => set({ rz })}
        />
      </View>
    </View>
  );
}

function Music({
  tracks,
  setTracks,
  starts,
  songI,
  sum,
  musicLen,
}: {
  tracks: Track[];
  setTracks: (t: Track[]) => void;
  starts: number[];
  songI: number;
  sum: number;
  musicLen: number;
}) {
  const [t, setT] = useState(""),
    [a, setA] = useState(""),
    [bpm, setBpm] = useState(""),
    [len, setLen] = useState("");
  const diff = musicLen - sum;
  const add = () => {
    const d = mss(len);
    if (!t.trim() || !d) return;
    setTracks([
      ...tracks,
      { t: t.trim(), a: a.trim(), bpm: parseInt(bpm, 10) || null, d },
    ]);
    setT("");
    setA("");
    setBpm("");
    setLen("");
  };
  const up = (i: number) => {
    if (i < 1) return;
    const n = [...tracks];
    [n[i - 1], n[i]] = [n[i], n[i - 1]];
    setTracks(n);
  };
  return (
    <View>
      <Text style={s.h2}>Musikk</Text>
      <Text style={s.hint}>
        {tracks.length} sanger · {fmt(musicLen)} musikk til en økt på {fmt(sum)}{" "}
        ·{" "}
        {Math.abs(diff) < 30
          ? "passer bra"
          : diff < 0
            ? `${fmt(-diff)} for kort: legg til en sang eller to`
            : `${fmt(diff)} lengre enn økten`}
      </Text>
      {tracks.map((x, i) => (
        <View key={i} style={[s.trk, i === songI && s.trkOn]}>
          <Text style={[s.mute, { width: 24 }]}>{i + 1}</Text>
          <View style={{ flex: 1 }}>
            <Text style={{ fontSize: 15 }}>{x.t}</Text>
            <Text style={[s.mute, { fontSize: 13 }]}>
              {x.a}
              {x.bpm ? ` · ${x.bpm} BPM` : ""} · @{fmt(starts[i])}
            </Text>
          </View>
          <Text style={{ fontWeight: "600", width: 44, textAlign: "right" }}>
            {fmt(x.d)}
          </Text>
          <Pressable
            onPress={() => up(i)}
            style={s.x}
            accessibilityLabel={`Flytt ${x.t} opp`}
          >
            <Text style={s.btnTxt}>↑</Text>
          </Pressable>
          <Pressable
            onPress={() => setTracks(tracks.filter((_, j) => j !== i))}
            style={s.x}
            accessibilityLabel={`Fjern ${x.t}`}
          >
            <Text style={s.btnTxt}>✕</Text>
          </Pressable>
        </View>
      ))}
      <View style={s.fields}>
        <View style={s.fieldWide}>
          <TextInput
            style={s.input}
            placeholder="Sang"
            value={t}
            onChangeText={setT}
          />
        </View>
        <View style={s.fieldWide}>
          <TextInput
            style={s.input}
            placeholder="Artist"
            value={a}
            onChangeText={setA}
          />
        </View>
        <View style={s.field}>
          <TextInput
            style={s.input}
            placeholder="BPM"
            keyboardType="number-pad"
            value={bpm}
            onChangeText={setBpm}
          />
        </View>
        <View style={s.field}>
          <TextInput
            style={s.input}
            placeholder="Lengde 3:30"
            keyboardType="numbers-and-punctuation"
            value={len}
            onChangeText={setLen}
          />
        </View>
      </View>
      <View style={s.row}>
        <Btn label="+ Legg til sang" onPress={add} main />
      </View>
      <Text style={[s.hint, { marginTop: 8 }]}>
        Start musikken og timeren samtidig, så viser timeren hvilken sang som
        skal spille.
      </Text>
    </View>
  );
}

// ---------- stil ----------

const s = StyleSheet.create({
  safe: { flex: 1, backgroundColor: "#f6f7f9" },
  page: { padding: 16 },
  h1: { fontSize: 36, fontWeight: "800", color: "#111418" },
  h2: {
    fontSize: 26,
    fontWeight: "800",
    marginTop: 28,
    marginBottom: 4,
    color: "#111418",
  },
  mute: { color: "#5b6472" },
  hint: { color: "#5b6472", fontSize: 14, marginBottom: 10 },
  panel: { borderRadius: 24, padding: 20, alignItems: "center", marginTop: 8 },
  phase: { fontSize: 30, fontWeight: "800", letterSpacing: 0.5 },
  big: {
    fontSize: 120,
    fontWeight: "800",
    fontVariant: ["tabular-nums"],
    lineHeight: 130,
  },
  meta: { fontSize: 17, opacity: 0.92 },
  next: { fontSize: 15, opacity: 0.85, marginTop: 4, textAlign: "center" },
  bar: {
    height: 10,
    borderRadius: 6,
    alignSelf: "stretch",
    marginTop: 14,
    overflow: "hidden",
  },
  ctl: {
    flexDirection: "row",
    gap: 8,
    justifyContent: "center",
    marginTop: 12,
    flexWrap: "wrap",
  },
  btn: {
    minHeight: 48,
    paddingHorizontal: 16,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: "#dde1e7",
    backgroundColor: "#fff",
    justifyContent: "center",
    alignItems: "center",
  },
  btnMain: {
    backgroundColor: "#111418",
    borderColor: "#111418",
    minWidth: 130,
  },
  btnTxt: { fontWeight: "600", fontSize: 16, color: "#111418" },
  opts: {
    flexDirection: "row",
    flexWrap: "wrap",
    justifyContent: "center",
    gap: 14,
    marginTop: 12,
  },
  toggle: { flexDirection: "row", alignItems: "center", gap: 6 },
  chart: {
    backgroundColor: "#25282d",
    borderRadius: 20,
    borderWidth: 2,
    borderColor: "#1f8a5b",
    padding: 16,
    marginTop: 20,
  },
  chartH: { color: "#fff", fontSize: 26, fontWeight: "800" },
  chartSub: { color: "#b9c0ca", fontSize: 13, marginBottom: 12 },
  plot: { flexDirection: "row", height: 180, gap: 10 },
  levels: { justifyContent: "space-between", paddingVertical: 4 },
  dot: { width: 14, height: 14, borderRadius: 7 },
  bars: { flex: 1, flexDirection: "row", alignItems: "flex-end" },
  musRow: { flexDirection: "row", gap: 10, marginTop: 6, alignItems: "center" },
  note: { color: "#1ed760", width: 14, textAlign: "center", fontWeight: "700" },
  mus: {
    flex: 1,
    flexDirection: "row",
    height: 28,
    borderRadius: 4,
    overflow: "hidden",
    backgroundColor: "#33373d",
  },
  stats: { color: "#fff", fontWeight: "700", fontSize: 18, marginVertical: 10 },
  zt: {
    flexDirection: "row",
    alignItems: "center",
    gap: 10,
    marginVertical: 4,
  },
  ztName: { flexDirection: "row", alignItems: "center", gap: 8, width: 110 },
  ztTrack: { flex: 1, height: 12 },
  ztTime: { color: "#fff", fontWeight: "700", width: 48, textAlign: "right" },
  card: {
    backgroundColor: "#fff",
    borderRadius: 14,
    borderWidth: 1,
    borderColor: "#dde1e7",
    borderLeftWidth: 8,
    padding: 12,
    marginBottom: 8,
  },
  cardHead: { flexDirection: "row", alignItems: "center", gap: 10 },
  cardN: { fontSize: 22, fontWeight: "800" },
  x: {
    width: 44,
    height: 44,
    borderRadius: 10,
    borderWidth: 1,
    borderColor: "#dde1e7",
    alignItems: "center",
    justifyContent: "center",
    marginLeft: 4,
  },
  fields: { flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 8 },
  field: { flexBasis: "47%", flexGrow: 1 },
  fieldWide: { flexBasis: "100%" },
  label: { fontSize: 13, color: "#5b6472", marginBottom: 2 },
  input: {
    minHeight: 44,
    borderWidth: 1,
    borderColor: "#dde1e7",
    borderRadius: 10,
    paddingHorizontal: 10,
    fontSize: 16,
    backgroundColor: "#f6f7f9",
  },
  chips: { flexDirection: "row", gap: 8 },
  chip: {
    flex: 1,
    height: 40,
    borderRadius: 10,
    borderWidth: 1,
    borderColor: "#c9ced6",
  },
  chipOn: { borderWidth: 3, borderColor: "#111418" },
  row: { flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 8 },
  trk: {
    flexDirection: "row",
    alignItems: "center",
    paddingVertical: 8,
    paddingHorizontal: 6,
    borderBottomWidth: 1,
    borderColor: "#dde1e7",
  },
  trkOn: { backgroundColor: "#e6f9ed", borderRadius: 10 },
});
