# Landscape and worked example

## Same idea, different knobs

Shared skeleton: deciding and doing are separated and connected by data; deciding is deterministic, and I/O sits at the edge.

| | Core shape | "What to do" representation | Who owns the loop | Enforced by |
| --- | --- | --- | --- | --- |
| This skill | `Step(state, input) -> (state', []Effect)` | transparent struct | your shell | discipline |
| Elm | `update : Msg -> Model -> (Model, Cmd Msg)` | `Cmd`: interpreted by the runtime, opaque to user code | Elm runtime | compiler (no I/O possible in `update`) |
| Bubble Tea (Go) | `Update(msg) (Model, Cmd)` | `Cmd` = `func() Msg` closure (opaque) | framework runtime | convention |
| sans-IO (Python `h11`) | object: `receive_data` / `next_event` / `send` | event objects + bytes to send | caller (sync or async, caller's choice) | the library contains no I/O |
| `etcd-io/raft` | `Step(msg)`, mutating exclusively owned state | `Ready{Entries, Messages, CommittedEntries, ...}` (transparent) + `Advance()` | caller | convention + docs |
| Redux / redux-saga | reducer `(state, action) -> state` | saga `call(fn, args)` returns a plain object describing the call | store + middleware | convention |
| Functional Core / Imperative Shell (Bernhardt), Impureim sandwich (Seemann) | pure core | return values | shell | convention |
| Event Sourcing Decider | `decide(cmd, state) -> events`, `evolve(state, event) -> state` | events | application service | convention |

Taken to the extreme: free monads and effect systems (ZIO, Effect-TS), where the whole program is a description interpreted by a runtime.

Four questions for any new framework: **What is the core? Are effects transparent? Who owns the loop? What enforces the boundary?**

Reading ladder (easy → hard):
1. Bubble Tea `examples/http/main.go` (~70 lines). Note that `Cmd` is a closure: try to assert "pressing enter issues a GET".
2. `h11` `examples/basic-client.py` (~60 lines) + API docs (`receive_data`, `next_event` → `NEED_DATA`, `send`).
3. etcd `contrib/raftexample/raft.go`: read only the `for select` in `serveChannels`. Treat raft as a black box.
4. `etcd-io/raft` `raft.go` `Step`: only after rewriting one of your own projects.

## Worked example: CodeCrafters HTTP server (stages 1–14)

Before (typical): `parseRequest(*bufio.Reader)` (action: reads the socket), `route(req, dir)` (action: `os.ReadFile` / `os.WriteFile` inside, contagious), `write(conn, req, resp)` (action: also hides the gzip and Content-Length decisions). Persistent connections (stage 12+) put buffering and request-boundary decisions inside `bufio.Reader`, in the shell.

After, one core per connection:

```go
type Input interface{ isInput() }
type Bytes struct{ Data []byte }
type ReadErr struct{ Err error }               // includes io.EOF
type ReadFileResult struct{ Data []byte; Err error }
type WriteFileResult struct{ Err error }
type SendResult struct{ Err error }

type Effect interface{ isEffect() }
type ReadFile struct{ Path string }
type WriteFile struct{ Path string; Data []byte }
type Send struct{ Resp Response }               // structured; encoding happens at the very edge
type Close struct{}

type State struct {
    buf       []byte   // unconsumed bytes (TCP has no message boundaries)
    pending   *Request // request waiting for a file op
    closeAfter bool    // from the Connection: close header
    dir       string
}

func Step(s State, in Input) (State, []Effect)
```

Decisions inside `Step`:
- Append `Bytes` to `buf`; `parseRequest(buf) -> (req, consumed, needMore, err)` (a calculation). If more bytes are needed, emit nothing.
- Route: `/files/x` GET emits `ReadFile`, then `ReadFileResult` turns into a 200 or 404 `Response`.
- Every `Response` passes through one finishing calculation: gzip if accepted, `Content-Length`, `Connection: close`.
- After `SendResult{nil}`: if `closeAfter`, emit `Close`; otherwise parse the next request already in `buf`.
- `ReadErr` or `SendResult{err}`: emit `Close`.

Test: feed `Bytes{"GET /echo/a ...\r\n\r\nGET /user-agent HT"}`, then `SendResult{}`, then `Bytes{"TP/1.1\r\n...\r\n\r\n"}`, and assert the sequence of `Send` effects. No socket needed.
