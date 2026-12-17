---
name: validate
description: Runs this repository's definition-of-done checks (go build, go vet, golangci-lint, race-enabled tests) and reports the results honestly. Use before declaring any code change complete, or when asked to check, verify or validate the code.
---

# Validate a change

Run each step from the repository root, in order, as separate commands so a
failure is attributable. Continue after a failure only when the remaining
steps still give useful signal (e.g. vet after a lint failure).

1. `go build ./...`
2. `go vet ./...`
3. `make lint` (`golangci-lint run`)
4. `make test` (`go test -v -race ./...`)
5. If an endpoint or its annotations changed: `make swagger`, then
   `go build ./...` again.

For orchestration changes also run `make ai-test` and, with Claude Code
installed, `make ai-test-cli` in the repository root.
Report those offline checks separately from authenticated model runs.

## Rules

- Reuse successful checks only if the exact command, scope and relevant
  inputs are unchanged and results are available. Plugin diagnostics are
  not substitutes for required checks.
- Use ECC Go build or testing assistance when available for targeted
  troubleshooting, without weakening project validation.

- A step that can't run (tool missing, no network to fetch modules, Go
  toolchain mismatch) is reported as **not run** with the reason; never as
  passed.
- Never delete, skip (`t.Skip`), weaken a test or disable a linter to get a
  green result. Fix the cause, or report the failure.
- Fix only failures caused by the current change. Pre-existing failures are
  reported separately, not fixed silently.
- The template has no `.golangci.yml` yet: golangci-lint runs with its
  defaults. Add one only if the task asks (see
  `.claude/rules/infrastructure.md`).

## Report format

```
Validation
- go build ./...     ok | failed (<summary>) | not run (<reason>)
- go vet ./...       ...
- make lint          ...
- make test          ... (<n> packages, failures: <names>)
- make swagger       ... | n/a
```

Then list any remaining definition-of-done items from `AGENTS.md` that are
not satisfied (missing tests, docs, approvals).
