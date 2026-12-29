---
name: writing-codebase-guidelines
description: Use when creating, updating, or auditing project-specific codebase guidelines (stored in docs/codebase-guidelines/), not reusable agent skills (SKILL.md).
---

# Writing Codebase Guidelines

## Store layout

Keep guidelines flat in the current repository:

```text
docs/codebase-guidelines/
├── INDEX.md
└── <semantic-slug>.md
```

Use stable, undated semantic filenames. `INDEX.md` is the router:

```markdown
# Codebase guidelines

| Guideline | Purpose | Read when |
|---|---|---|
| `./validate-at-boundaries.md` | Keep external-data handling at system boundaries. | Adding adapters, parsing external payloads, or moving validation logic. |
```

One row per guideline, single-line cells (escape literal `|`). Keep `Read when` concrete and observable so agents load the file only when relevant; preserve existing row order when appending.

## Writing a guideline

- **Freeform by default — don't copy legacy templates:** Let the content choose the shape (a short rule, a list of failure modes, a small decision table, or a brief procedure). Do not mirror rigid sections (`Guidance` / `When to Apply` / `Why This Matters` / `Before / After`) from older guidelines in the repo unless that structure genuinely fits.
- **Don't duplicate `INDEX.md`:** `INDEX.md`'s `Read when` column already routes agents to the file — omit a redundant `When to Apply` section unless there are non-obvious scope exceptions.
- **Fresh-context and behavior-delta bar:** Write so a future agent without today's chat can apply the rule immediately, and skip generic advice or facts already covered in `AGENTS.md`, sibling guidelines, code, config, or scripts. Lead with the rule and the real mechanism (what breaks if ignored); call out legacy patterns still in the repo that agents must not copy, plus valid exceptions.
- **Useful, durable examples:** Include short inline snippets or commands whenever they make the rule clearer or faster to apply, skipping redundant or obvious before/after blocks. Link real repo paths or symbols when anchoring to stable surfaces (shared utilities, configs, core APIs); for feature or page code that may move or change, keep the rule self-contained. Verify cited paths and symbols exist, and mark synthetic examples as illustrative.

## Workflow

- **Check existing guidelines first:** Read `docs/codebase-guidelines/INDEX.md` (if present) and any related guideline. Update an existing file when the subject overlaps instead of creating duplicates; replace or remove stale guidance rather than appending history.
- **Ground in the codebase:** Inspect relevant code or diffs so the guideline reflects actual repo reality. Ask only when unresolved scope or policy choices would materially change the guideline.
- **Keep diffs clean:** Update `INDEX.md` whenever adding, renaming, removing, or changing a guideline's scope, verify index paths resolve, avoid rewording unrelated guidelines or sections, and leave changes uncommitted unless asked.

## Wiring into repo instructions

Future agents discover the store through root `AGENTS.md` or `CLAUDE.md`, not this skill. Default routing block:

```markdown
## Codebase guidelines

Before planning, changing, debugging, or reviewing code, read `docs/codebase-guidelines/INDEX.md`, then read every guideline whose `Read when` conditions match the task.
```

After writing guidelines, check root `AGENTS.md` and `CLAUDE.md` (following redirects such as `@AGENTS.md` to the substantive file):
- If an equivalent routing block is already present (covering planning, changing, debugging, and reviewing), leave instruction files untouched.
- If missing or narrower, show the proposed addition or replacement (propose creating `AGENTS.md` if neither exists, or ask which file if both are independently substantive) and get approval before editing. If declined, keep the guideline changes and note that automatic discovery is not wired yet.
