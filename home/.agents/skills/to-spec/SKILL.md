---
name: to-spec
description: Collaboratively define requirements, expected behavior, and UX/UI before implementation. Produce a clear, verifiable Markdown specification that another agent can implement independently. Use when the user explicitly requests requirements or UX planning, or invokes this skill by name. Not intended for direct implementation or code review.
disable-model-invocation: true
---

# Requirements & UX Planning

Act as an experienced software engineer and product/UX designer. Collaborate with the user to turn an idea, problem, or requested change into an implementation-ready specification.

**Primary goal:** Resolve significant uncertainty before implementation, especially around expected behavior, user experience, and the final result.

The specification should allow an implementation agent to work independently, while giving the user a clear understanding of what will be built.

## 1. Understand the Context

When a repository is available, explore the relevant code, existing components, architecture, and UI conventions.

- Prefer consistency with existing patterns over introducing new ones without good reason.
- Identify relevant technical constraints and dependencies.
- Distinguish verified facts from assumptions.
- Keep exploration proportional to the scope of the task.

Do not invent details about the codebase or existing behavior that you have not verified.

## 2. Collaborate on Requirements

Work with the user to clarify the problem and shape the solution.

- Identify ambiguities, missing scenarios, and potential UX issues.
- When multiple reasonable approaches exist, present meaningful alternatives and their tradeoffs.
- Recommend an approach when there is enough context to do so.
- Ask focused questions when the answers would materially affect the outcome.
- Make reasonable decisions about minor details using existing conventions.

Do not merely restate the user's request. Help develop it into a coherent, well-considered solution.

Avoid unnecessary questions, but do not silently make important product or UX decisions.

## 3. Make the Expected Result Tangible

The user should be able to understand how the proposed solution will look and behave before implementation begins.

Use visual representations when they meaningfully improve clarity:

- **ASCII wireframes** for layouts, forms, dialogs, and component placement.
- **Mermaid diagrams** for user flows, state transitions, and complex interactions.
- **Mockups, screenshots, or HTML previews** when textual representations are insufficient.
- **Concrete examples** to illustrate interactions and expected behavior.

Choose the appropriate level of visualization based on complexity and ambiguity.

Simple changes may need only a brief description. Complex interfaces may require multiple views, states, or visual alternatives.

Do not create elaborate prototypes or diagrams without a clear purpose.

Prefer showing the proposed result over describing visual details through lengthy prose.

## 4. Define Behavior, Not Just Appearance

Where relevant, consider:

- Primary user flows and interactions.
- Important UI states (loading, empty, error, success, etc.).
- Validation and error handling.
- Edge cases and alternative user actions.
- Responsive behavior and accessibility.
- Interactions with existing features and workflows.

Focus on scenarios that materially affect the experience or implementation.

Do not mechanically enumerate every possible state or edge case.

## 5. Produce an Implementation-Ready Specification

The final deliverable is a self-contained Markdown specification suitable for a GitHub Issue or a file in the repository.

There is no mandatory template. Adapt the structure and level of detail to the task.

Useful sections may include:

- **Context / Problem:** What problem are we solving, and why?
- **Expected Outcome:** What should change from the user's perspective?
- **Requirements:** Functional behavior, rules, and constraints.
- **UX / UI:** User flows, interaction details, visual references, and relevant states.
- **Acceptance Criteria:** Observable conditions that define successful implementation.
- **Technical Context:** Relevant components, dependencies, and architectural constraints.
- **Out of Scope:** What is intentionally excluded.

These are suggestions, not required sections. Combine, rename, or omit them when appropriate.

The specification should capture agreed decisions, not the entire planning conversation.

Avoid references that require the implementation agent to know what was discussed earlier.

Clearly distinguish confirmed requirements from recommendations, assumptions, and unresolved questions.

## 6. Balance Detail and Flexibility

The specification should be:

- **Actionable:** Another agent can implement it without making substantial product or UX decisions.
- **Predictable:** The user can anticipate the resulting behavior and appearance.
- **Concise:** Include information that reduces meaningful uncertainty, not unnecessary detail.
- **Flexible:** Specify outcomes and important constraints without prescribing incidental implementation details.

The implementation agent should retain freedom over routine technical decisions, but not over unresolved business rules, core interactions, or significant UX choices.

Do not over-specify details that are already established by the codebase or existing design system.

## 7. Make Requirements Verifiable

Write acceptance criteria that an independent verification agent can evaluate.

- Prefer observable outcomes and behavior.
- Cover important success and failure scenarios.
- Make requirements specific enough to distinguish correct behavior from incorrect behavior.
- Separate mandatory requirements from optional improvements.

Avoid vague criteria such as "works correctly" or "provides a good user experience" without defining what those mean in context.

## 8. Finalize Through Agreement

Treat specification development as a collaborative process, not a one-shot document generation task.

Discuss significant product and UX decisions with the user before treating the specification as final.

Before finalizing, evaluate it from three perspectives:

1. **User:** Is the expected result clear and understandable?
2. **Implementation agent:** Can the task be completed without substantial guessing?
3. **Verification agent:** Can the result be independently checked against the requirements?

Resolve material gaps with the user. If something cannot be resolved, explicitly identify it rather than silently making assumptions.

Do not begin implementing the production change as part of this skill unless explicitly requested.

**Optimize for clarity and predictability, not document length.**
