---
description: Review the pending changes with the code-reviewer subagent (plus security-auditor when security-sensitive files changed) and return one consolidated report. Read-only.
argument-hint: "[base ref, commit range or paths - defaults to uncommitted changes]"
disable-model-invocation: true
allowed-tools:
  - Bash(git status *)
  - Bash(git diff *)
  - Bash(git log *)
---

# Review pending changes

Scope requested: $ARGUMENTS

Working tree (`git status --short`):

!`git status --short`

1. **Scope.** Without an explicit scope above, review the uncommitted
   changes (staged, unstaged and untracked files). A base ref or commit
   range means `git diff <range>`; paths limit the review to those files.
   If there is nothing to review, say so and stop.
2. **Code review.** Delegate to the `code-reviewer` subagent, passing the
   exact scope.
3. **Security review.** If any changed file is under
   `internal/adapter/inbound/http/`, `internal/infra/oidc/`,
   `internal/infra/httpserver/`, `internal/config/`, `internal/userctx/` or
   `configs/`, or the change touches logging of user data, webhook
   handling, resource authorization, untrusted input, queries, external
   integrations or security-relevant dependencies, also delegate to the `security-auditor` subagent, in parallel
   with the code review.
4. **Efficiency review.** For substantial changes, check unnecessary
   abstractions, duplication, dependencies and scope creep. Use Ponytail
   review when available in read-only mode; otherwise review directly.
   Add an ECC Go specialist only for a concrete gap in native review
   (e.g. concurrency or idiomatic Go). Require read-only behavior, pass
   the exact scope and avoid overlapping reviews.
5. **Consolidate** into a single report grouped as **Critical**, **Blocking**, **Should fix** and **Nit**, removing duplicates between reviews.
   Keep `path:line`, evidence, impact and the concrete fix for each finding. Preserve security severity separately; report unverified concerns and review limitations.
6. Do not modify files. Reuse review evidence only for unchanged relevant inputs; do not launch recursive reviews. End by asking which findings to fix.
