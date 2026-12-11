---
name: spec-out
description: Use when the user wants to design a change together, work through product or technical decisions, or turn an idea into a specification ready for independent implementation.
---

# Spec out a change

Design the outcome with the user. Write down enough that the user can recognize what they will get, an implementer can build it without deciding what the product should be, and someone else can tell whether it works.

The steps below guide the conversation. They are not a template for the spec. Spend time where a misunderstanding would change the result.

## Understand the intent

Find out who has the problem, what they are trying to do, and where today's experience falls short. Separate the outcome they want from the solution they suggested. Respect explicit constraints; treat tentative ideas as options to explore.

Start with what the user has already told you. If the goal is clear, move straight to investigating the product.

## Walk through what exists

Follow the relevant workflow in the product and codebase. Look for other ways to do the same thing, adjacent features that already solve part of the problem, and existing behavior that would become misleading or obsolete. Check project guidance and established patterns before proposing something new.

Use what you find to uncover decisions, not to produce an inventory. When several paths lead to the same outcome, check whether the change should apply to all of them and where differences are intentional.

Verify facts you can establish yourself. If an unknown could change the design, investigate it or explain what remains uncertain and why it matters.

## Design the outcome together

For user-facing changes, start with the experience. Take a concrete example from the user's own workflow and walk through it from start to finish. Show how the change fits into what they already do, what it replaces, and what happens to existing work. Explore alternate paths and failures where they change the user's choices, expectations, or ability to recover.

Make the part under discussion easy to judge. Sketch a layout in its surrounding screen when placement matters. Show a before-and-after example when behavior changes. Use a sequence or state diagram when order matters. A short example may settle the question better than a full mockup.

For each meaningful choice:

- **Already decided:** apply the user's explicit direction or an established project rule. Flag conflicts rather than quietly choosing a side.
- **Still open and consequential:** explain the difference the user would experience, recommend an option with reasons, and ask them to decide unless they delegated that choice. Start with the choice that most affects the rest of the design.
- **Local implementation detail:** leave it to the implementer.

Don't turn a recommendation into a requirement just because it appeared in a draft. When the user delegates a consequential choice, make the decision and its rationale visible.

## Capture the constraints that matter

Include technical decisions when they constrain the outcome, define a shared contract, or would be expensive to reverse. Examples include who owns data, what survives a restart, what a caller can rely on, and which permissions apply. Explain why the constraint matters. If it changes the proposed experience, revisit that choice with the user.

Where useful, work out concrete technical artifacts such as API contracts, data schemas, database tables, and protocol examples. Distinguish binding decisions from recommended approaches. Preserve useful findings from investigation so the implementer need not rediscover them, without turning tentative designs into requirements.

For infrastructure or internal work, start with the affected caller, operator, or system and the guarantees it needs. A technical contract can be the main deliverable. Don't invent a UI journey for it.

## Design the whole before splitting the work

When a change spans multiple tasks, agree on the end-to-end experience and shared rules before drawing task boundaries. Walk through the combined result once: what would a user encounter that no individual task describes?

If splitting the work, keep shared decisions in the parent spec. Give each task a clear outcome, the relevant parent decisions or precise references to them, and any dependencies. Make sure each part of the agreed experience belongs to a task, especially transitions between features. If a staged release changes what users can do along the way, settle that intermediate behavior too.

## Challenge the draft

**Imagine two materially different implementations that both satisfy the wording. Would the user accept both?**

Run the same scenario through both versions. If the difference matters, show the user where the outcomes diverge and resolve the choice. If both outcomes are acceptable, leave the freedom intact.

Also check the reverse: did the draft prescribe a choice the user never made, the project doesn't require, and the implementer could safely decide?

Make success and important failure cases observable. A scenario that already states the expected result is an acceptance criterion; don't repeat it in a checklist. Specify what must hold, not which test framework, commands, or review process to use.

## Deliver the spec

Lead with the intended change. Keep the scope, agreed behavior, and reasons for consequential constraints easy to find. Preserve agreed wireframes, diagrams, schemas, contracts, and exact copy verbatim. Omit discussion history and implementation plans.

Write for a fresh reader without chat context. Distinguish confirmed decisions from assumptions and open questions. If an unresolved choice could materially change the result, label the document a draft and identify the decision needed before handoff.

Use the user's requested destination. Otherwise, keep small local changes inline and write substantial or handoff-ready specs to `./spec-<slug>.md`. When revising a file, update it in place.

Stop at the spec unless the user explicitly asks for implementation.
