/**
 * learn-mode — keeps the teach / practice skills on the rails in long sessions.
 *
 * Problem: a skill's SKILL.md is read once at the start; 50k tokens later its
 * rules are diluted, and after compaction they may be gone entirely. LearnHarness
 * solves this with phase-specific system prompts and tools that enforce the
 * process (probe_done, plan_init, nodeId/type on every question). This is the
 * pi port of that idea:
 *
 *   1. A `learn_mode` system-prompt SECTION (survives compaction) carrying the
 *      current mode/phase, a compact phase rule card, and the durable lesson
 *      state (goal, assessment, map, open uncertainties).
 *   2. A one-line phase reminder appended to every quiz / ask_user_question
 *      result — i.e. exactly when the model decides its next move.
 *   3. A `lesson_state` tool that moves between phases with LearnHarness-style
 *      gates: plan needs goal+assessment; teach needs a map and can't start in
 *      the same run the plan was presented (presenting ends the turn).
 *   4. Drift detection: replies in the teach phase that end without any quiz
 *      (lecturing without checking) are counted and flagged in the section.
 *
 * Activation: automatically when the model reads .../teach/SKILL.md or
 * .../practice/SKILL.md, or on `/skill:teach` / `/skill:practice`.
 * Command: /learn [off|teach|practice|status]
 */

import type { ExtensionAPI, ExtensionContext } from "@mariozechner/pi-coding-agent";
import { Type } from "@sinclair/typebox";

type Mode = "off" | "teach" | "practice";
type Phase = "probe" | "plan" | "teach" | "wrapup";

interface LearnState {
	mode: Mode;
	phase: Phase;
	skillPath?: string;
	goal?: string;
	title?: string; // short topic title, used for the lesson log filename
	logRequested?: boolean; // md-log auto-link already requested for this lesson
	assessment?: string;
	map?: string;
	flags: string[]; // open uncertainties to revisit
	noCheckStreak: number; // consecutive teach-phase replies without a quiz
}

const ENTRY = "learn-mode";
const SECTION = "learn_mode";
const DEFAULT_SKILL: Record<Exclude<Mode, "off">, string> = {
	teach: "~/.agents/skills/learn/teach/SKILL.md",
	practice: "~/.agents/skills/learn/practice/SKILL.md",
};

const fresh = (): LearnState => ({ mode: "off", phase: "probe", flags: [], noCheckStreak: 0 });

// ── Rule cards ──────────────────────────────────────────────────────────────

const TEACH_CARDS: Record<Phase, string> = {
	probe: `PHASE: PROBE — measure, don't teach.
- Goal via ask_user_question until it's concrete enough to guide the lesson.
- Level via quiz: check what he holds first — zettel/ cards (his own words), Anki stats (anki_stats.py), past ## Propositions and ## Practice record (rg the vault's raw/inbox/talks) — as hypotheses to confirm. Start near the high end; binary-search the edge per strand; short questions where different mental models pick differently.
- His note (thinking out loud, confidence %) is primary evidence — read it fully.
- Stop when there's enough to plan; don't escalate just to force a miss; never report an untested boundary as a finding.
- Exit: write the per-strand assessment in chat, then lesson_state({phase:"plan", goal, assessment, title}) — this also starts the live lesson log.`,
	plan: `PHASE: PLAN — think hard; this decides the lesson.
- Scope the field; dispatch researcher wherever your picture is unclear.
- Minimal tree: prune what he holds, cut what's off-path. Stress-test every root: unconditional truth FOR HIM, or a disguised theorem?
- Present: approach in prose + mermaid map (landmarks, not lessons). Then END YOUR TURN and wait for his go-ahead. Never teach in the presenting turn.
- After he approves: lesson_state({phase:"teach", map}).`,
	teach: `PHASE: TEACH — one reasoning step at a time.
- Cycle: PREDICT (quiz on the next, untaught step) → open by resolving his prediction → teach ONE step → CHECK (quiz) → miss = diagnose + repair before building anything on it.
- Check = answerable from the session, applied (not recitation), each wrong option a specific wrong model.
- No meta-narration, no "Node N" headings, no labelled Motivate/Establish segments. Connections flow in the prose.
- Quote his own words back when they become relevant. Several questions from him → quote and answer each.
- Map wrong about him? Redraw it, lesson_state({map}). Real fork? ask_user_question. Doubt about a fact? researcher BEFORE saying it. Dynamic concept? demo skill.
- Never rush a repair with a wall of text.`,
	wrapup: `PHASE: WRAP-UP.
- Recap by walking the final map; revisit every open uncertainty.
- Write ## Propositions from what was ACTUALLY taught (true propositions only; misconceptions as their corrections; follows/supports edges; one level word each).
- Zettel: do NOT create or propose cards. Ask which moment was an「原来如此 / 以前想错了」for him; remind him to create it himself (zk zn \"命题\"), blind-write 我的理解, then ask for 挑刺 (vault zettel skill). Point to existing cards this lesson contradicts.
- Suggest practice if worth it. md_log_save only if the lesson isn't already mirrored. Then lesson_state({mode:"off"}).`,
};

