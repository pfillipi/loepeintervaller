export type ThemeMode = "auto" | "light" | "dark";

export type Theme = {
  dark: boolean;
  bg: string;
  card: string;
  ink: string;
  mute: string;
  line: string;
  input: string;
  idle: string; // timerpanel før start
  songOn: string; // markert sang i lista
};

export const light: Theme = {
  dark: false,
  bg: "#f6f7f9",
  card: "#ffffff",
  ink: "#111418",
  mute: "#5b6472",
  line: "#dde1e7",
  input: "#f6f7f9",
  idle: "#2a303b",
  songOn: "#e6f9ed",
};

export const dark: Theme = {
  dark: true,
  bg: "#0e1117",
  card: "#171b23",
  ink: "#eef1f5",
  mute: "#9aa3b2",
  line: "#2a303b",
  input: "#0e1117",
  idle: "#232a36",
  songOn: "#123222",
};
