/**
 * claude-limits — passively track Claude 5h / 7d unified rate limits from
 * Anthropic HTTP response headers and publish them as pi-footer event widgets.
 *
 * Safety design:
 *   - 100% passive: reads `anthropic-ratelimit-unified-*` headers from pi's
 *     `after_provider_response` hook on normal requests.
 *   - Zero extra HTTP requests, zero OAuth endpoint polling, zero token access.
 *   - Persists the latest observed snapshot to `~/.pi/agent/state/claude-limits.json`
 *     so new sessions can display the remaining window until the next response.
 *
 * pi-footer event widget IDs emitted:
 *   - `claude-5h`     -> e.g. `5h 18% (3h12m)`
 *   - `claude-7d`     -> e.g. `7d 42% (4d2h)`
 *   - `claude-limits` -> e.g. `5h 18% (3h12m) • 7d 42% (4d2h)`
 *
 * Command:
 *   /claude-limits [clear]
 */

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";

const UPDATE_EVENT = "pi-footer:update-widget";
const WIDGET_5H = "claude-5h";
const WIDGET_7D = "claude-7d";
const WIDGET_COMBINED = "claude-limits";
const REFRESH_INTERVAL_MS = 60_000;

interface LimitWindow {
	utilization: number; // 0.0 .. 1.0+
	resetAtMs?: number;
	status?: string;
}

interface LimitsSnapshot {
	fiveHour?: LimitWindow;
	sevenDay?: LimitWindow;
	overallStatus?: string;
	updatedAtMs: number;
}

function getStateFilePath(): string {
	const agentDir =
		process.env.PI_CODING_AGENT_DIR || path.join(os.homedir(), ".pi", "agent");
	return path.join(agentDir, "state", "claude-limits.json");
}

function loadSnapshot(): LimitsSnapshot | null {
	try {
		const raw = fs.readFileSync(getStateFilePath(), "utf8");
		const parsed = JSON.parse(raw) as unknown;
		if (!parsed || typeof parsed !== "object") return null;
		const obj = parsed as Record<string, unknown>;
		const updatedAtMs = typeof obj.updatedAtMs === "number" ? obj.updatedAtMs : 0;
		if (updatedAtMs <= 0) return null;

		const snapshot: LimitsSnapshot = { updatedAtMs };
		if (isValidWindow(obj.fiveHour)) snapshot.fiveHour = obj.fiveHour;
		if (isValidWindow(obj.sevenDay)) snapshot.sevenDay = obj.sevenDay;
		if (typeof obj.overallStatus === "string") snapshot.overallStatus = obj.overallStatus;
		return snapshot.fiveHour || snapshot.sevenDay ? snapshot : null;
	} catch {
		return null;
	}
}

function saveSnapshot(snapshot: LimitsSnapshot): void {
	try {
		const filePath = getStateFilePath();
		fs.mkdirSync(path.dirname(filePath), { recursive: true });
		fs.writeFileSync(filePath, `${JSON.stringify(snapshot, null, 2)}\n`, "utf8");
	} catch {
		// Ignore disk persistence errors so the session is never disrupted.
	}
}

function clearSnapshotFile(): void {
	try {
		fs.rmSync(getStateFilePath(), { force: true });
	} catch {
		// Ignore.
	}
}

function isValidWindow(value: unknown): value is LimitWindow {
	if (!value || typeof value !== "object") return false;
	const obj = value as Record<string, unknown>;
	return typeof obj.utilization === "number" && Number.isFinite(obj.utilization);
}

function parseUtilization(raw: string | undefined): number | undefined {
	if (!raw) return undefined;
	const trimmed = raw.trim();
	if (!trimmed) return undefined;
	const parsed = Number(trimmed);
	if (!Number.isFinite(parsed) || parsed < 0) return undefined;
	return parsed;
}

function parseResetMs(raw: string | undefined): number | undefined {
	if (!raw) return undefined;
	const trimmed = raw.trim();
	if (!trimmed) return undefined;

	// Numeric Unix timestamp (seconds or milliseconds)
	if (/^\d+(\.\d+)?$/.test(trimmed)) {
		const num = Number(trimmed);
		if (!Number.isFinite(num) || num <= 0) return undefined;
		return num < 1e12 ? Math.round(num * 1000) : Math.round(num);
	}

	// ISO-8601 date string
	const ts = Date.parse(trimmed);
	return Number.isFinite(ts) ? ts : undefined;
}

