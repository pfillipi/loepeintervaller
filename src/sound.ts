import {
  createAudioPlayer,
  setAudioModeAsync,
  type AudioPlayer,
} from "expo-audio";
import * as Speech from "expo-speech";
import type { Zone } from "./data";

const files = {
  tick: require("../assets/sounds/tick.wav"),
  done: require("../assets/sounds/done.wav"),
  w: require("../assets/sounds/zone_w.wav"),
  b: require("../assets/sounds/zone_b.wav"),
  g: require("../assets/sounds/zone_g.wav"),
  y: require("../assets/sounds/zone_y.wav"),
  r: require("../assets/sounds/zone_r.wav"),
};
type Name = keyof typeof files;

let players: Partial<Record<Name, AudioPlayer>> = {};
let ready = false;

export async function initSound() {
  if (ready) return;
  ready = true;
  try {
    // Pip høres selv med lydløs-bryteren på, og musikk fra andre apper fortsetter.
    await setAudioModeAsync({
      playsInSilentMode: true,
      interruptionMode: "mixWithOthers",
      shouldPlayInBackground: true,
    });
  } catch {}
  (Object.keys(files) as Name[]).forEach((k) => {
    try {
      players[k] = createAudioPlayer(files[k]);
    } catch {}
  });
}

function play(name: Name) {
  const p = players[name];
  if (!p) return;
  try {
    p.seekTo(0);
    p.play();
  } catch {}
}

export const beepTick = () => play("tick");
export const beepZone = (z: Zone) => play(z);
export const beepDone = () => play("done");

export function speak(text: string, language = "nb-NO") {
  try {
    Speech.stop();
    Speech.speak(text, { language, rate: 1.0 });
  } catch {}
}
export const stopSpeech = () => {
  try {
    Speech.stop();
  } catch {}
};