const PRACTICE_CARD = `MODE: PRACTICE — make held knowledge come to mind unaided.
- One problem at a time. Before posing: solve it, shortcut-hunt it, write the committed solution to /tmp/practice/<topic>/pNN.md.
- Never announce the target. Interleave targets; recall → discrimination → composition per target.
- Stuck: diagnose the FIRST failing question in his trace; one hint rung per request (R0 redirect … R5 worked step). Verification nudge before correction. Statement repair is free.
- Wrong claim: plain verdict + localize the first break, no correction. Right: confirm + credit the load-bearing move, one line.
- Conclude only when solved or he gives up → reveal committed solution → END TURN. Next problem only on his explicit go-ahead.
- Before ending: retest every miss / R3+ / surrendered item in a fresh surface. Then readout + ## Practice record (one line per target: unaided | hinted Rn | rescued | failing, miss class + what broke; Misconceptions line). Session is already mirrored to the vault.`;

function quickReminder(s: LearnState): string {
	if (s.mode === "practice")
		return "[learn-mode · practice] One rung per hint request · plain verdicts · never announce the target · conclude only when solved/given up, then wait for his go-ahead.";
	switch (s.phase) {
		case "probe":
			return "[learn-mode · probe] Read his note as evidence. Next: the most informative question for a goal-relevant strand — or stop and write the assessment if you can plan. Don't teach yet.";
		case "plan":
			return "[learn-mode · plan] Present prose + map, then END TURN and wait for approval.";
		case "teach":
			return "[learn-mode · teach] React to his answer + note (miss → repair before building). Then: next PREDICT → one step → CHECK. No meta-narration.";
		case "wrapup":
			return "[learn-mode · wrapup] Recap, open uncertainties, ## Propositions, zettel hand-off (he decides; you never create cards), then lesson_state off.";
	}
}

function sectionText(s: LearnState): string {
	const lines: string[] = [];
	lines.push(
		`Active learning session — mode: ${s.mode}${s.mode === "teach" ? `, phase: ${s.phase}` : ""}. These rules come from the ${s.mode} skill and stay in force for the whole session.`,
	);
	lines.push(
		`If the full skill text is no longer in your context (e.g. after compaction), re-read it before continuing: ${s.skillPath ?? DEFAULT_SKILL[s.mode as Exclude<Mode, "off">]}`,
	);
	lines.push("");
	lines.push(s.mode === "teach" ? TEACH_CARDS[s.phase] : PRACTICE_CARD);
	if (s.mode === "teach") {
		const state: string[] = [];
		if (s.goal) state.push(`Goal: ${s.goal}`);
		if (s.assessment) state.push(`Assessment:\n${s.assessment}`);
		if (s.map) state.push(`Current map:\n${s.map}`);
		if (s.flags.length) state.push(`Open uncertainties (revisit before wrap-up):\n${s.flags.map((f, i) => `  ${i + 1}. ${f}`).join("\n")}`);
		if (state.length) {
			lines.push("");
			lines.push("Lesson state (durable — survives compaction):");
			lines.push(...state);
		}
		if (s.phase === "teach" && s.noCheckStreak >= 2) {
			lines.push("");
			lines.push(
				`⚠ Your last ${s.noCheckStreak} replies ended without any quiz. Unless you were only answering his side questions, you are lecturing without checking — return to predict → step → check.`,
			);
		}
	}
	return lines.join("\n");
}

// ── Extension ───────────────────────────────────────────────────────────────

