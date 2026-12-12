import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { Key, matchesKey, isKeyRelease, isKeyRepeat } from "@earendil-works/pi-tui";
import { spawn, spawnSync, type ChildProcessByStdio } from "node:child_process";
import type { Readable } from "node:stream";
import { randomUUID } from "node:crypto";
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir, platform } from "node:os";
import { dirname, join } from "node:path";
import { gunzipSync, gzipSync } from "node:zlib";

const DEBUG = !!process.env.DICTATE_DEBUG;
const dbg = (msg: string) => {
  if (!DEBUG) return;
  try {
    appendFileSync("/tmp/dictate-debug.log", `${new Date().toISOString()} ${msg}\n`);
  } catch {}
};

const CONFIG_PATH = join(homedir(), ".pi", "agent", "pi-dictate.json");
const KEY_URL = "https://console.volcengine.com/speech/new/setting/apikeys?projectName=default";
const ENDPOINTS = {
  nostream: "wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_nostream",
  async: "wss://openspeech.bytedance.com/api/v3/sauc/bigmodel_async",
} as const;
const DEFAULT_RESOURCE_ID = "volc.seedasr.sauc.duration";
const RATE = 16000;
const PACKET_BYTES = (RATE * 2 * 200) / 1000;
const FINALIZE_TIMEOUT_MS = 10_000;

interface Config {
  apiKey: string;
  appId: string;
  accessToken: string;
  resourceId: string;
  mode: keyof typeof ENDPOINTS;
  language: string;
  boostingTableId: string;
  context: string;
  toggleKey: string;
  cancelKey: string;
}

function readFileConfig(): Record<string, unknown> {
  if (!existsSync(CONFIG_PATH)) return {};
  try {
    const raw = JSON.parse(readFileSync(CONFIG_PATH, "utf8"));
    return raw && typeof raw === "object" ? raw : {};
  } catch {
    return {};
  }
}

function writeFileConfig(patch: Record<string, unknown>) {
  const next = { ...readFileConfig(), ...patch };
  mkdirSync(dirname(CONFIG_PATH), { recursive: true });
  writeFileSync(CONFIG_PATH, `${JSON.stringify(next, null, 2)}\n`, { mode: 0o600 });
  chmodSync(CONFIG_PATH, 0o600);
}

function getConfig(): Config {
  const f = readFileConfig();
  const env = process.env;
  const s = (v: unknown) => (typeof v === "string" ? v.trim() : "");
  const mode = s(env.VOLC_ASR_MODE) || s(f.mode);
  return {
    apiKey: s(env.VOLC_ASR_API_KEY) || s(f.apiKey),
    appId: s(env.VOLC_ASR_APP_ID) || s(f.appId),
    accessToken: s(env.VOLC_ASR_ACCESS_TOKEN) || s(f.accessToken),
    resourceId: s(env.VOLC_ASR_RESOURCE_ID) || s(f.resourceId) || DEFAULT_RESOURCE_ID,
    mode: mode === "async" ? "async" : "nostream",
    language: s(env.VOLC_ASR_LANGUAGE) || s(f.language),
    boostingTableId: s(f.boostingTableId),
    context: s(f.context),
    toggleKey: s(f.toggleKey) || Key.alt("m"),
    cancelKey: s(f.cancelKey) || Key.alt("n"),
  };
}

const hasCredentials = (c: Config) => !!c.apiKey || (!!c.appId && !!c.accessToken);

const commandExists = (cmd: string) => spawnSync("sh", ["-c", `command -v ${cmd}`], { stdio: "ignore" }).status === 0;

