# Project bootstrap checklist

Items marked **[decision]** require confirmation from the person responsible.

## 1. Architectural decisions

- [ ] Confirm the service's domain and purpose; record it in `README.md`.
- [ ] **[decision]** Module path (e.g. `github.com/<org>/<service>`).
- [ ] **[decision]** Entity ID type: `uint` autoincrement (default) or
      `uuid.UUID` (IDs exposed or generated externally).
- [ ] **[decision]** Schema strategy: `AutoMigrate` at boot (simple, no
      history/rollback) or versioned SQL migrations + `cmd/migrator` (safer
      for critical data).
- [ ] **[decision]** Asynchronous processing? If yes, plan `cmd/worker`.
- [ ] **[decision]** Production database (Postgres by default) and whether
      SQLite stays for local development.
- [ ] Manual DI in `internal/app/`; no DI framework unless decided otherwise.

## 2. Module and structure

- [ ] `go mod edit -module <path>` and rewrite `my-app/...` imports; `go mod tidy`.
- [ ] Wire `cmd/api/main.go`: flags (`-config`) → `config.Load` with the
      validators the API needs → logger (`infra/log`) → banner
      (`infra/cli`) → database (`infra/database`) → `internal/app` →
      business server + health server (`infra/httpserver.Run`) with graceful
      shutdown on SIGINT/SIGTERM.
- [ ] Remove or justify placeholders: `internal/port/reader/`,
      `internal/domain/writer/`, `internal/adapter/outbound/sqlite/`
      (rename to the real technology), empty `internal/app/*.go` files.
- [ ] Replace template text: banner in `internal/infra/cli/cli.go`
      ("Header 1", "Your Company"), README intro.
- [ ] Makefile targets delegate to `scripts/sh/*.sh`; every referenced path exists.

## 3. Configuration and secrets

- [ ] `configs/api.example.yml` (+ `worker.example.yml` if needed) with
      placeholders only; real files stay gitignored (check `.gitignore` has no
      accidental exception).
- [ ] Every setting validated at startup (`ValidateX` + `Compose`) and
      documented in the example file.
- [ ] Runtime secrets (OIDC client secret, DSN, partner tokens) only in the
      ignored config file or deploy-time environment variables.

## 4. Database

- [ ] Connection through `infra/database.Open` (gobox factory).
- [ ] `BaseModel` embedded in every persisted entity (ID per section 1).
- [ ] Versioned migrations chosen? `gobox/database/migrate`, `cmd/migrator`,
      real `.up.sql`/`.down.sql` from the first migration.
- [ ] `port.TransactionRunner` before the first multi-table write.
- [ ] Pagination through `gobox/pagination`.

## 5. Authentication and authorization

- [ ] `gobox/oidcauth` + `gobox/httpserver/middlewares` (auth, CORS, CSRF);
      login flow with `middlewares.NewAuth` if the API serves a browser app.
- [ ] Permission naming (`"resource:action"`) defined in a single file.
- [ ] Decide on rate limiting for public login/webhook routes.

## 6. Logging and errors

- [ ] Sensitive fields identified up front; redaction before debug logging.
- [ ] Error → HTTP status mapping in every handler from the first endpoint.

## 7. Health checks and container image

- [ ] Health server on its own port with `/healthz` (liveness) and, ideally,
      `/readyz` (readiness) using `gobox/healthcheck`.
- [ ] `scripts/sh/healthcheck.sh` port matches
      `application.health_server_listen_port` (template: script defaults to
      3001, example config uses 8081).
- [ ] `Dockerfile` `COPY` sources are not excluded by `.dockerignore`
      (template: `scripts/` is excluded but the healthcheck script is copied).
- [ ] `make build` and `docker build` succeed on the host.

## 8. Quality

- [ ] `.golangci.yml` with govet, errcheck, staticcheck, ineffassign, unused
      + gofmt/goimports (schema of the installed golangci-lint major version).
- [ ] First endpoint has authorization/success/invalid-input/not-found tests
      as the model for the next ones.
- [ ] CI pipeline running lint + build + test.

## 9. Documentation

- [ ] `README.md` sections: Architecture, Configuration, Local execution,
      Scripts/Makefile, Tests, API documentation.
- [ ] Swagger from the first endpoint (`make swagger`).
- [ ] `AGENTS.md` "Template status" section removed or updated, and agent
      instructions kept in sync with the real structure.

## 10. Deploy

- [ ] Registry naming decided (see `.claude/skills/deploy/deploy-config.md`).
- [ ] Kubernetes/Helm/automated rollback only on explicit request.

Done when `/validate` passes and the definition of done in `AGENTS.md` holds.
