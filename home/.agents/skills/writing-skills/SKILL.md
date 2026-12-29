---
name: writing-skills
description: Use when creating, editing, or auditing a skill (SKILL.md) or its supporting files.
---

# Writing Skills

## Before writing or editing

- **Gate history audits, don't guess:** Skip history audits on clear, scoped requests. For unclear friction or a broad redesign, don't patch from a hunch — inspect recent sessions, outputs, or diffs if asked, otherwise offer to check them first. *"Leave it unchanged"* or *"delete the skill"* when existing instructions already cover it are valid outcomes.
- **Confirm the intended scope first:** Establish (ask if unclear) whether the skill is **universal** (any repo/stack), **environment-scoped** (personal machine, OS, or harness), or **project/org-specific** (one codebase, team, or internal tool). Scope-specific details belong when they match the skill's job; they are leakage only when narrower assumptions sneak into a broader skill.
- **Check boundaries and live contracts:** When adding or changing rules or triggers, check the rest of the skill (including supporting files) and relevant sibling skills or harness instructions for conflicts or trigger overlaps. Verify referenced tool names, enums, flags, or capabilities against live definitions rather than memory, and avoid duplicating rules or data that already live authoritatively elsewhere.

## Writing the `description`

`description` sits in context on every turn. Treat it as routing code, not documentation. Leave a working `description` untouched during body-only edits.

- **Route, don't summarize:** State *when to load*, *when not to* (if easily confused with a sibling skill), and any built-in default it overrides — not how the skill works internally. List one trigger per distinct branch and cut redundant synonyms.
- **Keep it short and stable:** Aim for 1–2 crisp sentences. Never put volatile data (model names, aliases, temporary workarounds) in `description` — name the stable trigger category and keep volatile details in the body.
- **Manual-only skills:** State explicit-invocation intent in prose (e.g., *"Use only when the user explicitly invokes this skill..."*) rather than relying on `disable-model-invocation: true`, which can break explicit invocation in some harnesses.
- **Cold-read test:** Before finalizing a new or changed `description`, mentally test it against realistic prompts it should trigger on (including where a built-in default competes) and adjacent ones it should ignore.

## Writing the body

- **Fresh-context and behavior-delta test:** Every sentence must stand on its own without the originating chat and change what the agent does by default. Cut filler, generic advice, and one-off negative rules piled on after a single bad run.
- **Keep examples and rules within scope:** In universal skills, keep rules stack-agnostic and examples abstract (or instruct the agent to pull concrete examples from the active project) — never hardcode a specific repo's paths, UI controls, stack commands, or domain states.
- **Prefer criteria and exit conditions over rigid templates:** For judgment or workflow skills, define how to make key calls (classification axes, ambiguity tests, precedence) and when to stop instead of prescribing checklists or boilerplate layouts. When a skill does include a template, mark optional fields explicitly so agents omit them instead of writing hollow placeholders (like `Field: —`).
- **State defaults and exceptions explicitly:** Agents follow wording literally. Name the default behavior and clear exceptions instead of vague permissions (*"may"*) or sweeping absolutes (*"always"* / *"never"*) that misfire on edge cases.
- **Use progressive disclosure sparingly:** Move bulky references, templates, or scripts into supporting files so `SKILL.md` stays scannable — but keep core rules self-contained, because subagents and compacted sessions easily miss linked skills or extra files.

## Editing workflow

- **Work on real files for diff review:** When drafting or applying changes, write directly to the target skill file (don't reword unrelated sections) and briefly explain the *why* behind each change instead of pasting full snapshots in chat.
- **Keep changes safe to review:** Leave edits uncommitted unless asked; write to a temporary file only if the user asks to keep a live skill untouched.
