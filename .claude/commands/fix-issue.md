---
description: Fix a bug test-first - reproduce it with a failing test, fix the root cause with the smallest change, then validate.
argument-hint: "<bug description, error message or issue link>"
disable-model-invocation: true
---

# Fix an issue

Issue: $ARGUMENTS

For an explicit orchestration request or independent diagnostic questions,
the main session may use `/orchestrate swarm` for competing hypotheses or
`/orchestrate pipeline` for dependent stages. Keep one implementation path
after diagnosis, reuse the evidence below, and validate the integrated fix.
Workers never invoke orchestration themselves. Small fixes stay direct.

1. **Understand.** Restate the expected vs. actual behavior in one or two
   sentences. If the report is ambiguous about the expected behavior, ask
   before changing code.
2. **Locate.** Find the code path involved (gopls MCP tools such as
   `go_search` / `go_symbol_references` when available, before grepping). Identify the layer that owns the
   defect (`AGENTS.md`, "Layers and dependencies") and read that area's rule
   in `.claude/rules/`.
3. **Reproduce.** Write a test that fails because of the bug, following
   `.claude/rules/testing.md`, and run it to confirm it fails for the
   reported reason. If the bug can't be reproduced in a test (environment,
   timing, external service), explain why and agree on another verification
   before fixing.
4. **Fix the root cause** with the smallest coherent change, in the layer
   that owns it. Don't patch symptoms in a handler when the defect is in a
   use case or adapter. Report unrelated problems you notice instead of
   fixing them.
   Prefer existing helpers, gobox and standard library features. Apply
   Ponytail when enabled, preserving regression tests and required error
   handling. Use ECC Go build/testing assistance only for non-trivial
   diagnostic gaps.
5. **Review.** Apply the risk criteria in `CLAUDE.md`: delegate
   `code-reviewer` for non-trivial fixes and `security-auditor` for
   security-sensitive changes regardless of size. Reuse evidence, resolve
   in-scope findings subject to approval gates and avoid duplicate reviews.
   Small low-risk fixes need only direct inspection.
6. **Validate.** Run the new test, then `/validate`.
7. **Report:** root cause, the fix (`path:line`), the regression test, the
   validation results, and any public contract affected (a break needs
   approval per `AGENTS.md`).
