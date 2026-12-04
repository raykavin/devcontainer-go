---
paths:
  - "**/*_test.go"
  - "**/testdata/**"
  - "**/mocks/**"
---

# Testing rules

## Commands

- `go build ./...` and `go vet ./...` as separate steps, then `make lint`,
  then `make test` (`go test -v -race ./...`, always with `-race`).
- If a step can't run (tool missing, no network), say so in the report.
  Never remove or weaken a test to make validation pass.

## Style

- stdlib `testing` is the standard. Use `testify` only if the project
  already uses it.
- Names `TestXxx_Scenario`; subtests with `t.Run`; table-driven tests for
  multiple input/output cases (a `mutate func(*Input)` per case works well).
- Name tests after the behavior they protect, not the implementation.

## Test doubles, in order of preference

1. Hand-written functional mocks: structs with `func` fields implementing a
   `port` interface.
2. `testify/mock`, when testify is already in use.
3. In-memory SQLite (`file:name?mode=memory&cache=shared`) for repositories
   and real multi-table transactions instead of mocking every collaborator.

There is no mock generator in the repository; write mocks by hand (shape
and placement: `.claude/commands/add-mock.md`). Adding a generator such as
mockgen is a new tool and needs approval.

## Required tests by change type

- New HTTP endpoint: unauthorized/forbidden, success, invalid input (400),
  missing resource (404) when applicable.
- New use case or domain rule: happy path + at least one business error.
- Schema change: migrations (or `AutoMigrate`) apply cleanly on an empty
  database.
- Concurrent code (workers, queues, workflows): always tested.

## Coverage and CI

- No arbitrary coverage gate unless the task asks for one.
- New projects get a lint + build + test pipeline from the start; adding CI
  to an existing repository is a recommendation that requires approval.
