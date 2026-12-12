---
name: stratified-design
description: Organize code by its call graph using stratified design (Grokking Simplicity Ch 8–9) — one level of abstraction per function, abstraction barriers over key data, minimal interfaces, and the call graph deciding where code and tests go. Use when writing, refactoring, or reviewing functions that mix business rules with loops, indexes, or raw data-structure access; when swapping a data structure means touching many callers; when a core module keeps getting feature-specific helpers; when deciding whether to extract a function, where to cut it, what signature it gets, and when to stop extracting; when deciding where to put new code or what to test first; or when the user mentions layers, call graph, abstraction barrier, straightforward implementation, or stratified design.
---

# Stratified Design: Organize Code by the Call Graph

One idea: **a reader can hold only one level of detail at a time, and different code changes at different rates.** So each function should work at one level of abstraction, and the call graph should show what sits on top of what. Code that changes often goes near the top; stable, widely used code goes near the bottom.

Companion skill: `functional-core` (separating actions from calculations). Do that first, then layer the calculations with this skill.

## 1. Draw the call graph

- Callers go above callees. Language primitives (`for`, array index, `.length`, map access, field access) sit at the very bottom.
- Place a function on a layer using three clues:
  - **Name**: what it intends to do.
  - **Body**: which details it touches.
  - **Call graph**: which functions it depends on.
- Look at three zoom levels:
  - **Global**: how layers relate to each other.
  - **Layer**: what one layer is made of.
  - **Function**: how one function is implemented.

You don't need to draw a diagram. Listing "function → what it calls" is enough to see uneven arrows.

## 2. R6 Straightforward implementation

**Rule:** all arrows leaving one function should have about the same length. If one call goes to a business-level function and another goes straight to a primitive, the function mixes two levels.

**Fix:** extract the lower-level part into a named function at an intermediate layer. More general functions belong lower, where they are easier to reuse.

**Signals:**
- One body calls high-level operations (`removeItems`, `calcTotal`) *and* hand-writes `for` loops, index math (`cart[i].name`), or raw key/field manipulation.
- Reading the body forces you to switch between "business rule" and "iteration mechanics".

```js
// Before: the arrows have different lengths (for/index next to removeItems)
function removeItemByName(cart, name) {
  let idx = null;
  for (let i = 0; i < cart.length; i++) if (cart[i].name === name) idx = i;
  return idx === null ? cart : removeItems(cart, idx, 1);
}
// After: the loop moves down into indexOfItem, so the body stays at one level
function removeItemByName(cart, name) {
  const idx = indexOfItem(cart, name);
  return idx === null ? cart : removeItems(cart, idx, 1);
}
```

## 3. R7 Abstraction barrier

**Rule:** a small set of functions is the only code that knows the shape of a key data structure. Code above the barrier never touches its fields, indexes, or representation, so the representation can change freely. The ignoring goes both ways: code above ignores the implementation, and code below ignores how it is used.

**Build a barrier when:**
- the implementation is still uncertain;
- it makes the code easier to write and read;
- it reduces coordination between teams;
- it lets you focus on the problem at hand.

**Don't** build one just because something "might change someday". That is usually a trap: three layers of forwarding for a storage swap that never happens.

**Signals:**
- Changing a representation (array → map, struct field rename) means editing a dozen high-level functions that index into it.
- Callers reach through the barrier "just this once".

## 4. R7.3 Minimal interface

**Rule:** build new features **on top of** the barrier by combining existing operations. The barrier's operations should shrink toward a small set of powerful ones. Every function added to the barrier is code that must change if the representation changes.

**Signals:** each new product requirement adds another special-purpose function to the core data module, such as `addFreeTieClipIfTie`, so the module keeps getting bigger.

```js
// Build the feature above the barrier, using only barrier operations
function freeTieClip(cart) {
  const hasTie = isInCart(cart, 'tie'), hasClip = isInCart(cart, 'tie clip');
  return hasTie && !hasClip ? addItem(cart, makeItem('tie clip', 0)) : cart;
}
```

## 5. R7.4 Comfortable layers

Layers exist to make development faster. Add a layer when the current layers become awkward to work with, not ahead of time. Stop when the code feels comfortable to work in.