function recorderCommand(): { cmd: string; args: string[] } | null {
  const pcm = ["-ac", "1", "-ar", String(RATE), "-f", "s16le", "-"];
  const quiet = ["-hide_banner", "-loglevel", "error", "-nostdin", "-fflags", "nobuffer"];
  const candidates =
    platform() === "darwin"
      ? [
          { cmd: "rec", args: ["-q", "--buffer", "512", "-r", String(RATE), "-c", "1", "-b", "16", "-e", "signed-integer", "-t", "raw", "-"] },
          { cmd: "ffmpeg", args: [...quiet, "-f", "avfoundation", "-i", ":default", ...pcm] },
        ]
      : [
          { cmd: "pw-record", args: ["--raw", "--latency", "20ms", "--rate", String(RATE), "--channels", "1", "--format", "s16", "-"] },
          { cmd: "ffmpeg", args: [...quiet, "-f", "pulse", "-fragment_size", "640", "-i", "default", ...pcm] },
          { cmd: "arecord", args: ["-q", "-f", "S16_LE", "-r", String(RATE), "-c", "1", "-t", "raw", "-"] },
        ];
  return candidates.find((c) => commandExists(c.cmd)) ?? null;
}

function copyToClipboard(text: string): boolean {
  const candidates: [string, string[]][] =
    platform() === "darwin"
      ? [["pbcopy", []]]
      : [
          ...(process.env.WAYLAND_DISPLAY ? [["wl-copy", []] as [string, string[]]] : []),
          ["xclip", ["-selection", "clipboard"]],
          ["xsel", ["--clipboard", "--input"]],
        ];
  const found = candidates.find(([cmd]) => commandExists(cmd));
  if (!found) return false;
  try {
    const p = spawn(found[0], found[1], { stdio: ["pipe", "ignore", "ignore"], detached: true });
    p.stdin.end(text);
    p.unref();
    return true;
  } catch {
    return false;
  }
}

const MSG_FULL_CLIENT = 0b0001;
const MSG_AUDIO_ONLY = 0b0010;
const MSG_FULL_SERVER = 0b1001;
const MSG_ERROR = 0b1111;
const FLAG_POS_SEQ = 0b0001;
const FLAG_NEG_SEQ = 0b0011;
const SER_NONE = 0b0000;
const SER_JSON = 0b0001;
const GZIP = 0b0001;

function encodeFrame(type: number, flags: number, ser: number, seq: number, body: Buffer): Buffer {
  const gz = gzipSync(body);
  const meta = Buffer.alloc(8);
  meta.writeInt32BE(seq, 0);
  meta.writeUInt32BE(gz.length, 4);
  return Buffer.concat([Buffer.from([0x11, (type << 4) | flags, (ser << 4) | GZIP, 0]), meta, gz]);
}

function decodeFrame(buf: Buffer): { isLast: boolean; payload: any } {
  if (buf.length < 4) throw new Error("ASR frame too short");
  const type = buf[1] >> 4;
  const flags = buf[1] & 0x0f;
  const ser = buf[2] >> 4;
  const comp = buf[2] & 0x0f;
  let off = (buf[0] & 0x0f) * 4;
  if (flags & 0b0001) off += 4;
  const decode = (p: Buffer) => {
    const d = comp === GZIP && p.length ? gunzipSync(p) : p;
    return ser === SER_JSON && d.length ? JSON.parse(d.toString("utf8")) : d.toString("utf8");
  };
  if (type === MSG_FULL_SERVER) {
    const size = buf.readUInt32BE(off);
    return { isLast: !!(flags & 0b0010), payload: decode(buf.subarray(off + 4, off + 4 + size)) };
  }
  if (type === MSG_ERROR) {
    const code = buf.readUInt32BE(off);
    const size = buf.readUInt32BE(off + 4);
    let detail: unknown;
    try {
      detail = decode(buf.subarray(off + 8, off + 8 + size));
    } catch {
      detail = buf.subarray(off + 8, off + 8 + size).toString("utf8");
    }
    throw new Error(`Volcengine ASR error ${code}: ${typeof detail === "string" ? detail : JSON.stringify(detail)}`);
  }
  return { isLast: false, payload: null };
}

function extractText(payload: any): string {
  const r = payload?.result;
  if (typeof r?.text === "string") return r.text;
  if (Array.isArray(r?.utterances)) return r.utterances.map((u: any) => u?.text ?? "").join("");
  return "";
}