function extractLimitsFromHeaders(
	headers: Record<string, string>,
): {
	fiveHour?: LimitWindow;
	sevenDay?: LimitWindow;
	overallStatus?: string;
} | null {
	const normalized: Record<string, string> = {};
	for (const [key, value] of Object.entries(headers)) {
		normalized[key.toLowerCase()] = value;
	}

	const util5h = parseUtilization(normalized["anthropic-ratelimit-unified-5h-utilization"]);
	const util7d = parseUtilization(normalized["anthropic-ratelimit-unified-7d-utilization"]);
	const overallStatus = normalized["anthropic-ratelimit-unified-status"]?.trim() || undefined;

	if (util5h === undefined && util7d === undefined) {
		return null;
	}

	const result: {
		fiveHour?: LimitWindow;
		sevenDay?: LimitWindow;
		overallStatus?: string;
	} = {};

	if (util5h !== undefined) {
		const resetAtMs = parseResetMs(normalized["anthropic-ratelimit-unified-5h-reset"]);
		const status = normalized["anthropic-ratelimit-unified-5h-status"]?.trim() || undefined;
		result.fiveHour = {
			utilization: util5h,
			...(resetAtMs !== undefined ? { resetAtMs } : {}),
			...(status ? { status } : {}),
		};
	}

	if (util7d !== undefined) {
		const resetAtMs = parseResetMs(normalized["anthropic-ratelimit-unified-7d-reset"]);
		const status = normalized["anthropic-ratelimit-unified-7d-status"]?.trim() || undefined;
		result.sevenDay = {
			utilization: util7d,
			...(resetAtMs !== undefined ? { resetAtMs } : {}),
			...(status ? { status } : {}),
		};
	}

	if (overallStatus) {
		result.overallStatus = overallStatus;
	}

	return result;
}

function formatRemaining(resetAtMs: number, nowMs: number): string {
	const diffMs = resetAtMs - nowMs;
	if (diffMs <= 0) return "";

	const totalMinutes = Math.ceil(diffMs / 60_000);
	if (totalMinutes < 1) return "<1m";
	if (totalMinutes < 60) return `${totalMinutes}m`;

	const totalHours = Math.floor(totalMinutes / 60);
	const mins = totalMinutes % 60;
	if (totalHours < 24) {
		return mins > 0 ? `${totalHours}h${mins}m` : `${totalHours}h`;
	}

	const days = Math.floor(totalHours / 24);
	const hours = totalHours % 24;
	return hours > 0 ? `${days}d${hours}h` : `${days}d`;
}

// Standard ANSI 16 terminal colors so the output adapts to any terminal theme.
function ansi16(code: number, text: string): string {
	return `\x1b[${code}m${text}\x1b[39m`;
}

function formatWindow(
	icon: string,
	label: "5h" | "7d",
	win: LimitWindow | undefined,
	nowMs: number,
	defaultAnsiCode: number,
): string | null {
	if (!win) return null;

	// If the recorded reset time has already elapsed, show 0% until fresh headers arrive.
	const expired = win.resetAtMs !== undefined && nowMs >= win.resetAtMs;
	const pct = expired ? 0 : Math.round(win.utilization * 100);
	const remaining =
		!expired && win.resetAtMs !== undefined ? formatRemaining(win.resetAtMs, nowMs) : "";

	const text = remaining ? `${icon} ${label} ${pct}% (${remaining})` : `${icon} ${label} ${pct}%`;

	const status = expired ? "allowed" : (win.status ?? "").toLowerCase();
	if (status === "rejected" || status === "rate_limited" || status === "exceeded" || pct >= 90) {
		return ansi16(91, text); // brightRed
	}
	if (status === "allowed_warning" || pct >= 70) {
		return ansi16(93, text); // brightYellow
	}
	return ansi16(defaultAnsiCode, text);
}

function isAnthropicModel(ctx: ExtensionContext | null): boolean {
	if (!ctx?.model) return true;
	return ctx.model.provider === "anthropic" || ctx.model.api === "anthropic-messages";
}

function formatLocalResetTime(resetAtMs: number | undefined): string {
	if (resetAtMs === undefined) return "unknown";
	return new Date(resetAtMs).toLocaleString();
}

