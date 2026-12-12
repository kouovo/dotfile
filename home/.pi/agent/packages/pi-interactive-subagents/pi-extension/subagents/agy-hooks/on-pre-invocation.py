#!/usr/bin/env python3
"""PreInvocation hook for pi-spawned Antigravity (agy) subagent sessions.

Injects the agent's markdown role/system instructions once per session when
PI_AGY_SYSTEM_PROMPT_FILE is set. Completely inactive for normal agy sessions.
"""

import json
import os
import sys


def main() -> None:
    prompt_file = os.environ.get("PI_AGY_SYSTEM_PROMPT_FILE", "").strip()
    if not prompt_file or not os.path.isfile(prompt_file):
        print("{}")
        return

    stamp_file = f"{prompt_file}.injected"
    if os.path.exists(stamp_file):
        print("{}")
        return

    try:
        # Drain stdin per hook contract
        sys.stdin.read()
        with open(prompt_file, "r", encoding="utf-8") as f:
            prompt_text = f.read().strip()
        if not prompt_text:
            print("{}")
            return

        # Mark injected before returning so subsequent invocations skip it
        with open(stamp_file, "w", encoding="utf-8") as f:
            f.write("1")

        print(
            json.dumps(
                {
                    "injectSteps": [
                        {
                            "systemMessage": {
                                "systemMessage": prompt_text,
                            }
                        }
                    ]
                }
            )
        )
    except Exception:
        print("{}")


if __name__ == "__main__":
    main()
