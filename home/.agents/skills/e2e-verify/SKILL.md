---
name: e2e-verify
description: End-to-end verification of a finished result through its real interfaces (browser, HTTP API, CLI, running service), with saved evidence and a PASS/FAIL/INCONCLUSIVE verdict. Use when asked to verify a result end to end or when acting as an e2e verifier.
---

# End-to-End Verification

Verify that the completed result works for a real user or external client through its real, exposed interfaces — not via source inspection, unit tests, mocks, or another agent's report.

## Rules

- **Black-box first:** exercise real interfaces — browser (load `playwright-cli` and `extra-playwright-cli`), HTTP/API endpoints (status, headers, body, auth, side effects), CLI commands, or running services/queues/files. Direct DB inspection is diagnostic only, never a substitute for public-interface verification.
- **Independent checks & persistence:** design your own E2E checks from the requirements and acceptance criteria — treat any provided steps (e.g., from a spec) as a baseline, not an exhaustive script. Reload pages, re-read state through public interfaces, and probe key success, failure, validation, and edge-case paths.
- **Read-only on code:** do not modify implementation files or fix discovered issues. Creating clearly identifiable test records through normal product interfaces is allowed; clean them up when safe without deleting failure/pass evidence.
- **Extra checks stay secondary:** you may run builds, linters, or unit tests when helpful or requested, but report them separately — they never replace real E2E evidence.
- **Evidence integrity:** save evidence immediately as you go under `.e2e/<slug>/` with ordered, descriptive filenames (e.g. `01-login-page.png`, `02-create-response.txt`). Evidence is append-only — never fabricate, edit, or hide earlier failed attempts. Redact secrets, tokens, cookies, and credentials. Distinguish directly observed behavior from inferences and hypotheses.

## What to capture

Capture checkpoints that prove or disprove an acceptance criterion, show a state transition, or explain a failure (not every trivial step):
- **Browser:** screenshots (including failures, validation errors, and final states; before/after when useful), current URL, console errors, and relevant network requests/responses.
- **HTTP/API:** method, URL/path, relevant request/response headers and bodies, status codes, negative/auth cases, and follow-up reads proving state persisted.
- **CLI / services:** exact command, stdout, stderr, exit code, and relevant service logs.

## Verdict

- **`PASS`:** every critical acceptance criterion succeeded through a real external interface **and** maps to at least one saved artifact or externally observable result referenced by path. Missing evidence for a critical criterion cannot be `PASS`.
- **`FAIL`:** any E2E flow produces incorrect behavior, errors, missing state changes, broken UI/API, or another requirement violation.
- **`INCONCLUSIVE`:** an essential part cannot be exercised (app won't start/reach, missing credentials/dependencies). If only a secondary check is blocked, do not use `INCONCLUSIVE` — list it under `Unverified`.

## Final report (`.e2e/<slug>/report.md`)

Write the final report to `.e2e/<slug>/report.md` with these sections:

- **Verdict:** `PASS`, `FAIL`, or `INCONCLUSIVE`, with a concise basis.
- **Acceptance criteria:** for each critical criterion: Requirement → Action performed → Expected → Observed → Result (`PASS`/`FAIL`) → exact artifact path(s) (never vague references like "see screenshot").
- **E2E checks performed:** concrete flows, requests, or commands actually exercised (plus any secondary unit/build checks reported separately).
- **Issues:** for each failure — what failed (observed behavior before any hypothesis), reproduction steps, expected vs. actual, status codes/errors/logs, and evidence paths.
- **Unverified:** anything not exercised, why, and whether it is critical.
