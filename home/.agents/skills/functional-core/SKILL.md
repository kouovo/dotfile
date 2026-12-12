---
name: functional-core
description: Separate deciding from doing using Actions / Calculations / Data (Grokking Simplicity). Turns systems code into a deterministic core (Step(state, input) -> (state', []Effect)) plus a dumb I/O shell. Same idea as sans-IO, Elm, and Functional Core / Imperative Shell. Use when designing, refactoring, or reviewing code that mixes I/O with logic (servers, protocols, storage, CLIs, retries, timers), when code is hard to test without mocks, when a requirement says "do X to every output", or when the user mentions ACD, action as data, effects as data, sans-IO, or functional core.
---

# Functional Core: Actions, Calculations, Data

One idea: **separate "deciding what to do" from "doing it", and hand the decision over as data.** Deciding is deterministic. Doing (I/O) happens only at the edge. The rest of this file is the criteria that make each step mechanical rather than a matter of taste.

## 1. Classify: A / C / D

| Kind | Definition |
| --- | --- |
| **Action** | Its result depends on **when** it is called or **how many times** it is called |
| **Calculation** | Same inputs always give the same output, and calling it has no observable effect outside |
| **Data** | A fact or description. It **cannot run**; something must interpret it, so anyone can inspect it |

Do not classify by feel ("it writes", "it looks busy", "it's called parse", "it returns a struct"). Ask two questions mechanically:

- **Q1 replay**: with exactly the same arguments, called now and again an hour later, is the return value *guaranteed* to be the same?
- **Q2 count**: is anything outside the function different between calling it 0 times and calling it 2 times?

If Q1 is "not guaranteed" or Q2 is "yes", it is an action. Otherwise it is a calculation.

Rules that follow from the tests:

- **Reads are actions too**: `time.Now()`, `rand`, `uuid.New()`, environment variables, files, sockets, DNS, and any memory another goroutine may modify (a mutex or atomic makes the read safe, not deterministic).
- **Hidden writes inside are fine**: writing to a local buffer (gzip into a local `bytes.Buffer`), or appending to a freshly allocated slice, is invisible from outside. Returning an error does not make a function an action either: the same bad input gives the same error every time.
- **Classify the call, not the return value**: a function that returns a closure which does I/O is a calculation; the closure is the action. A function that returns a struct but reads a file inside is an action.
- **Go traps**: `append` writes into the caller's backing array when capacity allows; `sort.Slice` sorts the caller's slice in place; `range` over a map has random order, so encoding a map without sorting the keys is non-deterministic.
- **"Implicit" is relative to the function you are cutting**, not the callee: `n, err := nc.Read(buf)` is an explicit return of `Read` but an implicit input of the loop that calls it. Judge every line from the outer function's boundary.
- **Calls hide inputs**: a line that looks like a plain call (`randomHex(12)`, `e.task(typ)`, `store.List(ctx, q)`) can read randomness, shared state, or a database. Apply Q1 to the call, never to its shape or package name (`time.Duration(s) * time.Second` is pure; `time.Since(t)` reads the clock).
- **Through the receiver**: reading an immutable dependency fixed at construction (a config value, a logger) counts as an explicit parameter; reading mutable shared state through it (a registry map other goroutines update) is an implicit input; calling I/O through it is an action.
- **Value vs reference in Go**: assigning a field of a struct passed by value (`q.Limit = 50` with `q ListQuery`) is local, so it's a calculation; through a pointer it is an implicit output. A slice passed by value still shares its backing array, so `items[0].Qty = 0` is an implicit output; so is writing to a map parameter.
- **Read the signature for in-place mutation**: no return value plus a reference-type argument almost always means in-place mutation (`sort.Ints(nums)`, `slices.Reverse(s)`); returning a new value usually means pure (`slices.Sorted(maps.Keys(m))`, `slices.Clone(s)`).
- **Local assignment is not an output**: reassigning or appending to locals, or mutating an object the function itself just allocated, is invisible from outside (Q2 = no).
- **Actions are contagious**: any caller of an action becomes an action. So push actions outward instead of burying them.

## 2. The two moves

An action is an action because of implicit inputs or implicit outputs. The fix is to make both explicit:

1. **Implicit input → parameter.** Pass the *value*, not a thing that fetches it: `tick(now time.Time)` is a calculation; `tick(clock Clock)` is still an action (dependency injection, mockable but not pure).
2. **Implicit output → return value.** Return a description of what should happen instead of doing it.

## 3. What should happen must be transparent data

The test for a returned "thing to do": **can the outer layer know what it will do without executing it?**

| Return type | Outer layer can… |
| --- | --- |
| `[]func() error`, `[]Command{Execute()}`, Bubble Tea `Cmd` | only execute it, only in the one baked-in way |
| `[][]byte` (already serialized) | send it, but structure (recipient, term, kind) is lost |
| `[]Effect{Kind, To, Path, ...}` struct | execute, batch, merge per peer, reorder, dry-run, log, persist, confirm with user, assert in tests |

Data's inability to run is the feature. Action as data means **handing the "how to execute" decision to the outer layer**. Defer *structure*, not formatted text or bytes.

## 4. Shape: a loop where A and C never touch

One-shot program (CLI, single request): read (A) → decide (C) → do (A).

Long-running system (server, consensus, KV, proxy): a loop.

```
outside world --(Input)--> Step(state, input) -> (state', []Effect) --(Effect)--> shell executes
      ^                                                                              |
      +------------------------- execution result becomes a new Input <-------------+
```

```go
for {
    in := waitAny(conns, disk, timers)  // A
    effs := core.Step(in)               // C (deterministic)
    for _, e := range effs {
        if res := execute(e); res != nil { // A, dumb
            queue.Push(res)                  // result -> Input
        }
    }
}
```

The flow is always A → D → C → D → A → D → C …: **actions and calculations are always separated by data.**

- **Input** = a value the outside world feeds into the core. The core does no I/O, so everything it knows about the world comes from Inputs. **Rule: something is an Input only if the core cannot obtain it itself.** Anything the core can derive from State plus earlier Inputs (a parsed request when it already has the bytes, "should close the connection", "key expired", "become leader") stays inside Step. Inputs come from exactly three sources: things the world sends (bytes, client commands, peer closed), time (`Tick{now}`, timer fired), and **results of Effects the core requested** (fsync done/failed, dial failed, file read, send result). Naming is free; don't enforce tense conventions.
- **Effect results as Inputs** follow directly from the rule: the shell executes, so the core cannot see the outcome. Feed a result back only if it can change a later decision (fsync result, send error, file contents); fire-and-forget effects (metrics, best-effort logs) need no feedback. Results arrive later, interleaved with other Inputs, so give effect and result a correlation ID and keep `pending map[ID]...` in State (unnecessary only when at most one operation can be outstanding).
- **Effect** = what the core wants done in the world. Input vs Effect is decided only by **direction**: into the core vs out of the core.
- **The core may mutate state it exclusively owns.** Strictly that is an action, but behavior is fully determined by (initial state, input sequence), so it is replayable and deterministic (`etcd-io/raft`'s `Step` does this). Time and randomness must come in through Inputs (raft's `Tick()`; jitter generated by the shell or a seeded RNG owned by the core).
- **A single-goroutine loop collapses N timelines into one**: core state is only touched on one timeline, which removes a whole class of interleaving bugs.

## 5. Effect granularity: the shell is dumb

**One Effect = one interaction with the world.** The shell executes it once and feeds the result back *unchanged* as an Input. Every `if` / `for` / `sleep` in the shell that reacts to an execution result is a decision that escaped the deterministic core: it cannot be tested by feeding Inputs, and it cannot be interrupted by another Input (e.g. shutdown mid-retry).

| Fat effect (decision leaked to shell) | Fine-grained (decision in core) |
| --- | --- |
| `RetryDial{Times: 3, Interval: 1s}` | `Dial` → `DialResult` → `StartTimer{1s}` → `Timer` → `Dial` … |
| `SendOrSpool{batch}` | `Send` → `SendResult` → core emits `AppendSpool` |
| "shell persists, then replies" convention | `Persist` → `FsyncResult{err}` → core emits `Reply` or rejects |

Allowed in the shell: execution optimizations that do not change semantics (group-commit several `Persist` into one write+fsync, as long as each result is reported). Ordering conventions (etcd `Ready`: persist before send) are a legitimate trade-off, but failure handling then lives in the shell. Say so when choosing it.

## 6. The five-step procedure

| Step | Question | Output |
| --- | --- | --- |
| 1 | What can the world feed in? Requests, bytes, disconnects, timers, signals, **and every Effect's result** | `Input` sum type (data) |
| 2 | What must the core remember to decide? | `State` (owned by core) |
| 3 | What does the core want done? One interaction each | `Effect` sum type (transparent data) |
| 4 | For each Input, what is the decision? All ifs, retries, timeouts, expiries live here | `Step(s, in) -> (s', []Effect)` |
| 5 | Shell: wait for Input → Step → execute dumbly → result becomes Input | I/O loop |

Maps 1:1 to DDD: command → aggregate (invariants) → domain events → application service. Systems programming does not lose DDD; the domain becomes a protocol, and "user clicked cancel" becomes "a packet arrived", "1s elapsed", "the disk write finished".

Networking prerequisite: TCP is a byte stream. `Read` returns whatever bytes have arrived (up to `len(buf)`), not one message; write boundaries are not preserved. Framing (e.g. HTTP `\r\n\r\n` + `Content-Length`) and the leftover buffer are decisions plus state, so a sans-IO protocol core takes **bytes** as Input and keeps the buffer in State (`parse(buf) -> (msg, consumed, needMore)`).

## 7. When NOT to do this

- **Before the need exists.** A single output at the end, no retries or timeouts, no need for deterministic tests: write the direct code. Refactor when a signal appears: "do X to every output", duplicated output code that differs only in data, logic you can only test by mocking sockets or clocks, retry or timeout logic tangling with I/O.
- **Streaming** (large files, SSE, long polling): buffering a whole description breaks semantics or memory. Wrap the byte stream instead.
- Costs to state when proposing it: an extra indirection (two sum types plus an interpreter), more core state for fine-grained effects, and possibly batching on hot paths.

## 8. How to apply this skill

**Designing or refactoring:**
1. Classify existing functions with Q1/Q2 and list the hidden actions (state the trap type for each).
2. Run the five steps: write the `Input` / `State` / `Effect` types first, then `Step`, then the shell.
3. Write core tests by feeding Input sequences and asserting returned Effects. No mocks, no sleeps, no sockets.
4. Check the shell for leaked decisions (§5) and the core for I/O, `time.Now`, `rand`, or shared memory.

**Reviewing:** report findings as `location → kind (hidden input / hidden output / opaque effect / fat effect / derivable Input) → concrete fix`. Do not recommend the full pattern if §7 says it is premature; recommend the smallest move (§2) instead.

**Teaching or explaining:** use the Q1/Q2 tests and concrete consequences (can you batch it? assert it? interrupt it?) rather than labels. Don't present naming conventions as rules.

Framework comparison (Elm, Bubble Tea, h11, etcd raft, redux-saga, Decider) and a worked HTTP-server example: `references/landscape.md`.
