/**
 * md-log — mirror the session to a markdown file for comfortable reading.
 *
 * Designed for long teaching/learning sessions where the terminal is hard on
 * the eyes and markdown/math/code don't render. The linked .md file is meant
 * to be viewed rendered (e.g. in Obsidian), so assistant text with $...$ math,
 * code blocks, and markdown all render natively — no rendering work here.
 *
 * Captures only reading-relevant content:
 *   - user prompts
 *   - assistant text (lesson prose)
 *   - quiz / ask_user_question Q&A blocks
 * Other tools (bash, read, write, edit, ...) are omitted.
 *
 * Quiz/ask questions are written BEFORE the user answers (on tool_call), so the
 * reader sees the question appear live; the answer + feedback are appended on
 * tool_result. The question block NEVER contains the correct answer or
 * explanation (the user reads this file live).
 *
 * Commands:
 *   /md-log <filepath>  — Link an existing markdown file and backfill the session.
 *   /md-log             — (no args) Interactive: pick a vault dir, name the file,
 *                         create it with frontmatter, link + backfill.
 *   /md-unlog           — Stop logging.
 *
 * Tool (LLM-callable):
 *   md_log_save { title, tags? } — same interactive flow as bare /md-log, meant
 *   to be called at the end of a teaching session. The user can pick "don't
 *   save". Because linking backfills the whole active branch, saving at the end
 *   is lossless — identical to having linked at the start.
 *
 * Config: md-log.json next to this file (~/.pi/agent/extensions/md-log.json):
 *   { "vault": "~/dev/obsidian", "dirs": ["raw/inbox/talks"] }
 * The last used dir is remembered in ~/.pi/agent/md-log-state.json.
 *
 * Append-only. No send-back-to-agent functionality (that lived in the old
 * .md-link extension this was modeled on).
 */

import type { ExtensionAPI } from "@mariozechner/pi-coding-agent";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { Type } from "@sinclair/typebox";

const QA_TOOLS = new Set(["quiz", "ask_user_question"]);

const AGENT_DIR = path.join(os.homedir(), ".pi", "agent");
const CONFIG_FILE = path.join(AGENT_DIR, "extensions", "md-log.json");
const STATE_FILE = path.join(AGENT_DIR, "md-log-state.json");

interface MdLogConfig {
	vault: string;
	dirs: string[];
}

function expandHome(p: string): string {
	return p === "~" || p.startsWith("~/") ? path.join(os.homedir(), p.slice(1)) : p;
}

function readJson(file: string): any {
	try {
		return JSON.parse(fs.readFileSync(file, "utf-8"));
	} catch {
		return undefined;
	}
}

function loadConfig(): MdLogConfig {
	const raw = readJson(CONFIG_FILE) ?? {};
	return {
		vault: expandHome(
			typeof raw.vault === "string" ? raw.vault : (process.env.OBSIDIAN_VAULT ?? "~/dev/obsidian"),
		),
		dirs: Array.isArray(raw.dirs) ? raw.dirs.filter((d: any) => typeof d === "string") : [],
	};
}