## 6. R7.5 Three rules read off the call graph

| Property | Rule | Therefore |
| --- | --- | --- |
| Maintainability | Fewer functions above it means it is cheaper to change | Put code that changes often (business policy, this week's promotion) **at the top** |
| Testability | More functions above it means testing it pays off more | **Test the bottom layers first and most thoroughly.** Top-level glue changes too often for tests to be worth much |
| Reusability | Fewer dependencies below it means it is easier to reuse | **Move general code down.** Keep it free of domain-specific dependencies |

Dependencies should point toward more stable code.

## 7. Guardrails (where this goes wrong)

- **Don't create shallow pass-through functions just to make arrows equal.** A barrier should be a *deep module* (APOSD): a narrow interface over a real implementation. A 2-line wrapper used in one place adds indirection and hides nothing, so inline it.
- **In typed languages, prefer typed barrier operations** over generic `setField(obj, 'name', v)` with string keys. Use real methods or closures in Go/Rust, and `keyof T` or a modifier callback in TS.
- **Language idioms:**
  - TS: barrier = module with narrow exports.
  - Go: barrier = package with unexported fields plus small exported functions or interfaces.
  - Rust: barrier = module privacy (fields private by default) plus methods or traits.
- Layering does not mean "Web / Service / DB" three-tier. The layers are levels of abstraction and rates of change, and their number is not fixed.

## 8. Procedure

**When writing:**
1. Name the operations the feature needs in domain terms first, before any loops or indexes.
2. Write the top function using only those names.
3. Implement each name. If an implementation would reach into a data structure that other code also uses, it belongs behind (or is) a barrier operation.

**When reviewing or refactoring:**
1. List each touched function and what it calls. Mark calls that reach primitives or data-structure internals.
2. Flag mixed-level bodies (R6), barrier leaks (R7.1), barrier bloat (R7.3), speculative layers (R7.2/7.4), and tests in the wrong place (R7.5).
3. For each finding, give the rule, the smallest concrete change (extract X down a layer, move feature Y above the barrier, inline wrapper Z), and why that change is worth it.
4. Don't propose a new layer unless you can name the pain it removes today.

**When extracting one function (the full sequence):**

| Step | Question | Gate / output |
| --- | --- | --- |
| 0 Signal | Is there a reason to touch it? Uneven arrows (R6); lines that always appear together (an invariant); same skeleton differing only in data; "do X to every output" | No signal → don't extract |
| 1–2 Mark and group | Which lines are implicit input, implicit output, calculation? | Use `functional-core` §1–2. Implicit outputs stay in the shell; implicit inputs become parameters, then the calculation moves down |
| 3 Same vs different | Do several bodies share a skeleton? | One flow function; the differences come in as data or a callback |
| 4 What it hides | What can callers stop knowing (an invariant, a format, iteration details)? | Can't name it → don't extract (it would be a shallow wrapper) |
| 5 Signature | How many outputs, and what are they? | One value `T`; may fail `(T, error)` / `Result`; at most one `(T, bool)` / `Option`; one of several cases → sum type; two independent things → two returns or a struct; no output → it's an action, keep it in the shell. With several outputs, check that **every combination is legal**; if not, use a sum type. Take only the fields it uses (`name`, not the whole `User`) |
| 6 Place and name | Which layer does the highest knowledge it uses belong to? | Put it on that layer. Name what it does, not who uses it (`gzipBytes`, not `finalizeHelper`). No good name → step 4 is unclear |
| 7 Test | Is behavior preserved? | Untested original → characterization test before cutting; afterwards test the lower functions directly (R7.5) |
| Stop | Does every body stay on one level when read? | Stop. Don't add pass-through wrappers just to equalize arrows |

The usual sticking point is step 5. Steps 1–2 usually go wrong in labeling; the traps are listed in `functional-core` §1.

## Output format for reviews

```
[R6] removeItemByName mixes levels: removeItems (domain) + manual index loop (primitive)
     → extract indexOfItem(cart, name) one layer down
[R7.1] applyCoupon, renderCart read cart[i].price directly — barrier leak
     → route through getItemPrice / cartItems
[R7.5] no tests on indexOfItem/addItem (6 callers); 14 tests on promo glue
     → move test effort down
```
