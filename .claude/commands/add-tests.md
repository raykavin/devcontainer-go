---
description: Add or complete tests for a package, file or function following the repository's testing rules, then run them with the race detector.
argument-hint: "<package path, file or function>"
disable-model-invocation: true
---

# Add tests

Target: $ARGUMENTS

1. Read `.claude/rules/testing.md` and the target code. Identify its layer
   and the behavior worth protecting: happy path, business errors, input
   validation, edge cases, and for HTTP handlers the required cases
   (unauthorized/forbidden, success, 400, 404 when applicable).
2. Check existing tests in the package and reuse their helpers and style
   before creating new ones.
3. Write tests:
   - stdlib `testing`, `TestXxx_Scenario` names, `t.Run` subtests,
     table-driven when several inputs share the same assertions;
   - test doubles in the rule's order of preference: hand-written
     functional mocks of `port` interfaces (shape and placement in
     `.claude/commands/add-mock.md`), testify only if the project already
     uses it, in-memory SQLite for repositories and transactions;
   - assert on behavior and returned errors (`errors.Is`), not on
     implementation details.
4. Run `go test -race -run '<TestName>' ./<package>/...` until green, then
   `go vet ./...`.
5. Don't change production code to make it testable without asking. If the
   code is hard to test (hidden dependencies, global state), report it and
   propose the refactor.
6. Report the cases covered, the cases deliberately left out and why, and
   the command output summary.
