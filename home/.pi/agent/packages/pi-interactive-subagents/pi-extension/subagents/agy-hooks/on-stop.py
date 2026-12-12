#!/usr/bin/env python3
"""Stop hook for pi-spawned Antigravity (agy) subagent sessions.

Always records conversationId, transcriptPath, userMsgCount, and the latest
assistant message to PI_AGY_META_FILE. When PI_AGY_AUTO_EXIT=1 and the turn
completed autonomously (no unexpected human interjection, fully idle, and not
user-canceled), writes the clean final assistant response to PI_AGY_SENTINEL so
pi-interactive-subagents closes the tmux pane and steers the result back to pi.

Completely inactive for normal agy sessions (when PI_AGY_META_FILE and
PI_AGY_SENTINEL are unset).
"""

import json
import os
import sys


def read_expected_user_msgs() -> int:
    expected_file = os.environ.get("PI_AGY_EXPECTED_USER_MSGS_FILE", "").strip()
    if expected_file and os.path.isfile(expected_file):
        try:
            with open(expected_file, "r", encoding="utf-8") as f:
                return int(f.read().strip())
        except Exception:
            pass
    try:
        return int(os.environ.get("PI_AGY_EXPECTED_USER_MSGS", "1").strip())
    except Exception:
        return 1


def parse_transcript(transcript_path: str) -> tuple[int, str]:
    """Return (user_msg_count, last_assistant_message) from agy transcript JSONL."""
    if not transcript_path:
        return 0, ""

    # Prefer untruncated transcript_full.jsonl when present alongside transcript.jsonl
    full_path = os.path.join(os.path.dirname(transcript_path), "transcript_full.jsonl")
    target_path = full_path if os.path.isfile(full_path) else transcript_path
    if not os.path.isfile(target_path):
        return 0, ""

    user_count = 0
    last_assistant = ""

    try:
        with open(target_path, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue

                entry_type = entry.get("type")
                if entry_type == "USER_INPUT":
                    user_count += 1
                elif entry_type == "PLANNER_RESPONSE":
                    content = entry.get("content")
                    if isinstance(content, str) and content.strip():
                        last_assistant = content.strip()
    except Exception:
        pass

    return user_count, last_assistant


def atomic_write(path: str, content: str) -> None:
    tmp_path = f"{path}.tmp.{os.getpid()}"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write(content)
    os.replace(tmp_path, path)


def main() -> None:
    sentinel_file = os.environ.get("PI_AGY_SENTINEL", "").strip()
    meta_file = os.environ.get("PI_AGY_META_FILE", "").strip()

    # Guard: only act for pi-spawned agy sessions
    if not sentinel_file and not meta_file:
        print('{"decision": "allow"}')
        return

    try:
        raw = sys.stdin.read()
        payload = json.loads(raw) if raw.strip() else {}
    except Exception:
        payload = {}

    conversation_id = str(payload.get("conversationId") or "").strip()
    transcript_path = str(payload.get("transcriptPath") or "").strip()
    termination_reason = str(payload.get("terminationReason") or "").strip()
    fully_idle = payload.get("fullyIdle", True)
    error_text = str(payload.get("error") or "").strip()

    user_msg_count, last_assistant = parse_transcript(transcript_path)

    if not last_assistant and error_text:
        last_assistant = f"Antigravity error: {error_text}"

    # Always write metadata so summary + conversationId are available even on manual exit
    if meta_file:
        try:
            meta = {
                "conversationId": conversation_id,
                "transcriptPath": transcript_path,
                "terminationReason": termination_reason,
                "fullyIdle": bool(fully_idle),
                "userMsgCount": user_msg_count,
                "lastAssistantMessage": last_assistant,
                "error": error_text,
            }
            atomic_write(meta_file, json.dumps(meta, ensure_ascii=False, indent=2))
        except Exception:
            pass

    auto_exit = os.environ.get("PI_AGY_AUTO_EXIT", "1").strip() == "1"
    expected_user_msgs = read_expected_user_msgs()

    # Signal auto-exit only when:
    # 1. auto_exit is enabled
    # 2. all background tasks are idle
    # 3. user didn't cancel (Escape/Ctrl+C)
    # 4. no unexpected human messages were typed into the pane
    autonomous_complete = (
        auto_exit
        and bool(sentinel_file)
        and bool(fully_idle)
        and termination_reason != "USER_CANCELED"
        and (user_msg_count == 0 or user_msg_count <= expected_user_msgs)
    )

    if autonomous_complete:
        try:
            atomic_write(sentinel_file, last_assistant)
        except Exception:
            pass

    print('{"decision": "allow"}')


if __name__ == "__main__":
    main()
