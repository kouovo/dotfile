#!/usr/bin/env python3
"""Read-only Anki review stats for teach / practice target selection.

Usage:
  anki_stats.py [QUERY] [--limit N]

QUERY is an Anki search (default: 'deck:Zettel'). Useful ones:
  'deck:Zettel prop:lapses>=2'      repeatedly forgotten
  'deck:Zettel rated:30:1'          answered Again in the last 30 days
  'deck:Zettel is:review prop:ivl<7' reviewed but still short-interval
  'deck:Zettel "Key:zettel/*TCP*"'  cards about a topic

Prints one line per card, weakest first:
  lapses  reps  ivl(days)  state  key
Needs Anki running with AnkiConnect (localhost:8765). Never writes anything.
"""

import json
import sys
import urllib.request

URL = "http://127.0.0.1:8765"


def invoke(action, **params):
    req = json.dumps({"action": action, "version": 6, "params": params}).encode()
    with urllib.request.urlopen(urllib.request.Request(URL, req), timeout=10) as r:
        res = json.load(r)
    if res.get("error"):
        raise SystemExit(f"AnkiConnect error: {res['error']}")
    return res["result"]


def main():
    args = sys.argv[1:]
    limit = 50
    if "--limit" in args:
        i = args.index("--limit")
        limit = int(args[i + 1])
        del args[i : i + 2]
    query = args[0] if args else "deck:Zettel"
    try:
        ids = invoke("findCards", query=query)
    except OSError:
        raise SystemExit("Anki is not reachable (start Anki with AnkiConnect).")
    if not ids:
        print(f"(no cards match: {query})")
        return
    infos = invoke("cardsInfo", cards=ids)
    state = {0: "new", 1: "learning", 2: "review", 3: "relearning"}
    rows = []
    for c in infos:
        f = c.get("fields", {})
        key = (f.get("Key") or f.get("Front") or next(iter(f.values()), {"value": ""}))["value"]
        rows.append((c.get("lapses", 0), c.get("reps", 0), c.get("interval", 0), state.get(c.get("type"), "?"), key))
    # weakest first: most lapses, then shortest interval among reviewed, new last
    rows.sort(key=lambda r: (-r[0], r[3] == "new", r[2]))
    print(f"# {len(rows)} cards for: {query}")
    print("lapses reps ivl  state       key")
    for lapses, reps, ivl, st, key in rows[:limit]:
        print(f"{lapses:>6} {reps:>4} {ivl:>4}  {st:<10}  {key}")


if __name__ == "__main__":
    main()
