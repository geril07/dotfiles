---
name: ui-loop
description: Tight human-in-the-loop iteration on real UI components and interactive flows inside the running app, deferring verification and using temporary state toggles as needed. Use only when the user explicitly invokes this skill or asks for a live UI feedback loop.
---

# UI feedback loop

Iterate on **real UI components and interactive UX flows** inside the running app with the user looking at the screen. Optimize for turnaround speed while iterating; defer verification and full wiring until the look, feel, and interaction flow are settled — letting the settled experience drive backend/state changes afterwards rather than constraining UX to current wiring.

Unlike `prototype` (throwaway exploration of competing concepts), the UI components built here are meant to stay.

## Real components, real placement

- Edit or build the actual components in **every real screen and container where the flow lives**, using the project's existing UI kit, recipes, tokens, and styling conventions (including menus, tooltips, and any dev controls) rather than raw elements or one-off CSS workarounds.
- When a flow spans multiple surfaces, exercise them in their real placements with shared temporary state lifted above them; never relocate a component into another screen's harness just to share mock state.
- Keep UI and local interaction state cleanly separated from persistence and backend logic so real state and backend contracts can be wired or adapted to the settled UX afterwards with minimal rework to the UI components.
- Respect the project's visual and styling boundaries so you do not accumulate cleanup debt for the finish pass.

## Temporary state harness (on demand)

- If the surface is already easy to reach and exercise in the real app (a simple dialog, a settings section), iterate on it directly with no mocks.
- When states are slow, flaky, or hard to trigger naturally (loading, streaming, errors, empty, long content, permissions, multi-item lists), inject a **minimal temporary harness**: fixture data plus a compact dev-only control bar to switch states or trigger transitions on click.
- Never let a harness or dev state gallery distort real appearance or behavior — no harness-only CSS overrides (such as forcing hover controls visible) and no ambiguous chrome that blends into the UI under review.
- Keep temporary harness code strictly isolated and clearly marked (for example, one temporary file or clearly delimited dev block) so deleting it later is mechanical and leaves the real components intact.

## Fast loop rules

While iterating, override normal pre-handoff verification habits:

- **Skip slow gates:** keep the active surface compiling and free of runtime errors. A narrow type/diagnostics check on the touched UI files (to catch missing imports or broken props) is fine, but skip project-wide checks, linters, and all test runs or test edits (including temporary test files). If changing a component's contract flags stale tests or untouched callers outside the active flow, defer updating them until the loop closes (using at most a minimal compatibility default if needed to keep the app running). Do not do unrelated refactors.
- **Live app access:** assume the user is viewing edits live via HMR; if nothing is running or the user asks, start the project's dev server once and share the URL rather than restarting it between tweaks.
- **No unrequested browser automation:** when the user is looking at the running app themselves, do not burn turns taking screenshots or driving headless browsers between adjustments unless asked.
- **Follow the user's eye:** change what the user reacted to. Do not bundle speculative polish, invented copy, or extra settings.
- **Keep turns short:** make the edit, reply in 1–3 lines (what changed, plus which toggle to click if a new state was added), and hand control right back.

## Finishing the loop

Stay in fast-loop mode until the user explicitly closes the whole loop (for example, `ui loop off`, or asking to wire everything up / prepare a PR). Approving one sub-part or asking for an intermediate checkpoint commit does not exit the loop.

When the user closes the loop:

1. Remove temporary state toggles and mock fixtures (unless the user explicitly asked to keep a dev-only state gallery), preserving the approved look and UX behavior.
2. **Audit the accumulated diff for loop debt** — fast, eye-driven iterations often leave behind tactical workarounds or happy-path-only patches. Check for temporary shortcuts, UI-kit/boundary workarounds, awkward state ownership, and sibling or transitional states not exercised live (such as loading, empty, stopped, forked, error, or offline). Fix minor issues directly; if a meaningful architectural rework or rewrite is warranted (or you have doubts about keeping the current implementation), briefly surface the specific gaps and confirm with the user before rewriting or committing.
3. Connect or adapt real state/backend wiring so every previewed state and interaction works in production (explicitly calling out anything intentionally deferred), reconcile affected callers and tests, and run the project's normal verification once — or, if wiring belongs to another thread or orchestrator, leave the clean components ready to connect and state briefly what remains to wire.