function today(): string {
	const d = new Date();
	const pad = (n: number) => String(n).padStart(2, "0");
	return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

// Strip characters that are illegal in filenames or break Obsidian links.
function sanitizeName(s: string): string {
	return s.replace(/[\\/:*?"<>|#^\[\]]/g, " ").replace(/\s+/g, " ").trim();
}

function frontmatter(id: string, tags: string[]): string {
	const q = (s: string) => JSON.stringify(s);
	const tagStr = tags.length > 0 ? `[${tags.map(q).join(", ")}]` : "[]";
	return `---\nid: ${q(id)}\naliases: []\ntags: ${tagStr}\n---`;
}

// Leading YAML frontmatter of an existing file (so backfill doesn't clobber it).
function existingFrontmatter(file: string): string | undefined {
	try {
		const m = /^---\n[\s\S]*?\n---(?=\n|$)/.exec(fs.readFileSync(file, "utf-8"));
		return m?.[0];
	} catch {
		return undefined;
	}
}

export default function mdLog(pi: ExtensionAPI) {
	let logFile: string | null = null;

	// --- State restoration on session restart ---

	pi.on("session_start", async (_event, ctx) => {
		let lastLinkData: { file: string | null } | undefined;
		for (const entry of ctx.sessionManager.getEntries()) {
			if (entry.type === "custom" && entry.customType === "md-log") {
				lastLinkData = entry.data as { file: string | null } | undefined;
			}
		}
		if (lastLinkData?.file) {
			logFile = lastLinkData.file;
			const theme = ctx.ui.theme;
			ctx.ui.setStatus(
				"md-log",
				theme.fg("accent", "🗒 ") + theme.fg("dim", path.basename(logFile)),
			);
		}
	});

	// --- Serialization: events can fire close together; keep appends ordered ---

	let writeLock: Promise<void> = Promise.resolve();
	function withLock<T>(fn: () => T | Promise<T>): Promise<T> {
		const prev = writeLock;
		let release: () => void;
		writeLock = new Promise<void>((r) => {
			release = r;
		});
		return prev.then(fn).finally(() => release!());
	}

	function appendToFile(text: string): void {
		if (!logFile) return;
		try {
			let current = "";
			if (fs.existsSync(logFile)) {
				current = fs.readFileSync(logFile, "utf-8");
			}
			const prefix = current.trim().length > 0 ? "\n\n" : "";
			fs.writeFileSync(logFile, current + prefix + text + "\n", "utf-8");
		} catch {
			// File may have been deleted externally; ignore.
		}
	}

	// --- Formatting ---

	function callout(type: string, title: string, bodyLines: string[]): string {
		const lines = [`> [!${type}] ${title}`];
		for (const line of bodyLines) {
			lines.push(line.length === 0 ? ">" : `> ${line}`);
		}
		return lines.join("\n");
	}

	function userBlock(text: string): string {
		return `> [!quote] YOU\n\n${text}`;
	}

	// Skill declarations (`<skill name="..." ...> ...whole SKILL.md... </skill>`)
	// are system-injected context, not user prose. Replace each with a compact
	// callout noting the skill was loaded, so the log keeps the signal without
	// the noise. Runs on already-trimmed text.
	function stripSkillBlocks(text: string): string {
		return text.replace(
			/<skill\b([^>]*)>[\s\S]*?<\/skill>/g,
			(_match, attrs: string) => {
				const name = /name="([^"]+)"/.exec(attrs)?.[1];
				return `> [!note] SKILL loaded: ${name ?? "(unknown)"}`;
			},
		);
	}

	function assistantBlock(text: string): string {
		return `> [!abstract] PI\n\n${text}`;
	}

	function optionsList(options: Array<{ label: string }>): string[] {
		return options.map((o, i) => `${i + 1}. ${o.label}`);
	}

	function questionCallout(label: string, question: string, context: string | undefined, options: Array<{ label: string }>): string {
		const body: string[] = [];
		for (const line of question.split("\n")) body.push(line);
		if (context) {
			body.push("");
			for (const line of context.split("\n")) body.push(line);
		}
		if (options.length > 0) {
			body.push("");
			body.push(...optionsList(options));
		}
		return callout("question", label, body);
	}

	function answerCalloutQuiz(details: any): string {
		const status = details?.status;
		if (status === "cancelled") {
			return callout("warning", "Quiz — cancelled", ["(user skipped)"]);
		}
		if (status === "unavailable") {
			return callout("warning", "Quiz — unavailable", [details?.message || ""]);
		}
		// "I don't know" is neither correct nor incorrect — it's a distinct signal,
		// so it never renders as a red ✗.
		const dontKnow = details?.dontKnow === true;
		const correct = details?.correct === true;
		const type = dontKnow ? "question" : correct ? "success" : "failure";
		const title = dontKnow
			? "Quiz — I don't know"
			: correct
				? "Quiz — correct ✓"
				: "Quiz — incorrect ✗";
		const body: string[] = [];

		if (dontKnow) {
			body.push("Your answer: I don't know");
		} else {
			const answers: any[] = details?.answers || [];
			const sel = answers.map((a) => `${a.index}. ${a.label}`).join(", ") || "(none)";
			body.push(`Your answer: ${sel}`);
		}

		const correctIndices: number[] = details?.correctIndices || [];
		const correctStr = correctIndices.map((i) => `${i}`).join(", ");
		body.push(`Correct answer: ${correctStr}`);
		if (!dontKnow && typeof details?.confidence === "number") {
			body.push(`Confidence: ${details.confidence}%${typeof details?.chance === "number" ? ` (chance ${details.chance}%)` : ""}`);
		}

		// Optional free-text note the user typed in the always-present note field.
		// Only present (in details) when non-empty, so no guard for empty strings.
		if (details?.note) {
			body.push("");
			const noteLines = String(details.note).split("\n");
			body.push(`Note: ${noteLines[0]}`);
			for (let i = 1; i < noteLines.length; i++) body.push(noteLines[i]);
		}

		if (details?.explanation) {
			body.push("");
			for (const line of String(details.explanation).split("\n")) body.push(line);
		}
		return callout(type, title, body);
	}

	function answerCalloutAsk(details: any): string {
		const status = details?.status;
		if (status === "cancelled") {
			return callout("warning", "Question — cancelled", ["(user skipped)"]);
		}
		if (status === "unavailable") {
			return callout("warning", "Question — unavailable", [details?.message || ""]);
		}
		const answers: any[] = details?.answers || [];
		const body: string[] = answers.map((a) => {
			if (a.type === "other") return `Other: ${a.label}`;
			if (a.type === "text") return a.label;
			return `${a.index}. ${a.label}`;
		});
		if (body.length === 0) body.push("(no answer)");
		return callout("example", "Answer", body);
	}

	// --- Event handlers ---

	pi.on("message_end", async (event, _ctx) => {
		if (!logFile) return;
		const msg = event.message;
		if (!msg || !("role" in msg)) return;

		if (msg.role === "user") {
			const text = typeof msg.content === "string"
				? msg.content
				: Array.isArray(msg.content)
					? msg.content.filter((c: any) => c.type === "text").map((c: any) => c.text).join("\n")
					: "";
			const trimmed = stripSkillBlocks(text.trim());
			if (!trimmed) return;
			await withLock(() => appendToFile(userBlock(trimmed)));
			return;
		}

		if (msg.role === "assistant") {
			const textParts = (msg.content || [])
				.filter((c: any) => c.type === "text")
				.map((c: any) => (c.text as string).trim())
				.filter((t: string) => t.length > 0);
			if (textParts.length === 0) return;
			await withLock(() => appendToFile(assistantBlock(textParts.join("\n\n"))));
			return;
		}
		// toolResult messages are handled by the tool_result event (for QA tools).
	});

	// ask_user_question never shuffles its options, so the tool_call args are
	// already the true display order — safe to write the question live, before
	// the user answers.
	pi.on("tool_call", async (event, _ctx) => {
		if (!logFile) return;
		const toolName = (event as any).toolName;
		if (toolName !== "ask_user_question") return;
		const input = (event as any).input || {};
		const question: string = input.question || "";
		const context: string | undefined = input.details?.trim() || undefined;
		const options: Array<{ label: string }> = Array.isArray(input.options) ? input.options : [];
		const block = questionCallout("Question", question, context, options);
		await withLock(() => appendToFile(block));
	});

	// quiz DOES shuffle its options inside execute(), so the tool_call args are
	// the pre-shuffle author order — NOT what the user is shown. quiz emits an
	// onUpdate() with the true (post-shuffle) order before it blocks on the
	// user's answer; wait for that instead so the logged order always matches
	// what's on screen. Guard against duplicate writes if multiple updates fire
	// for the same call.
	const loggedQuizQuestion = new Set<string>();
	pi.on("tool_execution_update", async (event, _ctx) => {
		if (!logFile) return;
		const toolName = (event as any).toolName;
		if (toolName !== "quiz") return;
		const toolCallId = (event as any).toolCallId;
		if (loggedQuizQuestion.has(toolCallId)) return;
		const shuffled = (event as any).partialResult?.details?.options as Array<{ index: number; label: string }> | undefined;
		if (!shuffled || shuffled.length === 0) return;
		loggedQuizQuestion.add(toolCallId);
		const input = (event as any).args || {};
		const question: string = input.question || "";
		const context: string | undefined = input.details?.trim() || undefined;
		const options = shuffled.map((o) => ({ label: o.label }));
		const block = questionCallout("Quiz", question, context, options);
		await withLock(() => appendToFile(block));
	});

	pi.on("tool_result", async (event, _ctx) => {
		if (!logFile) return;
		const toolName = (event as any).toolName;
		if (!QA_TOOLS.has(toolName)) return;
		const details = (event as any).details;
		const block = toolName === "quiz"
			? answerCalloutQuiz(details)
			: answerCalloutAsk(details);
		await withLock(() => appendToFile(block));
	});

	// --- Linking ---

	function link(resolved: string, ctx: any): number {
		logFile = resolved;
		pi.appendEntry("md-log", { file: resolved });
		const written = backfill(ctx);
		const theme = ctx.ui.theme;
		ctx.ui.setStatus(
			"md-log",
			theme.fg("accent", "🗒 ") + theme.fg("dim", path.basename(resolved)),
		);
		return written;
	}

	/**
	 * Non-interactive link, requested by other extensions over the event bus:
	 *   pi.events.emit("md-log:auto-link", { ctx, title, tags })
	 * Used by learn-mode when a real lesson starts (teach enters plan, practice
	 * starts) so the lesson is mirrored live from then on. Uses the last-used dir
	 * (default: first configured dir), never overwrites, no-op if already linked.
	 */
	function autoLink(ctx: any, title: string, tags: string[]): string | undefined {
		if (logFile) return undefined;
		const cfg = loadConfig();
		const dir: string = readJson(STATE_FILE)?.lastDir ?? cfg.dirs[0] ?? "raw/inbox/talks";
		const absDir = path.isAbsolute(expandHome(dir)) ? expandHome(dir) : path.join(cfg.vault, dir);
		const short = title.trim().length > 60 ? `${title.trim().slice(0, 60)}…` : title.trim();
		const base = sanitizeName(`${today()} ${short}`.trim()) || today();
		let stem = base;
		for (let i = 2; fs.existsSync(path.join(absDir, `${stem}.md`)); i++) stem = `${base} (${i})`;
		const file = path.join(absDir, `${stem}.md`);
		fs.mkdirSync(absDir, { recursive: true });
		fs.writeFileSync(file, frontmatter(stem, tags) + "\n", "utf-8");
		link(file, ctx);
		return file;
	}

	pi.events.on("md-log:auto-link", (data: any) => {
		if (!data?.ctx) return;
		try {
			const file = autoLink(data.ctx, String(data.title ?? ""), Array.isArray(data.tags) ? data.tags : []);
			if (file && data.ctx.hasUI) data.ctx.ui.notify(`Lesson log syncing to ${path.basename(file)} (/md-unlog to stop)`, "info");
		} catch (e: any) {
			if (data.ctx.hasUI) data.ctx.ui.notify(`md-log auto-sync failed: ${e?.message ?? e}`, "warning");
		}
	});

	const OTHER_DIR = "Other directory…";
	const NO_SAVE = "Don't save";

	/**
	 * Interactive: pick dir → name file → create with frontmatter → link + backfill.
	 * Returns the linked path, or a reason string prefixed with "!" on cancel/error.
	 */
	async function pickAndLink(ctx: any, title: string, tags: string[], once = false): Promise<{ file?: string; reason?: string }> {
		const cfg = loadConfig();
		const lastDir: string | undefined = readJson(STATE_FILE)?.lastDir;
		const dirs = [...new Set([...(lastDir ? [lastDir] : []), ...cfg.dirs])];

		const choice = await ctx.ui.select(
			`Save this session to Obsidian (${cfg.vault})?`,
			[...dirs, OTHER_DIR, NO_SAVE],
		);
		if (!choice || choice === NO_SAVE) return { reason: "user chose not to save" };

		let dir = choice;
		if (choice === OTHER_DIR) {
			const typed = (await ctx.ui.input("Directory (relative to vault, or absolute path):", "raw/inbox/talks"))?.trim();
			if (!typed) return { reason: "user cancelled" };
			dir = typed;
		}
		const absDir = path.isAbsolute(expandHome(dir)) ? expandHome(dir) : path.join(cfg.vault, dir);

		const defaultName = sanitizeName(`${today()} ${title}`.trim());
		const typedName = await ctx.ui.input(`Filename (${dir}/):`, defaultName);
		if (typedName === undefined || typedName === null) return { reason: "user cancelled" };
		const stem = sanitizeName((typedName.trim() || defaultName).replace(/\.md$/i, ""));
		if (!stem) return { reason: "empty filename" };
		const file = path.join(absDir, `${stem}.md`);

		if (fs.existsSync(file)) {
			const ok = await ctx.ui.confirm("File already exists", `${file}\nOverwrite the body with the current session (frontmatter is kept)?`);
			if (!ok) return { reason: "user declined to overwrite existing file" };
		} else {
			fs.mkdirSync(absDir, { recursive: true });
			fs.writeFileSync(file, frontmatter(stem, tags) + "\n", "utf-8");
		}

		try {
			fs.writeFileSync(STATE_FILE, JSON.stringify({ lastDir: dir }) + "\n", "utf-8");
		} catch {
			// non-fatal
		}
		if (once) {
			// One-shot snapshot: backfill into the file without linking (and without
			// disturbing an existing link, if any).
			const prev = logFile;
			logFile = file;
			try {
				backfill(ctx);
			} finally {
				logFile = prev;
			}
			return { file };
		}
		link(file, ctx);
		return { file };
	}

	// --- Tool (LLM-callable) ---

	pi.registerTool({
		name: "md_log_save",
		label: "Save to Obsidian",
		description:
			"Offer to save the whole current session (lesson) as a markdown note in the user's Obsidian vault. " +
			"Opens an interactive picker: the user chooses a directory (or 'don't save') and confirms the filename. " +
			"The full session is backfilled, and later messages keep being mirrored. No-op if a file is already linked.",
		promptSnippet: "md_log_save: Offer to save the session as an Obsidian note (user picks dir/filename)",
		promptGuidelines: [
			"Call md_log_save once when a teaching session wraps up (goal reached or the user signals ending), unless a log file is already linked. Do not ask a separate ask_user_question first — md_log_save itself lets the user choose 'don't save'.",
		],
		parameters: Type.Object({
			title: Type.String({ description: "Short topic title for the filename, in the session's language, e.g. 'Life of a MySQL query'" }),
			tags: Type.Optional(Type.Array(Type.String(), { description: "Optional Obsidian tags (no '#')" })),
		}),
		async execute(_toolCallId: string, params: any, _signal: any, _onUpdate: any, ctx: any) {
			const text = (t: string) => ({ content: [{ type: "text" as const, text: t }], details: {} });
			if (logFile) return text(`Already linked to ${logFile}; session is being mirrored there. Nothing to do.`);
			if (!ctx.hasUI) return text("No interactive UI available; cannot ask where to save.");
			try {
				const r = await pickAndLink(ctx, params.title ?? "", params.tags ?? []);
				return text(r.file ? `Saved and linked: ${r.file}` : `Not saved: ${r.reason}`);
			} catch (e: any) {
				return text(`Failed to save: ${e?.message ?? e}`);
			}
		},
	});

	// --- Commands ---

	pi.registerCommand("md-log", {
		description: "Mirror the session to a markdown file (no args: interactive picker)",
		handler: async (args, ctx: any) => {
			const filepath = args.trim();
			if (!filepath) {
				if (typeof ctx.isIdle === "function" && !ctx.isIdle()) {
					ctx.ui.notify("Wait for the agent to finish before linking.", "warning");
					return;
				}
				const r = await pickAndLink(ctx, "", []);
				if (r.file) ctx.ui.notify(`Linked: ${r.file}`, "success");
				return;
			}
			if (typeof ctx.isIdle === "function" && !ctx.isIdle()) {
				ctx.ui.notify("Wait for the agent to finish before linking.", "warning");
				return;
			}

			const resolved = path.isAbsolute(filepath) ? filepath : path.resolve(ctx.cwd, filepath);

			// The file must already exist — /md-log links into an existing note,
			// it never creates one. This avoids silently scattering new files
			// (and parent directories) around the vault from a typo'd path.
			if (!fs.existsSync(resolved)) {
				ctx.ui.notify(`File does not exist: ${resolved}`, "error");
				return;
			}
			if (!fs.statSync(resolved).isFile()) {
				ctx.ui.notify(`Not a file: ${resolved}`, "error");
				return;
			}

			const written = link(resolved, ctx);
			ctx.ui.notify(`Linked: ${resolved} (${written} entries backfilled)`, "success");
		},
	});

	pi.registerCommand("md-export", {
		description: "One-shot: export the session so far to a markdown file (no ongoing mirroring)",
		handler: async (_args, ctx: any) => {
			if (typeof ctx.isIdle === "function" && !ctx.isIdle()) {
				ctx.ui.notify("Wait for the agent to finish before exporting.", "warning");
				return;
			}
			const r = await pickAndLink(ctx, "", [], true);
			if (r.file) ctx.ui.notify(`Exported: ${r.file}`, "success");
		},
	});

	pi.registerCommand("md-unlog", {
		description: "Stop mirroring the session to a markdown file",
		handler: async (_args, ctx) => {
			if (!logFile) {
				ctx.ui.notify("No file linked", "warning");
				return;
			}
			const name = path.basename(logFile);
			logFile = null;
			pi.appendEntry("md-log", { file: null });
			ctx.ui.setStatus("md-log", undefined);
			ctx.ui.notify(`Unlinked: ${name}`, "info");
		},
	});

	// --- Backfill ---

	function backfill(ctx: any): number {
		if (!logFile) return 0;
		const entries: any[] = ctx.sessionManager.getEntries();
		if (entries.length === 0) return 0;

		const byId = new Map<string, any>();
		for (const e of entries) if (e.id) byId.set(e.id, e);

		// Active leaf = last entry that has an id (skip the session header).
		let leaf: any = null;
		for (let i = entries.length - 1; i >= 0; i--) {
			if (entries[i].id) {
				leaf = entries[i];
				break;
			}
		}
		if (!leaf) return 0;

		// Walk parent chain to root.
		const chain: any[] = [];
		let cur: any = leaf;
		const seen = new Set<string>();
		while (cur && cur.id && !seen.has(cur.id)) {
			seen.add(cur.id);
			chain.push(cur);
			cur = cur.parentId ? byId.get(cur.parentId) : null;
		}
		chain.reverse();

		// Track tool-call args from assistant messages so we can pair with results.
		const toolCallArgs = new Map<string, { name: string; args: any }>();

		const blocks: string[] = [];
		let count = 0;
		for (const entry of chain) {
			if (entry.type !== "message") continue;
			const msg = entry.message;
			if (!msg || !("role" in msg)) continue;
			count++;

			if (msg.role === "user") {
				const text = typeof msg.content === "string"
					? msg.content
					: Array.isArray(msg.content)
						? msg.content.filter((c: any) => c.type === "text").map((c: any) => c.text).join("\n")
						: "";
				const trimmed = stripSkillBlocks(text.trim());
				if (trimmed) blocks.push(userBlock(trimmed));
				continue;
			}

			if (msg.role === "assistant") {
				// Index tool calls for later pairing.
				for (const c of msg.content || []) {
					if (c.type === "toolCall" && QA_TOOLS.has(c.name)) {
						toolCallArgs.set(c.id, { name: c.name, args: c.arguments });
					}
				}
				const textParts = (msg.content || [])
					.filter((c: any) => c.type === "text")
					.map((c: any) => (c.text as string).trim())
					.filter((t: string) => t.length > 0);
				if (textParts.length > 0) blocks.push(assistantBlock(textParts.join("\n\n")));
				continue;
			}

			if (msg.role === "toolResult") {
				if (!QA_TOOLS.has(msg.toolName)) continue;
				const tc = toolCallArgs.get(msg.toolCallId);
				// Question block. For quiz, use the persisted result's `details.options`
				// — the TRUE post-shuffle display order the user actually saw — rather
				// than the original tool-call args, which are the pre-shuffle author
				// order and can mismatch what's on screen. ask_user_question never
				// shuffles, so its tool-call args are already the true order.
				if (tc) {
					const a = tc.args || {};
					const label = tc.name === "quiz" ? "Quiz" : "Question";
					const shuffled = msg.toolName === "quiz"
						? (msg.details?.options as Array<{ index: number; label: string }> | undefined)
						: undefined;
					const options = shuffled && shuffled.length > 0
						? shuffled.map((o) => ({ label: o.label }))
						: (Array.isArray(a.options) ? a.options : []);
					blocks.push(questionCallout(label, a.question || "", a.details?.trim() || undefined, options));
				}
				if (msg.toolName === "quiz") {
					blocks.push(answerCalloutQuiz(msg.details));
				} else {
					blocks.push(answerCalloutAsk(msg.details));
				}
				continue;
			}
		}

		if (blocks.length > 0) {
			// Keep the note's frontmatter (id/aliases/tags) — only the body is regenerated.
			const fm = existingFrontmatter(logFile);
			if (fm) blocks.unshift(fm);
			try {
				fs.writeFileSync(logFile, blocks.join("\n\n").replace(/^(---\n[\s\S]*?\n---)\n\n/, "$1\n") + "\n", "utf-8");
			} catch {
				// ignore
			}
		}
		return count;
	}
}
