---
name: implement-feature
description: Workflow for implementing or changing a backend feature in this Go service, from requirement to validated, documented change (domain, ports, use case, adapters, wiring, tests, Swagger). Use when asked to add or change an endpoint, use case, entity, repository or external integration.
argument-hint: "[feature or change description]"
---

# Implement a feature

Feature: $ARGUMENTS

Work through the steps in order. Architecture and layer rules are in
`AGENTS.md`; read the rule file of each area before editing it.

In the main session, use `/orchestrate` when the user requests agent
coordination or the feature has useful independent scopes. Keep these
feature steps as the acceptance checklist for every delegated part. A
worker follows only its assigned steps and never invokes orchestration;
the main session owns integration, independent review and final validation.
Keep small or tightly coupled changes direct.

## 1. Understand the expected behavior

- Re-read the requirement. If an ambiguity would change the implementation
  (HTTP verb, response shape, need for a transaction, permission name), ask
  before writing code.
- Decide which layer owns the change: `domain` (rule/invariant), `usecase`
  (orchestration), `adapter/inbound/http` (API contract),
  `adapter/outbound` (database/integration).

For complex or cross-package changes, use plan mode or ECC planning when
available and useful, not both by default. For simple changes, proceed
directly. Apply only layers relevant to the actual project; do not add
HTTP, persistence or wiring scaffolding to a library or worker unless
required.

## 2. Identify affected contracts

- Existing route (request/response shape, status code, verb)? A break needs
  approval (`AGENTS.md`, "Ask for explicit approval before").
- Database schema? Check whether the project uses `AutoMigrate` or versioned
  migrations and follow it (`.claude/rules/database.md`).
- Contract consumed by another service (webhook payload, integration
  format)? Treat it as cross-service and be explicit about compatibility.

## 3. Find existing examples and building blocks

- Search the repository for a similar implementation first: search/list use
  cases, find-or-create flows, `TransactionRunner`, authenticated routes.
- Check gobox before creating any helper or wrapper
  (`.claude/docs/gobox.md`), and `go.mod` before adding a dependency.

- Apply Ponytail guidance when enabled. Reuse existing packages, gobox and
  standard library features; introduce abstractions only for concrete needs.
  Preserve required boundaries, public APIs, error handling and concurrency
  guarantees.

## 4. Domain

- Rules and invariants go in `internal/domain` (entity methods, value
  objects); shared sentinels in `internal/domain/errs`.
- Rules that depend on external state are use-case orchestration.

## 5. Security

- New route: authentication + an operation-specific permission
  (`"resource:action"`); CSRF if it accepts the session cookie.
- Sensitive data (national ID, banking data, personal data) is never logged
  unredacted. Checklist: `.claude/rules/security.md`.

## 6. Persistence

- New entity/column through the project's schema mechanism; never edit an
  applied migration.
- Multi-table writes inside a `TransactionRunner`.
- `Preload` for associations; `gobox/pagination` for search.

## 7. Implement the smallest coherent change

Typical order for a new endpoint:

1. Entity / value object in `internal/domain/`.
2. Port interface in `internal/port/`.
3. Use case `internal/usecase/<context>/<operation>.go`.
4. Repository in `internal/adapter/outbound/<tech>/`.
5. DTOs in `internal/dto/`, presenter in `.../http/presentation/`,
   handler in `.../http/handler/` with Swagger annotations.
6. Route + middleware in `internal/adapter/inbound/http/route.go`.
7. Wiring in `internal/app/` (`repositories.go` → `usecases.go` →
   `handlers.go`).
8. New settings: `internal/config` + `configs/api.example.yml`.

Don't refactor unrelated code; list improvement opportunities in the report.

## 8. Tests

Follow `.claude/rules/testing.md`: endpoint → 401/403, success, 400, 404;
use case → happy path + business error; concurrency → always tested.

## 9. Validate and document

- Select native reviewers using the risk criteria in `CLAUDE.md`.
  Delegate `code-reviewer` for substantial implementation and
  `security-auditor` for security-sensitive changes, even small ones.
  Run independent reviews in parallel when useful. Use Ponytail or ECC
  only for concrete gaps. Consolidate findings and fix in-scope issues
  subject to approval gates before final validation.
- Run `/validate` (build, vet, lint, race tests, and Swagger when an endpoint
  changed). Check `@Failure` against error mapping. Repeat affected checks
  if further edits invalidate their results.
- Update `README.md` sections (architecture, configuration, API) and the
  agent instructions if the change alters what they describe.

## 10. Report

State what changed (files, routes, schema), why, the decisions you made (verb,
migration mechanism, transaction boundaries) and why, remaining risks, and
the validation commands with their results, including skipped or failed
steps. Confirm that any approval-gated operation was approved before it ran.
