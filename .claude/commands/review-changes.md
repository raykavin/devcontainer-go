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
   `configs/`, or the change touches logging of user data or webhook
   handling, also delegate to the `security-auditor` subagent, in parallel
   with the code review.
4. **Consolidate** into a single report grouped as **Blocking**,
   **Should fix** and **Nit**, removing duplicates between the two reviews.
   Keep `path:line` references and the concrete fix for each finding.
5. Do not modify files. End by asking which findings to fix.