export default function (pi: ExtensionAPI) {
	let state: LearnState = fresh();
	let runId = 0;
	let planRunId = -1;
	let quizThisRun = false;

	const persist = () => pi.appendEntry(ENTRY, { ...state, flags: [...state.flags] });

	const reconstruct = (ctx: ExtensionContext) => {
		state = fresh();
		for (const e of ctx.sessionManager.getBranch() as any[]) {
			if (e.type === "custom" && e.customType === ENTRY && e.data) state = { ...fresh(), ...e.data };
		}
		updateStatus(ctx);
	};

	const updateStatus = (ctx: ExtensionContext) => {
		if (!ctx.hasUI) return;
		ctx.ui.setStatus(
			"learn-mode",
			state.mode === "off" ? undefined : state.mode === "teach" ? `📚 teach·${state.phase}` : "📚 practice",
		);
	};

	const activate = (mode: Exclude<Mode, "off">, ctx: ExtensionContext, skillPath?: string) => {
		if (state.mode === mode) return;
		state = { ...fresh(), mode, skillPath: skillPath ?? DEFAULT_SKILL[mode] };
		persist();
		updateStatus(ctx);
	};

	pi.on("session_start", async (_e, ctx) => reconstruct(ctx));
	pi.on("session_tree", async (_e, ctx) => reconstruct(ctx));

	// Activation via /skill:teach or /skill:practice
	pi.on("input", async (event, ctx) => {
		const m = /^\/skill:(teach|practice)\b/.exec(event.text.trim());
		if (m) activate(m[1] as "teach" | "practice", ctx);
		return { action: "continue" };
	});

	// Inject the section at the start of every run
	pi.on("before_agent_start", async (event, _ctx) => {
		if (event.messageType === "user") runId++;
		quizThisRun = false;
		const opts = event.systemPromptOptions as any;
		opts.sections ??= {};
		if (state.mode === "off") {
			if (SECTION in opts.sections) delete opts.sections[SECTION];
		} else {
			opts.sections[SECTION] = sectionText(state);
		}
	});

	// Activation via reading the skill file; phase reminder on every answer
	pi.on("tool_result", async (event, ctx) => {
		if (event.toolName === "read") {
			const p = String((event.input as any)?.path ?? "");
			const m = /(?:^|\/)(teach|practice)\/SKILL\.md$/.exec(p);
			if (m && !event.isError) activate(m[1] as "teach" | "practice", ctx, p);
			return;
		}
		if (state.mode === "off") return;
		if (event.toolName !== "quiz" && event.toolName !== "ask_user_question") return;
		if (event.toolName === "quiz") quizThisRun = true;
		return { content: [...(event.content ?? []), { type: "text" as const, text: `\n${quickReminder(state)}` }] };
	});

	// Drift detection: a teach-phase reply that ends without any quiz
	pi.on("agent_end", async (_event, ctx) => {
		if (state.mode !== "teach" || state.phase !== "teach") return;
		const next = quizThisRun ? 0 : state.noCheckStreak + 1;
		if (next !== state.noCheckStreak) {
			state.noCheckStreak = next;
			persist();
			updateStatus(ctx);
		}
	});

	pi.registerTool({
		name: "lesson_state",
		label: "Lesson state",
		description:
			"Record lesson progress during a teach/practice session: move between phases (probe → plan → teach → wrapup), store the goal, the probe assessment, the current dependency map (mermaid), and open uncertainties. Stored state is re-injected into the system prompt every turn and survives compaction. Gates: phase 'plan' requires goal + assessment; phase 'teach' requires a map and cannot be entered in the same turn the plan was presented. Use mode:'off' to end the session.",
		promptSnippet: "Record teach/practice phase transitions and durable lesson state (goal, assessment, map, uncertainties)",
		parameters: Type.Object({
			mode: Type.Optional(Type.Union([Type.Literal("teach"), Type.Literal("practice"), Type.Literal("off")])),
			phase: Type.Optional(
				Type.Union([Type.Literal("probe"), Type.Literal("plan"), Type.Literal("teach"), Type.Literal("wrapup")]),
			),
			goal: Type.Optional(Type.String({ description: "The concrete learning goal" })),
			title: Type.Optional(
				Type.String({
					description:
						"Short topic title in the session's language (used as the lesson log filename when the lesson formally starts), e.g. 'TLS 1.3 handshake'",
				}),
			),
			assessment: Type.Optional(
				Type.String({ description: "Per strand: what he reasons from, how he connects ideas, where it runs out, what's unverified" }),
			),
			map: Type.Optional(Type.String({ description: "Current dependency map as a mermaid graph TD block" })),
			flag: Type.Optional(Type.String({ description: "An uncertainty to remember and revisit before wrap-up" })),
			resolve_flag: Type.Optional(Type.Number({ description: "1-based index of an open uncertainty that is now resolved" })),
		}),
		async execute(_id, params, _signal, _onUpdate, ctx) {
			const err = (text: string) => ({ content: [{ type: "text" as const, text }], details: {}, isError: true });
			const p = params as any;

			if (p.mode === "off") {
				state = fresh();
				persist();
				updateStatus(ctx);
				return { content: [{ type: "text" as const, text: "Learning session ended; learn-mode off." }], details: {} };
			}
			if (p.mode && p.mode !== state.mode) activate(p.mode, ctx);
			if (state.mode === "off") return err("No learning session is active. Pass mode:'teach' or mode:'practice' first.");

			if (p.goal) state.goal = p.goal;
			if (p.assessment) state.assessment = p.assessment;
			if (p.map) state.map = p.map;
			if (p.flag) state.flags.push(p.flag);
			if (p.resolve_flag) {
				const i = p.resolve_flag - 1;
				if (i < 0 || i >= state.flags.length) return err(`No open uncertainty #${p.resolve_flag}.`);
				state.flags.splice(i, 1);
			}

			if (p.phase && state.mode === "teach" && p.phase !== state.phase) {
				if (p.phase === "plan" && (!state.goal || !state.assessment))
					return err("Rejected: phase 'plan' needs both a concrete goal and a written assessment (pass goal + assessment).");
				if (p.phase === "teach") {
					if (!state.map) return err("Rejected: phase 'teach' needs the approved map (pass map).");
					if (planRunId === runId)
						return err(
							"Rejected: the plan was presented in this same turn. Presenting ends your turn — wait for his go-ahead, then enter 'teach'.",
						);
				}
				if (p.phase === "plan") planRunId = runId;
				state.phase = p.phase;
				state.noCheckStreak = 0;
			}

			if (p.title) state.title = p.title;

			// A real lesson has started → ask md-log to mirror it live (silent, no picker).
			// teach: on entering plan (goal is concrete). practice: once a topic is known.
			const started =
				(state.mode === "teach" && state.phase !== "probe") || (state.mode === "practice" && !!(state.title || state.goal));
			let logNote = "";
			if (started && !state.logRequested) {
				state.logRequested = true;
				const topic = state.title || state.goal || "";
				pi.events.emit("md-log:auto-link", {
					ctx,
					title: state.mode === "practice" ? `Practice · ${topic}` : topic,
					tags: [state.mode === "practice" ? "practice" : "teach", "recall"],
				});
				logNote = "\nLesson log: mirroring to the vault has started (md-log); md_log_save at the end will be a no-op.";
			}

			persist();
			updateStatus(ctx);
			const card = state.mode === "teach" ? TEACH_CARDS[state.phase] : PRACTICE_CARD;
			return {
				content: [{ type: "text" as const, text: `Recorded. mode=${state.mode}${state.mode === "teach" ? ` phase=${state.phase}` : ""}${logNote}\n\n${card}` }],
				details: {},
			};
		},
	});

	pi.registerCommand("learn", {
		description: "learn-mode: /learn [status|off|teach|practice]",
		handler: async (args, ctx) => {
			const a = (args ?? "").trim();
			if (a === "off") {
				state = fresh();
				persist();
			} else if (a === "teach" || a === "practice") {
				activate(a, ctx);
			}
			updateStatus(ctx);
			const summary =
				state.mode === "off"
					? "learn-mode: off"
					: `learn-mode: ${state.mode}${state.mode === "teach" ? ` · phase ${state.phase}` : ""}` +
						`${state.goal ? ` · goal: ${state.goal}` : ""}` +
						`${state.flags.length ? ` · ${state.flags.length} open uncertainties` : ""}` +
						`${state.noCheckStreak ? ` · ${state.noCheckStreak} replies without a check` : ""}`;
			ctx.ui.notify(summary, "info");
		},
	});
}