function joinText(current: string, text: string): string {
  if (!current || /\s$/.test(current)) return current + text;
  const cjk = /[\u3000-\u303f\u3040-\u30ff\u3400-\u9fff\uff00-\uffef]/;
  const needsSpace = !cjk.test(current.slice(-1)) && !cjk.test(text[0] ?? "");
  return current + (needsSpace ? " " : "") + text;
}

interface EditorLike {
  getText(): string;
  setText(text: string): void;
}
type Target =
  | { kind: "editor"; editor: EditorLike }
  | { kind: "typable"; component: { handleInput(data: string): void } };

const asEditorLike = (value: any): EditorLike | null =>
  value && typeof value.getText === "function" && typeof value.setText === "function" ? value : null;

const SPINNER_FRAMES = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"];
const SPINNER_INTERVAL_MS = 80;
const METER_CELLS = 6;
const METER_TICK_MS = 60;
const PEAK_BLOCKS = ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"];
const METER_FLOOR_DB = -50;
const METER_CEILING_DB = -10;

function rmsFromPcm16(buf: Buffer): number {
  const sampleCount = Math.floor(buf.length / 2);
  if (sampleCount === 0) return 0;
  let sumSquares = 0;
  for (let i = 0; i < sampleCount * 2; i += 2) {
    const s = buf.readInt16LE(i);
    sumSquares += s * s;
  }
  return Math.sqrt(sumSquares / sampleCount) / 32768;
}

function rmsToBlock(rms: number): string {
  if (rms <= 0) return PEAK_BLOCKS[0]!;
  const db = 20 * Math.log10(rms);
  const t = Math.max(0, Math.min(1, (db - METER_FLOOR_DB) / (METER_CEILING_DB - METER_FLOOR_DB)));
  return PEAK_BLOCKS[Math.floor(t * (PEAK_BLOCKS.length - 1))]!;
}

type State = "idle" | "recording" | "stopping";

