---
name: demo
description: Add a verified interactive demo to a lesson — a single-file HTML instrument the learner opens in a browser and plays with (sliders, buttons, animation, sampling). Use when a concept is genuinely dynamic — a parameter to sweep, a process to animate, a distribution to sample, a system to poke — so that building the instrument beats describing it. Outsources building + headless-browser verification to the demo-maker subagent, then you link it and embed its screenshot.
---

# Demo

**If the concept is dynamic, build the instrument — don't describe it.** A demo earns its place when the learner understands by *changing something and watching what happens*: how a curve deforms as a parameter moves, how a process unfolds over time, how a sample distribution converges, how a system responds to a push. Static structure or geometry belongs to `visualize`, not here.

You are the **creative director**: you decide the exact idea, which control(s) carry it, and what he should notice. The `demo-maker` subagent builds the HTML, runs it in a real headless browser, drives the controls, checks numbers and screenshots, iterates until correct, and publishes it into the vault.

## When (and when not)

Reach for a demo when:
- The insight is a **relationship under change** ("as $n$ grows, the histogram tightens", "raising the learning rate past X makes it diverge").
- A **process** is easier to watch than to narrate (an algorithm step-by-step, a simulation, a wave).
- Letting him **predict, then poke** would make a step land (pairs beautifully with a predict question: "what happens to X when you drag Y right?" → then he tries it).

Don't when a single picture or equation already carries it, or when the time cost (a minute or two of building) isn't worth it for a minor step. A demo is a detour from the transcript into a browser window — use it for steps that genuinely benefit.

## Brief the maker: one idea, fewest controls

- BAD: "make a demo about the central limit theorem"
- GOOD: "Histogram of means of $n$ dice rolls, 2000 samples. One slider: $n$ from 1 to 30 (default 1). Overlay the normal curve with mean 3.5 and sd $1.708/\sqrt{n}$. Show the current $n$ and sample sd. The learner should see the flat histogram at $n=1$ become bell-shaped and narrower as $n$ grows. Checks: at n=1 the histogram is ~flat over 1..6; at n=30 sample sd ≈ 0.31."

Include: the idea in one sentence, each control (range, default), what's drawn, what he should notice, and 1–3 concrete **checks** (expected values at specific settings) — the maker verifies against them. If unsure of a fact the demo depends on, verify it first (researcher) — the demo will be trusted.

```
subagent(agent="demo-maker", task="<brief>")
```

It returns:

```
RESULT:
html: /abs/path/viz/demo-<slug>-<ts>.html
image: demo-<slug>-<ts>.png
checks: ...
```

`RESULT: NONE` → simplify, rethink, or drop it. Never hand-write a demo yourself — correctness depends on the maker's run-drive-look loop.

## Put it in the lesson

1. Open it for him: `xdg-open <html path>` (bash).
2. In your reply, embed the screenshot and link the file:

```
![[demo-<slug>-<ts>.png|500]]
[▶ 打开交互 demo](file://<html path>)
```

3. Tell him exactly **what to do and what to watch** ("drag $n$ from 1 to 30 and watch the width"), ideally after a predict question about what he'll see. Then check the step as usual — the demo is part of teaching, not a replacement for the check.
