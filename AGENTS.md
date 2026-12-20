# AGENTS.md

Shared instructions for every AI coding agent working in this repository
(Claude Code, Codex, Cursor, Copilot, ...). Claude Code imports this file from
`CLAUDE.md`; other agents read it directly. Keep tool-specific guidance out of
this file.

## Purpose

Template for Go backend services (typically a REST API) built with hexagonal
architecture, a single dev container, and the shared library
[`github.com/raykavin/gobox`](https://github.com/raykavin/gobox) for
cross-cutting concerns (config, logging, HTTP server, OIDC, database,
pagination, health checks). A real project is created by cloning the template
and running `make init` on the host; confirm the service's business purpose in
`README.md` before acting.

**Template status.** The structure and infrastructure wrappers are real; the
application is not wired yet:

- `cmd/api/main.go` is a placeholder (prints "Hello World").
- `internal/app/*.go` and `internal/adapter/inbound/http/route.go` are empty package stubs.
- Directories holding only `.gitkeep` are placeholders for the layers below.
- Comments in `internal/config/config.go` mention files that do not exist yet
  (`internal/infra/oidc/flow.go`, `.../http/handler/auth.go`,
  `.../http/middleware/cors.go`); they describe intended components.

To turn the template into a real service, follow
`.claude/skills/bootstrap-project/SKILL.md` (module rename, wiring
`cmd/api`, configuration, lint, CI, placeholder cleanup).

## Stack

Go 1.26 · Gin (via `gobox/httpserver`) · GORM (via `gobox/database/gorm`),
SQLite for development, Postgres for production · Viper config (via
`gobox/config`, YAML) · zerolog (via `gobox/logger`) · OIDC (via
`gobox/oidcauth`) · swaggo/swag · golangci-lint · Docker multi-stage image ·
VS Code dev container (Debian, fish shell).

## Layers and dependencies

| Layer | Path | Responsibility |
| --- | --- | --- |
| Entrypoints | `cmd/<binary>/main.go` | Flags, config load, call `internal/app`, start/stop the process. No business logic. One binary per lifecycle (api, worker, migrator). |
| Composition | `internal/app/` | Manual dependency injection, in order: `databases.go` → `repositories.go` → `services.go` → `usecases.go` → `handlers.go`. |
| Domain | `internal/domain/{entity,valueobject,errs}` | Entities, value objects, invariants, shared domain sentinels. No I/O. |
| Ports | `internal/port/` | Interfaces consumed by use cases: repositories, external services, `Logger`. |
| Use cases | `internal/usecase/<context>/<operation>.go` | One business operation per file; orchestrates domain + ports. |
| Inbound adapters | `internal/adapter/inbound/http/` | `handler/` (bind, validate, call one use case, map errors), `presentation/` (map results to responses), `route.go` (routes + middleware), `docs/` (generated Swagger). |
| DTOs | `internal/dto/` | HTTP request/response structs with Gin `binding` tags. |
| Outbound adapters | `internal/adapter/outbound/<tech>/` | Implement ports (e.g. `sqlite/`, `postgres/`); the only place with GORM queries, drivers and third-party clients. |
| Infrastructure | `internal/infra/{httpserver,database,log,oidc,cli}` | Thin bootstrapping wrappers over gobox: server config and graceful `Run`, DB `Open`/`Migrate`, `port.Logger` adapter, OIDC client/flow, banner. |
| Config | `internal/config/` | Typed config, `Load(Options)`, per-entry-point `Compose(ValidateX...)`. |
| Request context | `internal/userctx/` | User identity carried in `context.Context`. |

`internal/port/reader/` and `internal/domain/writer/` are reserved placeholders
(read-side ports / write-side domain contracts). Confirm their intended use
with the maintainer before relying on them; default to `internal/port/`.

Dependency rules:

- `domain` imports nothing from `adapter`, `infra`, `config` or `app`.
  GORM struct tags/types on entities are accepted for persistence mapping.
- `usecase` imports only `domain` and `port`, never `adapter/*` or `dto`.
- `adapter/outbound/*` implements `port` interfaces.
- Handlers never implement business rules.
- Wiring happens only in `internal/app/`, called once per `cmd/*/main.go`.
  No DI framework (Fx, Wire, ...) without an explicit decision.

## Commands

Run inside the dev container from the repository root, except `make init`
and the production image targets, which run on the host.

| Task | Command |
| --- | --- |
| Configure the template (host) | `make init`; one step: `make init-project`, `init-git`, `init-ai`, `init-ruflo` |
| Apply the configuration (container) | `make setup` (run on creation); one step: `make setup-git`, `setup-proxy`, `setup-go`, `setup-shell` |
| Compile / vet | `go build ./...` · `go vet ./...` |
| Tests (race detector) | `make test` (`go test -v -race ./...`) |
| Lint | `make lint` (`golangci-lint run`) |
| Run the API | `make run` (`go run ./cmd/api`; once wired it reads `-config configs/api.yml`, as in `.vscode/launch.json`, and serves on :3000) |
| Swagger docs | `make swagger` (output: `internal/adapter/inbound/http/docs`) |
| Production image / push | `make build` · `make deploy` (need Docker, i.e. run on the host) |
| Start an AI session | `make ai` |
| Test agent orchestration offline | `make ai-test` (Node.js) |
| Test agent runtime integration | `make ai-test-cli` (Node.js, Git, Claude Code, simulated provider) |
| Repair AI tooling | `make ai-setup` |

## Conventions

**Implementation**
- Idiomatic Go, explicit composition, minimal abstraction; `snake_case.go` files.
- `context.Context` is the first parameter of every I/O operation.
- Before writing a logger, config loader, response envelope, paginator, OIDC
  verifier, DB factory, retry or HTTP client, use the gobox package
  (`.claude/docs/gobox.md`). Before adding a dependency, check gobox and `go.mod`.
- Errors: sentinels + `fmt.Errorf("...: %w", err)`; handlers map domain errors
  to HTTP status explicitly with `errors.Is`/`errors.As`.
- Log through `port.Logger` (adapter: `internal/infra/log`).

**Configuration**
- Every new setting: field with `mapstructure` tag in `internal/config`,
  validation in a `ValidateX` composed by the entry point that needs it, and an
  entry in `configs/*.example.yml`. Fail fast at startup.
- Real config files (`configs/*.yml`) and `.devcontainer/.env.local` are
  gitignored and hold secrets; only `*.example.*` files are versioned.

**Security (non-negotiable)**
- Authentication via `gobox/oidcauth`; CORS/CSRF/authorization via
  `gobox/httpserver/middlewares`. Never reimplement them.
- Never expose secrets in code, logs, docs, examples or responses. If you find
  a real credential anywhere, report its location without reproducing it.
- Redact personal data before logging, at any level.

**Documentation**
- Code, comments, commit messages and versioned docs in English.
- Update `README.md`, `MANUAL.md`, Swagger annotations and these agent
  instructions in the same change that alters what they describe.

## Rules and references

Read the rule for the area you are about to change before editing it.
Rules are short and mandatory; references hold patterns and rationale.

| Area | Rule | Reference |
| --- | --- | --- |
| Go code, errors, logging, config | `.claude/rules/go.md` | `.claude/docs/gobox.md` |
| HTTP API, handlers, DTOs | `.claude/rules/api.md` | `.claude/docs/api-patterns.md` |
| Persistence, entities, migrations | `.claude/rules/database.md` | `.claude/docs/database-patterns.md` |
| Auth, CORS/CSRF, secrets, webhooks | `.claude/rules/security.md` | — |
| Tests | `.claude/rules/testing.md` | — |
| Dockerfile, scripts, Makefile, dev container | `.claude/rules/infrastructure.md` | — |

Procedures: `.claude/skills/implement-feature/` (feature workflow),
`.claude/skills/validate/` (definition of done),
`.claude/skills/bootstrap-project/` (template → real project),
`.claude/skills/deploy/` (production image).

## Working agreement

**Sources of truth, in order:** (1) explicit requirements of the task;
(2) public contracts already implemented (routes, response format, DB schema);
(3) this file and `.claude/rules/`; (4) `.claude/docs/`; (5) conventions in
the existing code; (6) general engineering practice. If two sources at the
same level conflict, stop and ask.

**Before coding:** read `README.md`, look for an equivalent implementation in
the repository and in gobox, and identify which layer the change belongs to.
Make the smallest coherent change; report unrelated improvements instead of
making them.

**Delegation:** Keep routine changes direct. For parallel work assign exact
disjoint paths, check the baseline of each isolated checkout and inspect
all changes before integrating. Hand off accepted results in dependency
order. The coordinator remains responsible for combined validation. Run
`make ai-test` when changing orchestration behavior and distinguish offline
tests from provider calls.

**Definition of done:**
1. `go build ./...`, `go vet ./...`, `make lint` and `make test` pass. If a
   step cannot run, say so explicitly; never claim it passed.
2. New or changed behavior has tests (see `.claude/rules/testing.md`).
3. Public contracts are preserved, or the break was explicitly approved.
4. Documentation is updated.
5. The final report states what changed, why, and how it was validated.

**Ask for explicit approval before:**
- Incompatible API changes (response format, removed/renamed fields, HTTP verbs).
- Changing the authentication/authorization mechanism.
- Migrations that drop/rename columns or tables, or `ALTER` tables with real data.
- Deleting relevant files or modules.
- Changing framework, database or structural technology (GORM, Gin, ...).
- High-impact dependencies (ORM, DI framework, message broker).
- Changes to gobox that affect other consumers without coordinating a version.
- Changes to the production build/deploy pipeline.
- Removing tests or reducing coverage.
- Broad changes outside the requested scope.

**Never:**
- Invent requirements or architectural decisions.
- Copy or reimplement something gobox already provides.
- Skip hooks (`--no-verify`) or disable lint/tests to make a task pass.
- Delete the persistent caches `/go/bin`, `/go/pkg` (Go tools/modules) or
  `~/.claude` (Claude Code credentials, settings and plugins).