export default function (pi: ExtensionAPI) {
  const startupConfig = getConfig();
  let state: State = "idle";
  let rec: ChildProcessByStdio<null, Readable, Readable> | null = null;
  let ws: WebSocket | null = null;
  let transcript = "";
  let activeCtx: ExtensionContext | null = null;
  let flushed = false;
  let cancelled = false;
  let stopTimeout: NodeJS.Timeout | null = null;
  let spinnerTimer: NodeJS.Timeout | null = null;
  let spinnerFrame = 0;
  let generation = 0;
  let meterTimer: NodeJS.Timeout | null = null;
  let meter: number[] = new Array(METER_CELLS).fill(0);
  let currentLevel = 0;
  let pending: Buffer[] = [];
  let pendingBytes = 0;
  let ready = false;
  let seq = 1;

  const setStatus = (msg: string | undefined) => {
    activeCtx?.ui.setStatus("dictate", msg);
  };

  const stopSpinner = () => {
    if (spinnerTimer) clearInterval(spinnerTimer);
    spinnerTimer = null;
  };

  const stopMeter = () => {
    if (meterTimer) clearInterval(meterTimer);
    meterTimer = null;
  };

  const startMeter = () => {
    stopMeter();
    meter = new Array(METER_CELLS).fill(0);
    currentLevel = 0;
    const render = () => {
      const dot = activeCtx?.ui.theme.fg("error", "●") ?? "●";
      setStatus(`${dot} ${meter.map(rmsToBlock).join("")} listening…`);
    };
    render();
    meterTimer = setInterval(() => {
      meter.shift();
      meter.push(currentLevel);
      render();
    }, METER_TICK_MS);
  };

  const startSpinner = (suffix: string) => {
    stopSpinner();
    spinnerFrame = 0;
    setStatus(`${SPINNER_FRAMES[0]} ${suffix}`);
    spinnerTimer = setInterval(() => {
      spinnerFrame = (spinnerFrame + 1) % SPINNER_FRAMES.length;
      setStatus(`${SPINNER_FRAMES[spinnerFrame]} ${suffix}`);
    }, SPINNER_INTERVAL_MS);
  };

  let tuiHandle: any = null;
  let removeInputListener: (() => void) | null = null;
  let lastCtx: ExtensionContext | null = null;

  const resolveTarget = (): Target | null => {
    const focused = tuiHandle?.focusedComponent;
    if (!focused) return null;
    const editor = asEditorLike(focused) ?? asEditorLike(focused.editor);
    if (editor) return { kind: "editor", editor };
    if (typeof focused.handleInput === "function") return { kind: "typable", component: focused };
    return null;
  };

  const flush = () => {
    if (flushed || !activeCtx) return;
    flushed = true;
    if (cancelled) return;
    const text = transcript.replace(/\s+/g, " ").trim();
    if (!text) return;

    if (!tuiHandle) {
      activeCtx.ui.setEditorText(joinText(activeCtx.ui.getEditorText() ?? "", text));
      return;
    }

    const target = resolveTarget();
    if (target?.kind === "editor") {
      target.editor.setText(joinText(target.editor.getText() ?? "", text));
      tuiHandle.requestRender?.();
      return;
    }
    if (target?.kind === "typable") {
      target.component.handleInput(text);
      tuiHandle.requestRender?.();
      return;
    }
    const copied = copyToClipboard(text);
    activeCtx.ui.notify(
      copied
        ? "Dictation finished but no input field is focused — transcript copied to clipboard"
        : `Dictation finished but no input field is focused: ${text}`,
      "warning",
    );
  };

  const cleanup = () => {
    generation++;
    dbg(`cleanup → gen ${generation}`);
    flush();
    stopSpinner();
    stopMeter();
    if (stopTimeout) clearTimeout(stopTimeout);
    stopTimeout = null;
    if (rec) {
      try {
        rec.kill("SIGTERM");
      } catch {}
      rec = null;
    }
    if (ws) {
      try {
        if (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING) ws.close();
      } catch {}
      ws = null;
    }
    transcript = "";
    pending = [];
    pendingBytes = 0;
    ready = false;
    state = "idle";
    setStatus(undefined);
    activeCtx = null;
    flushed = false;
    cancelled = false;
  };

  const fail = (msg: string) => {
    activeCtx?.ui.notify(msg, "error");
    cancelled = true;
    cleanup();
  };

  const sendAudio = (final: boolean) => {
    if (!ws || ws.readyState !== WebSocket.OPEN || !ready) return;
    while (pendingBytes >= PACKET_BYTES || (final && pendingBytes >= 0)) {
      const all = Buffer.concat(pending);
      const take = final ? all.length - (all.length % 2) : PACKET_BYTES;
      const chunk = all.subarray(0, take);
      const rest = all.subarray(take);
      pending = rest.length ? [rest] : [];
      pendingBytes = rest.length;
      const isLast = final && pendingBytes < 2;
      ws.send(
        isLast
          ? encodeFrame(MSG_AUDIO_ONLY, FLAG_NEG_SEQ, SER_NONE, -seq, chunk)
          : encodeFrame(MSG_AUDIO_ONLY, FLAG_POS_SEQ, SER_NONE, seq++, chunk),
      );
      if (isLast) break;
    }
  };

  const startDictation = (ctx: ExtensionContext) => {
    const cfg = getConfig();
    if (!hasCredentials(cfg)) {
      ctx.ui.notify(`Volcengine ASR credentials missing. Run /dictate key\nGet one at: ${KEY_URL}`, "error");
      return;
    }
    const recorder = recorderCommand();
    if (!recorder) {
      ctx.ui.notify("No recorder found: install pipewire (pw-record), ffmpeg, or alsa-utils (arecord)", "error");
      return;
    }

    activeCtx = ctx;
    transcript = "";
    flushed = false;
    cancelled = false;
    pending = [];
    pendingBytes = 0;
    ready = false;
    seq = 1;
    state = "recording";
    const myGeneration = ++generation;
    dbg(`start (gen ${myGeneration}) recorder=${recorder.cmd} mode=${cfg.mode}`);
    startMeter();

    let proc: ChildProcessByStdio<null, Readable, Readable>;
    try {
      proc = spawn(recorder.cmd, recorder.args, { stdio: ["ignore", "pipe", "pipe"], cwd: homedir() });
    } catch (e: any) {
      fail(`Failed to spawn '${recorder.cmd}': ${e.message}`);
      return;
    }
    rec = proc;
    let stderr = "";
    proc.stderr.on("data", (b: Buffer) => {
      stderr = (stderr + b.toString()).slice(-300);
    });

    proc.on("error", (err) => {
      if (myGeneration !== generation) return;
      fail(`${recorder.cmd} error: ${err.message}`);
    });

    proc.on("exit", (code) => {
      if (myGeneration !== generation) return;
      if (state === "recording" && code !== null && code !== 0) {
        fail(`${recorder.cmd} exited unexpectedly (code ${code})${stderr ? `: ${stderr.trim()}` : ""}`);
      }
    });

    proc.stdout.on("data", (chunk: Buffer) => {
      if (myGeneration !== generation || state !== "recording") return;
      currentLevel = rmsFromPcm16(chunk);
      pending.push(chunk);
      pendingBytes += chunk.length;
      sendAudio(false);
    });

    const id = randomUUID();
    const headers: Record<string, string> = {
      "X-Api-Resource-Id": cfg.resourceId,
      "X-Api-Connect-Id": id,
      "X-Api-Request-Id": id,
      "X-Api-Sequence": "-1",
    };
    if (cfg.apiKey) headers["X-Api-Key"] = cfg.apiKey;
    else {
      headers["X-Api-App-Key"] = cfg.appId;
      headers["X-Api-Access-Key"] = cfg.accessToken;
    }

    let socket: WebSocket;
    try {
      socket = new (WebSocket as any)(ENDPOINTS[cfg.mode], { headers });
    } catch (e: any) {
      fail(`Volcengine WS failed: ${e.message}`);
      return;
    }
    socket.binaryType = "arraybuffer";
    ws = socket;

    socket.addEventListener("open", () => {
      if (myGeneration !== generation) return;
      dbg(`ws open (gen ${myGeneration})`);
      const corpus: Record<string, string> = {};
      if (cfg.boostingTableId) corpus.boosting_table_id = cfg.boostingTableId;
      if (cfg.context) corpus.context = cfg.context;
      const req = {
        user: { uid: "pi-dictate" },
        audio: { format: "pcm", codec: "raw", rate: RATE, bits: 16, channel: 1, ...(cfg.language ? { language: cfg.language } : {}) },
        request: {
          model_name: "bigmodel",
          enable_itn: true,
          enable_punc: true,
          enable_ddc: false,
          result_type: "full",
          ...(cfg.mode === "async" ? { enable_nonstream: true } : {}),
          ...(Object.keys(corpus).length ? { corpus } : {}),
        },
      };
      socket.send(encodeFrame(MSG_FULL_CLIENT, FLAG_POS_SEQ, SER_JSON, seq++, Buffer.from(JSON.stringify(req))));
      ready = true;
      sendAudio(state === "stopping");
    });

    socket.addEventListener("message", (ev) => {
      if (myGeneration !== generation) return;
      try {
        const { isLast, payload } = decodeFrame(Buffer.from(ev.data as ArrayBuffer));
        const text = extractText(payload);
        if (text) transcript = text;
        if (isLast) {
          dbg(`final (gen ${myGeneration}) len=${transcript.length}`);
          cleanup();
        }
      } catch (e: any) {
        fail(e.message);
      }
    });

    socket.addEventListener("error", (ev: any) => {
      if (myGeneration !== generation) return;
      dbg(`ws error (gen ${myGeneration})`);
      fail(`Volcengine WebSocket error: ${ev?.message || ev?.error?.message || "handshake failed (invalid API key or resourceId not enabled?)"}`);
    });

    socket.addEventListener("close", (ev) => {
      if (myGeneration !== generation) return;
      dbg(`ws close (gen ${myGeneration}, code ${ev.code})`);
      if (state === "recording" || state === "stopping") cleanup();
    });
  };

  const stopDictation = () => {
    if (state !== "recording") return;
    state = "stopping";
    stopMeter();
    startSpinner("finalizing…");
    if (rec) {
      try {
        rec.kill("SIGTERM");
      } catch {}
    }
    if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) {
      sendAudio(true);
      stopTimeout = setTimeout(() => {
        if (state === "stopping") cleanup();
      }, FINALIZE_TIMEOUT_MS);
    } else {
      cleanup();
    }
  };

  const cancelDictation = () => {
    if (state !== "recording" && state !== "stopping") return;
    cancelled = true;
    transcript = "";
    cleanup();
  };

  const toggleDictation = (ctx: ExtensionContext) => {
    lastCtx = ctx;
    if (state === "idle") {
      if (tuiHandle && !resolveTarget()) {
        ctx.ui.notify("No input field is focused — dictation not started", "warning");
        return;
      }
      startDictation(ctx);
    } else if (state === "recording") {
      stopDictation();
    }
  };

  const onGlobalInput = (data: string) => {
    if (isKeyRelease(data) || isKeyRepeat(data)) return undefined;
    if (matchesKey(data, startupConfig.toggleKey as any)) {
      dbg(`toggle key (data=${JSON.stringify(data)}) state=${state}`);
      if (lastCtx) toggleDictation(lastCtx);
      return { consume: true };
    }
    if (matchesKey(data, startupConfig.cancelKey as any)) {
      dbg(`cancel key (data=${JSON.stringify(data)}) state=${state}`);
      cancelDictation();
      return { consume: true };
    }
    return undefined;
  };

  pi.on("session_start", (_event, ctx) => {
    lastCtx = ctx;
    if (ctx.mode !== "tui" || tuiHandle) return;
    ctx.ui.setWidget("dictate-tui-handle", (tui: any) => {
      tuiHandle = tui;
      removeInputListener = tui.addInputListener(onGlobalInput);
      return { render: () => [], invalidate: () => {} };
    });
  });

  pi.registerShortcut(startupConfig.toggleKey as any, {
    description: "Toggle voice dictation (Volcengine ASR)",
    handler: async (ctx) => toggleDictation(ctx),
  });

  pi.registerShortcut(startupConfig.cancelKey as any, {
    description: "Cancel voice dictation (discard transcript)",
    handler: async () => cancelDictation(),
  });

  pi.registerCommand("dictate", {
    description: "Voice dictation: key | config",
    handler: async (args, ctx) => {
      const [action = "config", ...rest] = (args ?? "").trim().split(/\s+/).filter(Boolean);
      if (action === "key") {
        let key = rest.join(" ").trim();
        if (!key && ctx.hasUI) key = ((await ctx.ui.input("Volcengine Speech API key", "Paste API key")) ?? "").trim();
        if (!key) return ctx.ui.notify(`Unchanged. Get a key at: ${KEY_URL}`, "warning");
        writeFileConfig({ apiKey: key });
        return ctx.ui.notify(`Saved to ${CONFIG_PATH}`, "info");
      }
      if (action === "config") {
        const c = getConfig();
        const auth = c.apiKey ? "API key ✓" : c.appId && c.accessToken ? "AppID + AccessToken ✓" : "missing ✗";
        return ctx.ui.notify(
          [
            "dictate (Volcengine ASR)",
            `- config: ${CONFIG_PATH}${existsSync(CONFIG_PATH) ? "" : " (missing)"}`,
            `- auth: ${auth}`,
            `- mode: ${c.mode} (${ENDPOINTS[c.mode]})`,
            `- resourceId: ${c.resourceId}`,
            `- language: ${c.language || "auto"}`,
            `- boostingTableId: ${c.boostingTableId || "none"}`,
            `- recorder: ${recorderCommand()?.cmd ?? "not found"}`,
            `- keys: ${startupConfig.toggleKey} toggle · ${startupConfig.cancelKey} cancel`,
          ].join("\n"),
          "info",
        );
      }
      ctx.ui.notify("Usage: /dictate [key|config]", "error");
    },
  });

  pi.on("session_shutdown", () => {
    if (state !== "idle") {
      cancelled = true;
      cleanup();
    }
    removeInputListener?.();
    removeInputListener = null;
  });
}
