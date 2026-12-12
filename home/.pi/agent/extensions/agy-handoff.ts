import type { ExtensionAPI, ExtensionCommandContext } from "@mariozechner/pi-coding-agent";
import { execFileSync, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { basename, join, resolve } from "node:path";

const MAX_TURNS = 8;
const MAX_MSG_CHARS = 1200;
const MAX_PICKER_ITEMS = 15;
const AGY_BRAIN_DIR = join(homedir(), ".gemini", "antigravity-cli", "brain");
const HANDOFF_TMP_DIR = "/tmp";
const HANDOFF_PREFIX = "pi-agy-handoff-";

function cwdHash(cwd: string): string {
	return createHash("sha1").update(resolve(cwd)).digest("hex").slice(0, 10);
}

function handoffPaths(cwd: string) {
	const key = `${basename(resolve(cwd)).replace(/[^a-zA-Z0-9._-]/g, "_")}-${cwdHash(cwd)}`;
	return {
		key,
		mdFile: join(HANDOFF_TMP_DIR, `${HANDOFF_PREFIX}${key}.md`),
		metaFile: join(HANDOFF_TMP_DIR, `${HANDOFF_PREFIX}${key}.meta.json`),
	};
}

function shellEscape(s: string): string {
	return `'${s.replace(/'/g, "'\\''")}'`;
}

function truncateText(text: string, maxChars: number): string {
	const trimmed = text.trim();
	if (trimmed.length <= maxChars) return trimmed;
	return `${trimmed.slice(0, maxChars)}\n…(truncated)`;
}

function oneLinePreview(text: string, maxChars = 54): string {
	const clean = text.replace(/\s+/g, " ").trim();
	return clean.length <= maxChars ? clean : `${clean.slice(0, maxChars - 1)}…`;
}

function formatShortTime(mtimeMs: number): string {
	const d = new Date(mtimeMs);
	const pad = (n: number) => String(n).padStart(2, "0");
	return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

function getGitSnapshot(cwd: string): string {
	const run = (args: string[]) => {
		try {
			return execFileSync("git", args, {
				cwd,
				encoding: "utf8",
				timeout: 3000,
				stdio: ["ignore", "pipe", "ignore"],
			}).trim();
		} catch {
			return "";
		}
	};

	const branch = run(["rev-parse", "--abbrev-ref", "HEAD"]);
	if (!branch) return "";

	const status = run(["status", "-s"]);
	const diffStat = run(["diff", "--stat"]);
	const lines = [`Branch: \`${branch}\``];
	if (status) lines.push("```text\n" + status.split("\n").slice(0, 30).join("\n") + "\n```");
	if (diffStat) lines.push("```text\n" + diffStat.split("\n").slice(0, 30).join("\n") + "\n```");
	if (!status && !diffStat) lines.push("Working tree clean.");
	return lines.join("\n");
}

function extractPiText(content: unknown): string {
	if (typeof content === "string") return content.trim();
	if (!Array.isArray(content)) return "";
	const parts: string[] = [];
	for (const block of content) {
		if (block && typeof block === "object" && (block as any).type === "text" && typeof (block as any).text === "string") {
			const t = (block as any).text.trim();
			if (t) parts.push(t);
		}
	}
	return parts.join("\n").trim();
}

function stripSkillPreambles(text: string): string {
	return text.replace(/<skill\b[\s\S]*?<\/skill>\s*/g, "").trim();
}

function extractPiSessionSnapshot(sessionFile: string): { compaction: string; turns: Array<{ role: string; text: string }> } {
	let compaction = "";
	const turns: Array<{ role: string; text: string }> = [];
	if (!sessionFile || !existsSync(sessionFile)) return { compaction, turns };

	const lines = readFileSync(sessionFile, "utf8").split("\n");
	for (const line of lines) {
		if (!line.trim()) continue;
		let entry: any;
		try {
			entry = JSON.parse(line);
		} catch {
			continue;
		}
		if (entry.type === "compaction" && typeof entry.summary === "string") {
			compaction = entry.summary.trim();
			continue;
		}
		if (entry.type !== "message" || !entry.message) continue;
		const role = entry.message.role;
		if (role !== "user" && role !== "assistant") continue;
		let text = extractPiText(entry.message.content);
		if (role === "user") text = stripSkillPreambles(text);
		if (!text) continue;
		turns.push({ role, text: truncateText(text, MAX_MSG_CHARS) });
	}

	return { compaction, turns: turns.slice(-MAX_TURNS) };
}

function cleanAgyUserInput(raw: string): string {
	const reqMatches = [...raw.matchAll(/<USER_REQUEST>\s*([\s\S]*?)\s*<\/USER_REQUEST>/g)]
		.map((m) => m[1].trim())
		.filter(Boolean);
	if (reqMatches.length > 0) return reqMatches.join("\n");
	return raw
		.replace(/<ADDITIONAL_METADATA>[\s\S]*?<\/ADDITIONAL_METADATA>/g, "")
		.replace(/<USER_SETTINGS_CHANGE>[\s\S]*?<\/USER_SETTINGS_CHANGE>/g, "")
		.trim();
}

function resolveAgyTranscriptById(id: string): { conversationId: string; transcriptPath: string } | null {
	const logsDir = join(AGY_BRAIN_DIR, id, ".system_generated", "logs");
	const full = join(logsDir, "transcript_full.jsonl");
	const compact = join(logsDir, "transcript.jsonl");
	if (existsSync(full)) return { conversationId: id, transcriptPath: full };
	if (existsSync(compact)) return { conversationId: id, transcriptPath: compact };
	return null;
}

function readAgyFirstPromptPreview(transcriptPath: string): string {
	try {
		const raw = readFileSync(transcriptPath, "utf8");
		const firstLine = raw.split("\n", 1)[0];
		if (!firstLine) return "";
		const entry = JSON.parse(firstLine);
		if (entry.type === "USER_INPUT" && typeof entry.content === "string") {
			return oneLinePreview(cleanAgyUserInput(entry.content));
		}
	} catch {}
	return "";
}

type PullSource =
	| {
			kind: "agy";
			id: string;
			conversationId: string;
			transcriptPath: string;
			repoTag?: string;
			isCurrentRepo?: boolean;
			mtimeMs: number;
			preview: string;
	  }
	| {
			kind: "md";
			id: string;
			mdPath: string;
			repoTag?: string;
			isCurrentRepo?: boolean;
			mtimeMs: number;
			preview: string;
	  };

function parseRepoNameFromHandoffFile(filename: string): string {
	// pi-agy-handoff-<repo>-<10charhash>.(md|meta.json)
	const stripped = filename
		.replace(new RegExp(`^${HANDOFF_PREFIX}`), "")
		.replace(/\.(meta\.json|md)$/, "");
	return stripped.replace(/-[0-9a-f]{10}$/, "") || stripped;
}

function discoverPullSources(cwd: string): PullSource[] {
	const current = handoffPaths(cwd);
	const sources: PullSource[] = [];
	const seenConvIds = new Set<string>();

	// 1. Discover repo handoffs in /tmp (meta.json linked to agy + standalone .md snapshots)
	try {
		const files = readdirSync(HANDOFF_TMP_DIR).filter((f) => f.startsWith(HANDOFF_PREFIX));
		const metaKeys = new Set<string>();

		for (const f of files) {
			if (!f.endsWith(".meta.json")) continue;
			const fullPath = join(HANDOFF_TMP_DIR, f);
			try {
				const meta = JSON.parse(readFileSync(fullPath, "utf8")) as {
					conversationId?: string;
					transcriptPath?: string;
					lastAssistantMessage?: string;
				};
				let transcriptPath = meta.transcriptPath;
				if (transcriptPath && existsSync(transcriptPath)) {
					const fullT = join(resolve(transcriptPath, ".."), "transcript_full.jsonl");
					if (existsSync(fullT)) transcriptPath = fullT;
				} else if (meta.conversationId) {
					transcriptPath = resolveAgyTranscriptById(meta.conversationId)?.transcriptPath;
				}
				if (!transcriptPath || !existsSync(transcriptPath)) continue;

				const convId = meta.conversationId ?? basename(resolve(transcriptPath, "../../.."));
				const repoTag = parseRepoNameFromHandoffFile(f);
				const isCurrentRepo = fullPath === current.metaFile;
				const mtimeMs = statSync(transcriptPath).mtimeMs;
				const preview =
					oneLinePreview(meta.lastAssistantMessage ?? "") || readAgyFirstPromptPreview(transcriptPath);

				metaKeys.add(f.replace(/\.meta\.json$/, ""));
				seenConvIds.add(convId);
				sources.push({
					kind: "agy",
					id: convId,
					conversationId: convId,
					transcriptPath,
					repoTag,
					isCurrentRepo,
					mtimeMs,
					preview,
				});
			} catch {}
		}

		for (const f of files) {
			if (!f.endsWith(".md")) continue;
			const baseKey = f.replace(/\.md$/, "");
			const fullPath = join(HANDOFF_TMP_DIR, f);
			try {
				const repoTag = parseRepoNameFromHandoffFile(f);
				const isCurrentRepo = fullPath === current.mdFile;
				const mtimeMs = statSync(fullPath).mtimeMs;
				const firstNonEmpty =
					readFileSync(fullPath, "utf8")
						.split("\n")
						.find((l) => l.trim() && !l.startsWith("#") && !l.startsWith("- ")) ?? "";
				sources.push({
					kind: "md",
					id: fullPath,
					mdPath: fullPath,
					repoTag: metaKeys.has(baseKey) ? `${repoTag} (md)` : repoTag,
					isCurrentRepo,
					mtimeMs,
					preview: oneLinePreview(firstNonEmpty || basename(fullPath)),
				});
			} catch {}
		}
	} catch {}

	// 2. Discover recent direct agy conversations from ~/.gemini/antigravity-cli/brain/
	if (existsSync(AGY_BRAIN_DIR)) {
		const directAgy: Array<{ conversationId: string; transcriptPath: string; mtimeMs: number }> = [];
		for (const entry of readdirSync(AGY_BRAIN_DIR)) {
			if (seenConvIds.has(entry)) continue;
			const found = resolveAgyTranscriptById(entry);
			if (!found) continue;
			try {
				directAgy.push({ ...found, mtimeMs: statSync(found.transcriptPath).mtimeMs });
			} catch {}
		}
		directAgy.sort((a, b) => b.mtimeMs - a.mtimeMs);
		for (const item of directAgy.slice(0, MAX_PICKER_ITEMS)) {
			sources.push({
				kind: "agy",
				id: item.conversationId,
				conversationId: item.conversationId,
				transcriptPath: item.transcriptPath,
				mtimeMs: item.mtimeMs,
				preview: readAgyFirstPromptPreview(item.transcriptPath),
			});
		}
	}

	// Sort: current repo handoffs first, then most recently updated
	sources.sort((a, b) => {
		if (Boolean(a.isCurrentRepo) !== Boolean(b.isCurrentRepo)) {
			return a.isCurrentRepo ? -1 : 1;
		}
		return b.mtimeMs - a.mtimeMs;
	});

	return sources.slice(0, MAX_PICKER_ITEMS);
}

function formatSourceLabel(src: PullSource): string {
	const star = src.isCurrentRepo ? "★ " : "";
	const time = formatShortTime(src.mtimeMs);
	if (src.kind === "md") {
		const tag = src.repoTag ? `md:${src.repoTag}` : "md";
		return `${star}[${tag}] ${time} · ${basename(src.mdPath)}${src.preview ? ` — ${src.preview}` : ""}`;
	}
	const tag = src.repoTag ? `repo:${src.repoTag}` : "agy";
	return `${star}[${tag}] ${time} · ${src.conversationId.slice(0, 8)}${src.preview ? ` — ${src.preview}` : ""}`;
}

function extractAgyTranscriptSnapshot(transcriptPath: string): Array<{ role: string; text: string }> {
	const turns: Array<{ role: string; text: string }> = [];
	const lines = readFileSync(transcriptPath, "utf8").split("\n");
	for (const line of lines) {
		if (!line.trim()) continue;
		let entry: any;
		try {
			entry = JSON.parse(line);
		} catch {
			continue;
		}
		if (entry.type === "USER_INPUT" && typeof entry.content === "string") {
			const text = cleanAgyUserInput(entry.content);
			if (text) turns.push({ role: "user", text: truncateText(text, MAX_MSG_CHARS) });
		} else if (entry.type === "PLANNER_RESPONSE" && typeof entry.content === "string" && entry.content.trim()) {
			turns.push({ role: "assistant", text: truncateText(entry.content, MAX_MSG_CHARS) });
		}
	}
	return turns.slice(-MAX_TURNS);
}

export default function agyHandoffExtension(pi: ExtensionAPI) {
	function deliverSourceToPi(source: PullSource, cwd: string, ctx: ExtensionCommandContext) {
		const gitSnap = getGitSnapshot(cwd);

		if (source.kind === "md") {
			const mdContent = truncateText(readFileSync(source.mdPath, "utf8"), 8000);
			const sections = [
				`# Handoff from markdown → pi`,
				`- Source file: \`${source.mdPath}\``,
				...(gitSnap ? ["", "## Current Git State", gitSnap] : []),
				"",
				mdContent,
				"",
				"Please treat the above handoff snapshot as context and continue from here.",
			];
			pi.sendMessage(
				{
					customType: "agy_handoff_return",
					content: sections.join("\n"),
					display: true,
				},
				{ triggerTurn: false },
			);
			ctx.ui.notify(`Imported handoff file ${basename(source.mdPath)} into the current session.`, "info");
			return;
		}

		const turns = extractAgyTranscriptSnapshot(source.transcriptPath);
		const sections: string[] = [
			`# Handoff from agy → pi`,
			`- Antigravity conversation: \`${source.conversationId}\``,
			`- Full transcript (read if deeper detail needed): \`${source.transcriptPath}\``,
		];

		if (gitSnap) {
			sections.push("", "## Current Git State", gitSnap);
		}
		if (turns.length > 0) {
			sections.push("", `## Recent agy Progress (last ${turns.length} messages)`);
			for (const t of turns) {
				sections.push(`### ${t.role === "user" ? "User" : "agy"}\n${t.text}`);
			}
		} else {
			sections.push("", "(No text turns found in transcript.)");
		}
		sections.push("", "Please treat the above as completed context since the last pause and continue from here.");

		pi.sendMessage(
			{
				customType: "agy_handoff_return",
				content: sections.join("\n"),
				display: true,
			},
			{ triggerTurn: false },
		);
		ctx.ui.notify(`Pulled the latest ${turns.length} updates from agy (${source.conversationId.slice(0, 8)}) into the current session.`, "info");
	}

	// /to-agy [note] — snapshot current pi session (0 tokens) and open interactive agy
	pi.registerCommand("to-agy", {
		description: "Hand off current pi session to interactive agy (zero Claude tokens; safe to close pi)",
		handler: async (args: string, ctx: ExtensionCommandContext) => {
			const cwd = ctx.cwd;
			const sessionFile = ctx.sessionManager.getSessionFile() ?? "";
			const note = args.trim();
			const { mdFile, metaFile } = handoffPaths(cwd);

			const { compaction, turns } = extractPiSessionSnapshot(sessionFile);
			const gitSnap = getGitSnapshot(cwd);

			const sections: string[] = [
				`# Handoff from pi → agy`,
				`- Workspace: \`${cwd}\``,
				...(sessionFile ? [`- Source pi session (read if extra detail needed): \`${sessionFile}\``] : []),
				...(note ? ["", "## Immediate Next Focus", note] : []),
			];

			if (gitSnap) {
				sections.push("", "## Git State", gitSnap);
			}
			if (compaction) {
				sections.push("", "## Prior Session Summary", truncateText(compaction, 2000));
			}
			if (turns.length > 0) {
				sections.push("", `## Recent Conversation (last ${turns.length} messages)`);
				for (const t of turns) {
					sections.push(`### ${t.role === "user" ? "User" : "Assistant"}\n${t.text}`);
				}
			}

			// Always overwrite (fixed-size sliding snapshot, never appends)
			writeFileSync(mdFile, sections.join("\n") + "\n", "utf8");

			const prompt = note
				? `Read the handoff snapshot ${mdFile} and take over the current task. Focus: ${note}. If you need more context, consult the original pi session file referenced inside. First briefly confirm your understanding of the current state and next steps, then keep working.`
				: `Read the handoff snapshot ${mdFile} and take over the current task (consult the original pi session file referenced inside if you need more detail). First briefly confirm the current state and next steps, then continue.`;

			const shellCmd = [
				`cd ${shellEscape(cwd)}`,
				`&& PI_AGY_META_FILE=${shellEscape(metaFile)} PI_AGY_AUTO_EXIT=0 agy -i ${shellEscape(prompt)}`,
			].join(" ");

			if (process.env.TMUX) {
				const res = spawnSync("tmux", ["new-window", "-n", "agy", "-c", cwd, "bash", "-lc", shellCmd], {
					encoding: "utf8",
				});
				if (res.status === 0) {
					ctx.ui.notify(
						`Opened tmux window "agy" to take over (snapshot written to ${mdFile}). You can now safely close pi; later, run /from-agy in pi to pick it back up.`,
						"info",
					);
					return;
				}
			}

			pi.sendMessage(
				{
					customType: "agy_handoff_info",
					content:
						`Handoff snapshot written to \`${mdFile}\`.\nRun this command to continue in agy:\n\n\`\`\`bash\n${shellCmd}\n\`\`\``,
					display: true,
				},
				{ triggerTurn: false },
			);
		},
	});

	// /from-agy [latest | conversation-id | path/to/file.md] — interactive picker (like /resume) or direct pull
	pi.registerCommand("from-agy", {
		description: "Pull agy conversation or handoff .md into pi (/from-agy for picker, or pass latest/id/path.md)",
		getArgumentCompletions: (argumentPrefix: string) => {
			if (argumentPrefix.includes(" ")) return null;
			const q = argumentPrefix.trim().toLowerCase();
			const sources = discoverPullSources(process.cwd());
			const items = [
				{
					value: "latest",
					label: "latest",
					description: "Directly pull the latest matching repo/agy session without picker",
				},
				...sources.map((src) => ({
					value: src.id,
					label: src.kind === "md" ? basename(src.mdPath) : src.conversationId.slice(0, 8),
					description: formatSourceLabel(src),
				})),
			];
			if (!q) return items;
			const filtered = items.filter(
				(i) => i.value.toLowerCase().includes(q) || i.description.toLowerCase().includes(q),
			);
			return filtered.length > 0 ? filtered : null;
		},
		handler: async (args: string, ctx: ExtensionCommandContext) => {
			const cwd = ctx.cwd;
			const arg = args.trim();

			// Direct path to any .md file
			if (arg && (arg.endsWith(".md") || existsSync(resolve(cwd, arg)))) {
				const mdPath = resolve(cwd, arg);
				if (!existsSync(mdPath)) {
					ctx.ui.notify(`File not found: ${mdPath}`, "warning");
					return;
				}
				deliverSourceToPi(
					{
						kind: "md",
						id: mdPath,
						mdPath,
						mtimeMs: statSync(mdPath).mtimeMs,
						preview: "",
					},
					cwd,
					ctx,
				);
				return;
			}

			// Direct conversation ID (exact or prefix match)
			if (arg && arg !== "latest") {
				const exact = resolveAgyTranscriptById(arg);
				if (exact) {
					deliverSourceToPi(
						{
							kind: "agy",
							id: exact.conversationId,
							conversationId: exact.conversationId,
							transcriptPath: exact.transcriptPath,
							mtimeMs: statSync(exact.transcriptPath).mtimeMs,
							preview: "",
						},
						cwd,
						ctx,
					);
					return;
				}
				const matched = discoverPullSources(cwd).find(
					(s) =>
						s.id.startsWith(arg) ||
						(s.repoTag && s.repoTag.toLowerCase() === arg.toLowerCase()),
				);
				if (matched) {
					deliverSourceToPi(matched, cwd, ctx);
					return;
				}
				ctx.ui.notify(`No matching agy session or repo handoff found: ${arg}`, "warning");
				return;
			}

			const sources = discoverPullSources(cwd);
			if (sources.length === 0) {
				ctx.ui.notify("No agy sessions or handoff .md files found.", "warning");
				return;
			}

			// /from-agy latest or non-interactive mode: grab top match immediately
			if (arg === "latest" || !ctx.hasUI) {
				deliverSourceToPi(sources[0], cwd, ctx);
				return;
			}

			// Interactive picker (like /resume): pick repo handoff, .md snapshot, or recent agy session
			const labelToSource = new Map<string, PullSource>();
			const options = sources.map((src) => {
				const label = formatSourceLabel(src);
				labelToSource.set(label, src);
				return label;
			});

			const chosen = await ctx.ui.select("Pull context from agy / handoff (.md)", options);
			if (!chosen) return;
			const picked = labelToSource.get(chosen);
			if (!picked) return;

			deliverSourceToPi(picked, cwd, ctx);
		},
	});
}
