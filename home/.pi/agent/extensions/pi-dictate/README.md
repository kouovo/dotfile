# dictate

Fork of [amosblomqvist/pi-dictate](https://github.com/amosblomqvist/pi-dictate) with Deepgram replaced by **Volcengine (Doubao) streaming ASR**. No dependencies.

- **Toggle:** `alt+m` — works anywhere in pi (main editor, quiz / ask_user_question popups, `ctx.ui.editor()`/`input()` dialogs).
- **Cancel:** `alt+n` — discard the in-flight transcript.
- **Delivery:** text is appended to whatever is focused when you stop. Opaque dialogs receive synthetic keystrokes (Tab into the note/Other field first). If nothing is focused, the transcript is copied to the clipboard (`wl-copy` / `xclip` / `xsel` / `pbcopy`).
- **Live feedback:** `● ▂▅▇ listening…` mic-level meter while recording, `⠋ finalizing…` after stop.
- **Streaming:** audio is sent in 200ms packets while you talk; the final result arrives shortly after stop.

## Setup

```
/dictate key      # paste your Volcengine Speech API key
/dictate config   # verify
```

Get a key at https://console.volcengine.com/speech/new/setting/apikeys

Recorder: `pw-record` → `ffmpeg -f pulse` → `arecord` (macOS: `rec` → `ffmpeg avfoundation`).

## Config `~/.pi/agent/pi-dictate.json`

| Field | Env var | Default | Description |
|---|---|---|---|
| `apiKey` | `VOLC_ASR_API_KEY` | — | New-console API key |
| `appId` + `accessToken` | `VOLC_ASR_APP_ID` + `VOLC_ASR_ACCESS_TOKEN` | — | Legacy auth |
| `resourceId` | `VOLC_ASR_RESOURCE_ID` | `volc.seedasr.sauc.duration` | ASR 2.0; 1.0 is `volc.bigasr.sauc.duration` |
| `mode` | `VOLC_ASR_MODE` | `nostream` | `nostream` (accuracy first, multilingual) or `async` (bidirectional + two-pass) |
| `language` | `VOLC_ASR_LANGUAGE` | auto | e.g. `zh-CN`, `en-US` |
| `boostingTableId` | — | — | Hotword table ID |
| `context` | — | — | Context prompt |
| `toggleKey` / `cancelKey` | — | `alt+m` / `alt+n` | Restart pi after changing |

Debug log: run pi with `DICTATE_DEBUG=1` → `/tmp/dictate-debug.log`.
