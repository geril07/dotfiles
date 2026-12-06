---
name: spec-out
description: Collaboratively turn an idea or task into a clear, verifiable specification (behavior, UX, and load-bearing technical decisions) ready for independent implementation.
disable-model-invocation: true
---

# Spec out a task

Collaborate with the user to resolve meaningful uncertainty before implementation and produce a self-contained specification that another agent can implement and verify independently.

## 1. Ground in the codebase

Before locking decisions, inspect the relevant code, data schemas, UI components, and conventions proportional to scope.
- Distinguish verified facts from assumptions; never invent codebase details.
- When a technical unknown affects a spec decision, investigate it before finalizing (or propose targeted research if needed) and fold the verified answer into the spec.

## 2. Collaborate on behavior, UX, and load-bearing tech

- Surface ambiguities, tradeoffs, key states (loading, empty, error, edge cases), and interactions with existing features. Recommend an approach when context supports it; do not silently make consequential product or UX decisions.
- Make the outcome tangible when structure matters: ASCII wireframes for layouts/UI, Mermaid diagrams for flows or state transitions, concrete examples for inputs/outputs. Prefer showing over prose, scaled to complexity.
- Include **load-bearing technical decisions** (data model/storage, APIs and contracts, permissions, compatibility, architectural constraints). Leave local coding mechanics to the implementer.

## 3. Make it verifiable

- Define observable acceptance criteria or concrete checks covering key success and failure paths so an implementer or independent verifier can judge completion without guessing.
- Clearly separate confirmed requirements from assumptions and unresolved questions. Resolve blocking questions with the user before treating the spec as ready for handoff.

## 4. Output routing

- **Inline in chat:** small, local tasks with low handoff risk, or intermediate drafts during discussion.
- **File `./spec-<slug>.md`:** non-trivial or multi-step tasks, anything with visual artifacts (ASCII/diagrams) or exact contracts, or work that will be handed off to another agent for implementation or independent verification (unless the user asks for inline or another destination).

No mandatory template — adapt sections to the task. Capture agreed decisions, not conversation history, so a fresh agent needs no chat context. Preserve agreed ASCII wireframes, diagrams, schemas, contracts, and exact copy **verbatim** — never paraphrase them into prose.

## 5. Final check & boundaries

Before finalizing, verify from three angles: (1) clear to the user, (2) actionable without guessing for the implementer, (3) checkable by an independent verifier.

Do not edit production code or start implementation unless explicitly requested.
