---
name: ui-loop
description: Tight human-in-the-loop iteration on real UI components inside the running app, deferring verification and using temporary state toggles as needed. Use only when the user explicitly invokes this skill or asks for a live UI feedback loop.
---

# UI feedback loop

Iterate on **real UI components** inside the running app with the user looking at the screen. Optimize for turnaround speed while iterating; defer verification and wiring until the look and feel are settled.

Unlike `prototype` (throwaway exploration of competing concepts), the UI components built here are meant to stay.

## Real components, real placement

- Edit or build the actual presentational components in their real screen and container, using the project's existing UI kit, tokens, and styling conventions.
- Keep presentation cleanly separated from live data fetching and business logic so wiring real state later requires minimal or no changes to the UI components.
- Respect the project's visual and styling boundaries so you do not accumulate cleanup debt for the finish pass.

## Temporary state harness (on demand)

- If the surface is already easy to reach and exercise in the real app (a simple dialog, a settings section), iterate on it directly with no mocks.
- When states are slow, flaky, or hard to trigger naturally (loading, streaming, errors, empty, long content, permissions, multi-item lists), inject a **minimal temporary harness**: fixture data plus a compact dev-only control bar to switch states or trigger transitions on click.
- Keep temporary harness code strictly isolated and clearly marked (for example, one temporary file or clearly delimited dev block) so deleting it later is mechanical and leaves the real components intact.

## Fast loop rules

While iterating, override normal pre-handoff verification habits:

- **Skip slow gates:** do not run typecheck sweeps, lint runs, unit/browser/E2E test suites, or write/update tests during the loop. Do not do unrelated refactors. Only keep the app compiling cleanly without runtime errors.
- **Live app access:** assume the user is viewing edits live via HMR; if nothing is running or the user asks, start the project's dev server once and share the URL rather than restarting it between tweaks.
- **No unrequested browser automation:** when the user is looking at the running app themselves, do not burn turns taking screenshots or driving headless browsers between adjustments unless asked.
- **Follow the user's eye:** change what the user reacted to. Do not bundle speculative polish, invented copy, or extra settings.
- **Keep turns short:** make the edit, reply in 1–3 lines (what changed, plus which toggle to click if a new state was added), and hand control right back.

## Finishing the loop

Stay in fast-loop mode until the user explicitly says the UI is settled.

When the user closes the loop:

1. Remove all temporary state toggles and mock fixtures, leaving the approved UI components untouched.
2. Either connect the components to real state and run the project's normal verification (typecheck, lint, relevant tests) once — or, if wiring belongs to another thread or orchestrator, leave the clean presentational components ready to connect and state briefly what remains to wire.