export default function claudeLimitsExtension(pi: ExtensionAPI): void {
	let snapshot: LimitsSnapshot | null = loadSnapshot();
	let activeCtx: ExtensionContext | null = null;
	let refreshTimer: ReturnType<typeof setInterval> | null = null;

	function emitWidgets(ctx: ExtensionContext | null = activeCtx): void {
		const nowMs = Date.now();
		if (!snapshot || !isAnthropicModel(ctx)) {
			pi.events.emit(UPDATE_EVENT, { widgetId: WIDGET_5H, value: null });
			pi.events.emit(UPDATE_EVENT, { widgetId: WIDGET_7D, value: null });
			pi.events.emit(UPDATE_EVENT, { widgetId: WIDGET_COMBINED, value: null });
			return;
		}

		const rendered5h = formatWindow("󰔟", "5h", snapshot.fiveHour, nowMs, 36); // cyan
		const rendered7d = formatWindow("󰃭", "7d", snapshot.sevenDay, nowMs, 34); // blue

		pi.events.emit(UPDATE_EVENT, { widgetId: WIDGET_5H, value: rendered5h });
		pi.events.emit(UPDATE_EVENT, { widgetId: WIDGET_7D, value: rendered7d });

		const combined = [rendered5h, rendered7d].filter(Boolean).join(ansi16(90, " • "));
		pi.events.emit(UPDATE_EVENT, {
			widgetId: WIDGET_COMBINED,
			value: combined || null,
		});
	}

	function startRefreshTimer(): void {
		if (refreshTimer) return;
		refreshTimer = setInterval(() => {
			if (snapshot) emitWidgets();
		}, REFRESH_INTERVAL_MS);
		refreshTimer.unref?.();
	}

	function stopRefreshTimer(): void {
		if (!refreshTimer) return;
		clearInterval(refreshTimer);
		refreshTimer = null;
	}

	pi.on("session_start", (_event, ctx) => {
		activeCtx = ctx;
		snapshot = loadSnapshot();
		emitWidgets(ctx);
		startRefreshTimer();
	});

	pi.on("model_select", (_event, ctx) => {
		activeCtx = ctx;
		emitWidgets(ctx);
	});

	pi.on("after_provider_response", (event, ctx) => {
		activeCtx = ctx;
		const parsed = extractLimitsFromHeaders(event.headers);
		if (!parsed) return;

		snapshot = {
			fiveHour: parsed.fiveHour ?? snapshot?.fiveHour,
			sevenDay: parsed.sevenDay ?? snapshot?.sevenDay,
			overallStatus: parsed.overallStatus ?? snapshot?.overallStatus,
			updatedAtMs: Date.now(),
		};
		saveSnapshot(snapshot);
		emitWidgets(ctx);
	});

	pi.on("session_shutdown", () => {
		stopRefreshTimer();
		activeCtx = null;
	});

	pi.registerCommand("claude-limits", {
		description: "Show passively captured Claude 5h/7d rate limits (or clear cache)",
		handler: async (args, ctx) => {
			activeCtx = ctx;
			if (args.trim().toLowerCase() === "clear") {
				snapshot = null;
				clearSnapshotFile();
				emitWidgets(ctx);
				ctx.ui.notify("Cleared cached Claude rate limits.", "info");
				return;
			}

			if (!snapshot) {
				ctx.ui.notify(
					"No Claude rate limit headers observed yet. Send a message with an Anthropic model to capture them passively.",
					"info",
				);
				return;
			}

			const nowMs = Date.now();
			const lines: string[] = [];
			if (snapshot.fiveHour) {
				const expired =
					snapshot.fiveHour.resetAtMs !== undefined && nowMs >= snapshot.fiveHour.resetAtMs;
				const pct = expired ? 0 : Math.round(snapshot.fiveHour.utilization * 100);
				lines.push(
					`5h: ${pct}% (${snapshot.fiveHour.status ?? "unknown"}, resets ${formatLocalResetTime(snapshot.fiveHour.resetAtMs)})`,
				);
			}
			if (snapshot.sevenDay) {
				const expired =
					snapshot.sevenDay.resetAtMs !== undefined && nowMs >= snapshot.sevenDay.resetAtMs;
				const pct = expired ? 0 : Math.round(snapshot.sevenDay.utilization * 100);
				lines.push(
					`7d: ${pct}% (${snapshot.sevenDay.status ?? "unknown"}, resets ${formatLocalResetTime(snapshot.sevenDay.resetAtMs)})`,
				);
			}
			lines.push(`Updated: ${new Date(snapshot.updatedAtMs).toLocaleString()}`);
			ctx.ui.notify(lines.join("\n"), "info");
		},
	});
}
