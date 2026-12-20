import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";
import {
  Pressable,
  ScrollView,
  StyleSheet,
  Switch,
  Text,
  TextInput,
  useColorScheme,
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
  total,
} from "./src/data";
import {
  deviceLang,
  Lang,
  LANGS,
  SPEECH_LANG,
  STRINGS,
  Strings,
} from "./src/i18n";
import { dark, light, Theme, ThemeMode } from "./src/theme";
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
const K_SETTINGS = "loep.settings.v1";

type Settings = { lang: Lang; theme: ThemeMode };
type Styles = ReturnType<typeof makeStyles>;
const Ctx = createContext<{ t: Strings; th: Theme; s: Styles }>(null!);
const useUI = () => useContext(Ctx);

export default function App() {
  return (
    <SafeAreaProvider>
      <Main />
    </SafeAreaProvider>
  );
}

function Main() {
  const [blocks, setBlocks] = useState<Block[]>(PRESET);
  const [tracks, setTracks] = useState<Track[]>(TRACKS);
  const [opts, setOpts] = useState({ beep: true, voice: true, pre: true });
  const [settings, setSettings] = useState<Settings>(() => ({
    lang: deviceLang(),
    theme: "auto",
  }));
  const [showSettings, setShowSettings] = useState(false);
  const [loaded, setLoaded] = useState(false);

  // --- språk og tema ---
  const system = useColorScheme();
  const isDark =
    settings.theme === "dark" ||
    (settings.theme === "auto" && system === "dark");
  const th = isDark ? dark : light;
  const t = STRINGS[settings.lang];
  const s = useMemo(() => makeStyles(th), [th]);
  const ui = useMemo(() => ({ t, th, s }), [t, th, s]);

  // --- lagring ---
  useEffect(() => {
    (async () => {
      try {
        const [b, tr, o, st] = await Promise.all(
          [K_BLOCKS, K_TRACKS, K_OPTS, K_SETTINGS].map((k) =>
            AsyncStorage.getItem(k),
          ),
        );
        if (b) setBlocks(JSON.parse(b));
        if (tr) setTracks(JSON.parse(tr));
        if (o) setOpts(JSON.parse(o));
        if (st) setSettings((cur) => ({ ...cur, ...JSON.parse(st) }));
      } catch {}
      setLoaded(true);
    })();
    initSound();
  }, []);
  const persist = (key: string, value: unknown) => {
    if (loaded)
      AsyncStorage.setItem(key, JSON.stringify(value)).catch(() => {});
  };
  useEffect(() => persist(K_BLOCKS, blocks), [blocks, loaded]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => persist(K_TRACKS, tracks), [tracks, loaded]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => persist(K_OPTS, opts), [opts, loaded]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => persist(K_SETTINGS, settings), [settings, loaded]); // eslint-disable-line react-hooks/exhaustive-deps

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
  const langRef = useRef(settings.lang);
  useEffect(() => {
    optsRef.current = opts;
  }, [opts]);
  useEffect(() => {
    langRef.current = settings.lang;
  }, [settings.lang]);

  const sync = () => {
    setIdx(st.current.idx);
    setLeft(st.current.left);
  };
  const talk = (text: string) => speak(text, SPEECH_LANG[langRef.current]);

  const cue = (i: number) => {
    const p = st.current.plan,
      sg = p[i],
      o = optsRef.current,
      tt = STRINGS[langRef.current];
    if (!sg) return;
    if (o.beep) beepZone(sg.z);
    if (!o.voice) return;
    let txt = tt.zones[sg.z];
    if (sg.work && sg.r === 1)
      txt = tt.vBlock(sg.b + 1, tt.zones[sg.z], tt.say(sg.d));
    const n = p[i + 1];
    if (!sg.work && sg.r === sg.reps && n)
      txt = tt.vNext(tt.zones[sg.z], tt.zones[n.z].toLowerCase(), tt.say(n.d));
    talk(txt);
  };

  const finish = useCallback(() => {
    const c = st.current;
    c.idx = c.plan.length;
    c.left = 0;
    setRunning(false);
    if (optsRef.current.beep) beepDone();
    if (optsRef.current.voice) talk(STRINGS[langRef.current].vDone);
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
    [finish], // eslint-disable-line react-hooks/exhaustive-deps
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
  }, [finish]); // eslint-disable-line react-hooks/exhaustive-deps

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
        if (opts.voice) talk(t.vGetReady);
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
        : segs.slice(0, idx).reduce((a, x) => a + x.d, 0) +
          (segs[idx].d - Math.max(0, left));
  const cur = idx >= 0 ? segs[idx] : undefined;
  const nxt = idx >= 0 ? segs[idx + 1] : undefined;

  const starts = useMemo(
    () => tracks.map((_, i) => tracks.slice(0, i).reduce((a, x) => a + x.d, 0)),
    [tracks],
  );
  const musicLen = tracks.reduce((a, x) => a + x.d, 0);
  const songI =
    idx >= 0 && idx < segs.length
      ? tracks.findIndex((x, i) => done >= starts[i] && done < starts[i] + x.d)
      : -1;
  const song = songI >= 0 ? tracks[songI] : undefined;
  const blockCount = new Set(segs.map((x) => x.b)).size;

  let phase = t.ready,
    big = fmt(segs[0]?.d ?? 0),
    meta = t.block(1, blocks.length),
    next = t.pressStart;
  let bg = th.idle,
    darkText = false;
  if (idx === -2) {
    phase = t.getReady;
    big = fmt(left);
    meta = segs[0]
      ? `${t.first}: ${t.zones[segs[0].z].toLowerCase()} ${fmt(segs[0].d)}`
      : "";
    next = "";
    bg = ZONES.w.color;
    darkText = true;
  } else if (idx >= segs.length) {
    phase = t.done;
    big = "0:00";
    meta = t.sessionDone;
    next = "";
    bg = "#0f766e";
  } else if (cur) {
    phase = t.zones[cur.z].toUpperCase();
    big = fmt(left);
    bg = ZONES[cur.z].color;
    darkText = ZONES[cur.z].dark;
    meta =
      t.block(cur.b + 1, blockCount) +
      (cur.reps > 1 ? ` · ${t.rep(cur.r, cur.reps)}` : "");
    next = nxt
      ? `${t.next}: ${t.zones[nxt.z].toLowerCase()} ${fmt(nxt.d)}` +
        (nxt.b !== cur.b ? ` ${t.inBlock(nxt.b + 1)}` : "")
      : t.last;
  }
  const fg = darkText ? "#111" : "#fff";

  return (
    <Ctx.Provider value={ui}>
      <StatusBar style={isDark ? "light" : "dark"} />
      <SafeAreaView style={s.safe} edges={["top", "left", "right"]}>
        <ScrollView
          contentContainerStyle={s.page}
          keyboardShouldPersistTaps="handled"
        >
          <View style={s.header}>
            <Text style={s.h1}>{t.title}</Text>
            <Pressable
              onPress={() => setShowSettings((v) => !v)}
              style={[s.gear, showSettings && s.gearOn]}
              accessibilityRole="button"
              accessibilityLabel={t.settings}
            >
              <Text style={[s.gearTxt, showSettings && { color: th.bg }]}>
                ⚙︎
              </Text>
            </Pressable>
          </View>
          <Text style={s.mute}>
            {idx >= 0 && idx < segs.length
              ? t.left(fmt(sum - done), fmt(sum))
              : t.total(fmt(sum), blocks.length)}
          </Text>

          {showSettings && (
            <SettingsPanel value={settings} onChange={setSettings} />
          )}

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
                {fmt(starts[songI] + song.d - done)} {t.remaining}
              </Text>
            )}
            <View
              style={[
                s.bar,
                {
                  backgroundColor: darkText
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
            <Btn label={t.back} onPress={onBack} />
            <Btn
              label={
                running
                  ? t.pause
                  : idx === -1 || idx >= segs.length
                    ? t.start
                    : t.resume
              }
              onPress={onStart}
              main
            />
            <Btn label={t.skip} onPress={onSkip} />
          </View>
          <View style={s.ctl}>
            <Btn label={t.reset} onPress={onReset} />
          </View>

          <View style={s.opts}>
            <Toggle
              label={t.beeps}
              value={opts.beep}
              onChange={(v) => setOpts({ ...opts, beep: v })}
            />
            <Toggle
              label={t.voice}
              value={opts.voice}
              onChange={(v) => setOpts({ ...opts, voice: v })}
            />
            <Toggle
              label={t.countdown}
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

          <Text style={s.h2}>{t.program}</Text>
          <Text style={s.hint}>{t.programHint}</Text>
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
              label={t.addBlock}
              onPress={() =>
                setBlocks([
                  ...blocks,
                  { run: 60, rest: 30, reps: 5, last: null, z: "y", rz: "b" },
                ])
              }
            />
            <Btn label={t.loadPreset} onPress={() => setBlocks(PRESET)} />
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
    </Ctx.Provider>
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
  const { s } = useUI();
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
      <Text style={[s.btnTxt, main && s.btnMainTxt]}>{label}</Text>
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
  const { s } = useUI();
  return (
    <View style={s.toggle}>
      <Switch value={value} onValueChange={onChange} />
      <Text style={s.mute}>{label}</Text>
    </View>
  );
}

function Segmented<T extends string>({
  options,
  value,
  onChange,
}: {
  options: { code: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
}) {
  const { s } = useUI();
  return (
    <View style={s.seg}>
      {options.map((o) => (
        <Pressable
          key={o.code}
          onPress={() => onChange(o.code)}
          style={[s.segItem, value === o.code && s.segOn]}
          accessibilityRole="button"
          accessibilityState={{ selected: value === o.code }}
        >
          <Text style={[s.segTxt, value === o.code && s.segOnTxt]}>
            {o.label}
          </Text>
        </Pressable>
      ))}
    </View>
  );
}

function SettingsPanel({
  value,
  onChange,
}: {
  value: Settings;
  onChange: (v: Settings) => void;
}) {
  const { t, s } = useUI();
  return (
    <View style={s.settings}>
      <Text style={s.label}>{t.language}</Text>
      <Segmented
        options={LANGS}
        value={value.lang}
        onChange={(lang) => onChange({ ...value, lang })}
      />
      <Text style={[s.label, { marginTop: 12 }]}>{t.appearance}</Text>
      <Segmented<ThemeMode>
        options={[
          { code: "auto", label: t.themeAuto },
          { code: "light", label: t.themeLight },
          { code: "dark", label: t.themeDark },
        ]}
        value={value.theme}
        onChange={(theme) => onChange({ ...value, theme })}
      />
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
  const { t, s } = useUI();
  const sum = total(segs) || 1;
  const per: Partial<Record<Zone, number>> = {};
  segs.forEach((x) => (per[x.z] = (per[x.z] ?? 0) + x.d));
  const mx = Math.max(1, ...Object.values(per).map(Number));
  return (
    <View style={s.chart}>
      <Text style={s.chartH}>{t.chartTitle}</Text>
      <Text style={s.chartSub}>{t.chartSub}</Text>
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
          {tracks.map((x, i) =>
            starts[i] < sum ? (
              <View
                key={i}
                style={{
                  width: `${(Math.min(x.d, sum - starts[i]) / sum) * 100}%`,
                  backgroundColor: i === songI ? "#1ed760" : "#cfd5dc",
                  opacity: songI >= 0 && i < songI ? 0.4 : 1,
                  borderRightWidth: 1,
                  borderColor: "#25282d",
                  justifyContent: "center",
                  paddingHorizontal: 3,
                }}
              >
                <Text numberOfLines={1} style={{ fontSize: 10, color: "#111" }}>
                  {x.t}
                </Text>
              </View>
            ) : null,
          )}
        </View>
      </View>
      <Text style={s.stats}>
        ⏱ {fmt(total(segs))} {segs.length} {t.steps}
      </Text>
      {ZONE_KEYS.map((k) => (
        <View key={k} style={s.zt}>
          <View style={s.ztName}>
            <View style={[s.dot, { backgroundColor: ZONES[k].color }]} />
            <Text style={{ color: "#dfe3e8", flexShrink: 1 }}>
              {t.zones[k]}
            </Text>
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
  const { s, th } = useUI();
  return (
    <View style={s.field}>
      <Text style={s.label}>{label}</Text>
      <TextInput
        style={s.input}
        keyboardType="number-pad"
        value={value == null ? "" : String(value)}
        placeholder={placeholder}
        placeholderTextColor={th.mute}
        onChangeText={(v) =>
          onChange(v.trim() === "" ? null : Math.max(0, parseInt(v, 10) || 0))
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
  const { t, s } = useUI();
  return (
    <View style={s.fieldWide}>
      <Text style={s.label}>
        {label}: {t.zones[value]}
      </Text>
      <View style={s.chips}>
        {ZONE_KEYS.map((k) => (
          <Pressable
            key={k}
            onPress={() => onChange(k)}
            accessibilityLabel={t.zones[k]}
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
  const { t, s } = useUI();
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
          {fmt(b.run)} {t.zones[b.z].toLowerCase()}
          {b.rest
            ? ` / ${fmt(b.rest)} ${t.zones[b.rz].toLowerCase()}`
            : ""} × {Math.max(1, b.reps)} = {fmt(durOf(b))}
        </Text>
        <Pressable
          onPress={onDelete}
          style={s.x}
          accessibilityLabel={t.removeBlock(i + 1)}
        >
          <Text style={s.btnTxt}>✕</Text>
        </Pressable>
      </View>
      <View style={s.fields}>
        <Num
          label={t.work}
          value={b.run}
          onChange={(v) => set({ run: v ?? 0 })}
        />
        <Num
          label={t.recovery}
          value={b.rest}
          onChange={(v) => set({ rest: v ?? 0 })}
        />
        <Num
          label={t.reps}
          value={b.reps}
          onChange={(v) => set({ reps: Math.max(1, v ?? 1) })}
        />
        <Num
          label={t.lastRecovery}
          value={b.last}
          placeholder={String(b.rest)}
          onChange={(v) => set({ last: v })}
        />
        <ZonePick label={t.workPace} value={b.z} onChange={(z) => set({ z })} />
        <ZonePick
          label={t.recoveryPace}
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
  setTracks: (x: Track[]) => void;
  starts: number[];
  songI: number;
  sum: number;
  musicLen: number;
}) {
  const { t, s, th } = useUI();
  const [title, setTitle] = useState(""),
    [artist, setArtist] = useState(""),
    [bpm, setBpm] = useState(""),
    [len, setLen] = useState("");
  const diff = musicLen - sum;
  const add = () => {
    const d = mss(len);
    if (!title.trim() || !d) return;
    setTracks([
      ...tracks,
      { t: title.trim(), a: artist.trim(), bpm: parseInt(bpm, 10) || null, d },
    ]);
    setTitle("");
    setArtist("");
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
      <Text style={s.h2}>{t.music}</Text>
      <Text style={s.hint}>
        {t.musicSummary(tracks.length, fmt(musicLen), fmt(sum))} ·{" "}
        {Math.abs(diff) < 30
          ? t.fit
          : diff < 0
            ? t.tooShort(fmt(-diff))
            : t.tooLong(fmt(diff))}
      </Text>
      {tracks.map((x, i) => (
        <View key={i} style={[s.trk, i === songI && s.trkOn]}>
          <Text style={[s.mute, { width: 24 }]}>{i + 1}</Text>
          <View style={{ flex: 1 }}>
            <Text style={s.trkTitle}>{x.t}</Text>
            <Text style={[s.mute, { fontSize: 13 }]}>
              {x.a}
              {x.bpm ? ` · ${x.bpm} BPM` : ""} · @{fmt(starts[i])}
            </Text>
          </View>
          <Text style={s.trkLen}>{fmt(x.d)}</Text>
          <Pressable
            onPress={() => up(i)}
            style={s.x}
            accessibilityLabel={t.moveUp(x.t)}
          >
            <Text style={s.btnTxt}>↑</Text>
          </Pressable>
          <Pressable
            onPress={() => setTracks(tracks.filter((_, j) => j !== i))}
            style={s.x}
            accessibilityLabel={t.remove(x.t)}
          >
            <Text style={s.btnTxt}>✕</Text>
          </Pressable>
        </View>
      ))}
      <View style={s.fields}>
        <View style={s.fieldWide}>
          <TextInput
            style={s.input}
            placeholder={t.song}
            placeholderTextColor={th.mute}
            value={title}
            onChangeText={setTitle}
          />
        </View>
        <View style={s.fieldWide}>
          <TextInput
            style={s.input}
            placeholder={t.artist}
            placeholderTextColor={th.mute}
            value={artist}
            onChangeText={setArtist}
          />
        </View>
        <View style={s.field}>
          <TextInput
            style={s.input}
            placeholder="BPM"
            placeholderTextColor={th.mute}
            keyboardType="number-pad"
            value={bpm}
            onChangeText={setBpm}
          />
        </View>
        <View style={s.field}>
          <TextInput
            style={s.input}
            placeholder={t.length}
            placeholderTextColor={th.mute}
            keyboardType="numbers-and-punctuation"
            value={len}
            onChangeText={setLen}
          />
        </View>
      </View>
      <View style={s.row}>
        <Btn label={t.addSong} onPress={add} main />
      </View>
      <Text style={[s.hint, { marginTop: 8 }]}>{t.musicHint}</Text>
    </View>
  );
}

// ---------- stil ----------

function makeStyles(th: Theme) {
  return StyleSheet.create({
    safe: { flex: 1, backgroundColor: th.bg },
    page: { padding: 16 },
    header: { flexDirection: "row", alignItems: "center", gap: 12 },
    h1: { flex: 1, fontSize: 34, fontWeight: "800", color: th.ink },
    gear: {
      width: 44,
      height: 44,
      borderRadius: 22,
      borderWidth: 1,
      borderColor: th.line,
      backgroundColor: th.card,
      alignItems: "center",
      justifyContent: "center",
    },
    gearOn: { backgroundColor: th.ink, borderColor: th.ink },
    gearTxt: { fontSize: 22, color: th.ink },
    h2: {
      fontSize: 26,
      fontWeight: "800",
      marginTop: 28,
      marginBottom: 4,
      color: th.ink,
    },
    mute: { color: th.mute },
    hint: { color: th.mute, fontSize: 14, marginBottom: 10 },
    settings: {
      backgroundColor: th.card,
      borderRadius: 16,
      borderWidth: 1,
      borderColor: th.line,
      padding: 14,
      marginTop: 10,
    },
    seg: { flexDirection: "row", flexWrap: "wrap", gap: 6 },
    segItem: {
      minHeight: 40,
      paddingHorizontal: 12,
      borderRadius: 20,
      borderWidth: 1,
      borderColor: th.line,
      justifyContent: "center",
      backgroundColor: th.bg,
    },
    segOn: { backgroundColor: th.ink, borderColor: th.ink },
    segTxt: { color: th.ink, fontWeight: "600" },
    segOnTxt: { color: th.bg },
    panel: {
      borderRadius: 24,
      padding: 20,
      alignItems: "center",
      marginTop: 8,
    },
    phase: {
      fontSize: 30,
      fontWeight: "800",
      letterSpacing: 0.5,
      textAlign: "center",
    },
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
      borderColor: th.line,
      backgroundColor: th.card,
      justifyContent: "center",
      alignItems: "center",
    },
    btnMain: { backgroundColor: th.ink, borderColor: th.ink, minWidth: 130 },
    btnTxt: { fontWeight: "600", fontSize: 16, color: th.ink },
    btnMainTxt: { color: th.bg, fontSize: 18 },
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
    musRow: {
      flexDirection: "row",
      gap: 10,
      marginTop: 6,
      alignItems: "center",
    },
    note: {
      color: "#1ed760",
      width: 14,
      textAlign: "center",
      fontWeight: "700",
    },
    mus: {
      flex: 1,
      flexDirection: "row",
      height: 28,
      borderRadius: 4,
      overflow: "hidden",
      backgroundColor: "#33373d",
    },
    stats: {
      color: "#fff",
      fontWeight: "700",
      fontSize: 18,
      marginVertical: 10,
    },
    zt: {
      flexDirection: "row",
      alignItems: "center",
      gap: 10,
      marginVertical: 4,
    },
    ztName: { flexDirection: "row", alignItems: "center", gap: 8, width: 130 },
    ztTrack: { flex: 1, height: 12 },
    ztTime: { color: "#fff", fontWeight: "700", width: 48, textAlign: "right" },
    card: {
      backgroundColor: th.card,
      borderRadius: 14,
      borderWidth: 1,
      borderColor: th.line,
      borderLeftWidth: 8,
      padding: 12,
      marginBottom: 8,
    },
    cardHead: { flexDirection: "row", alignItems: "center", gap: 10 },
    cardN: { fontSize: 22, fontWeight: "800", color: th.ink },
    x: {
      width: 44,
      height: 44,
      borderRadius: 10,
      borderWidth: 1,
      borderColor: th.line,
      alignItems: "center",
      justifyContent: "center",
      marginLeft: 4,
    },
    fields: { flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 8 },
    field: { flexBasis: "47%", flexGrow: 1 },
    fieldWide: { flexBasis: "100%" },
    label: { fontSize: 13, color: th.mute, marginBottom: 4 },
    input: {
      minHeight: 44,
      borderWidth: 1,
      borderColor: th.line,
      borderRadius: 10,
      paddingHorizontal: 10,
      fontSize: 16,
      backgroundColor: th.input,
      color: th.ink,
    },
    chips: { flexDirection: "row", gap: 8 },
    chip: {
      flex: 1,
      height: 40,
      borderRadius: 10,
      borderWidth: 1,
      borderColor: th.line,
    },
    chipOn: { borderWidth: 3, borderColor: th.ink },
    row: { flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 8 },
    trk: {
      flexDirection: "row",
      alignItems: "center",
      paddingVertical: 8,
      paddingHorizontal: 6,
      borderBottomWidth: 1,
      borderColor: th.line,
    },
    trkOn: { backgroundColor: th.songOn, borderRadius: 10 },
    trkTitle: { fontSize: 15, color: th.ink },
    trkLen: { fontWeight: "600", width: 44, textAlign: "right", color: th.ink },
  });
}
