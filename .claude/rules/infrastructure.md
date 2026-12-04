---
paths:
  - "Dockerfile"
  - ".dockerignore"
  - "Makefile"
  - "scripts/**"
  - ".devcontainer/**"
  - ".golangci.yml"
  - ".github/**"
  - ".gitlab-ci.yml"
  - "init.sh"
---

# Build, scripts and environment rules

## Makefile and scripts

- The Makefile is the task entry point; non-trivial targets delegate to
  `scripts/sh/*.sh`. Every path a script references must exist.
- `make build`/`make deploy` need Docker, which is not available inside the
  dev container; run them on the host.

## Production image (`Dockerfile`)

- Multi-stage: build on `golang:1.26-alpine3.22`, runtime on `alpine:3.22`,
  non-root user, `HEALTHCHECK` through `scripts/sh/healthcheck.sh`.
- Every `COPY` source must exist and must not be excluded by `.dockerignore`.
- The healthcheck port must match `application.health_server_listen_port`.
- Never copy real configs or env files into an image; configs are mounted at
  runtime (`${APP_HOME}/config.yml`).

## Lint configuration

- A new `.golangci.yml` enables `govet`, `errcheck`, `staticcheck`,
  `ineffassign`, `unused` and the `gofmt`/`goimports` formatters, with a 3m
  timeout. Use the schema of the installed major version
  (`golangci-lint version`: v2 needs `version: "2"`).

## Dev container

- `.devcontainer/devcontainer.json`, `docker-compose.yml` and `.env.example`
  are versioned; `.env.local` holds personal values and is gitignored.
  `containerEnv` overrides `env_file`, so personal values never go in
  `containerEnv`.
- Named volumes `/go/bin`, `/go/pkg` and `~/.claude` persist across rebuilds;
  never delete them.
- Lifecycle scripts must be idempotent: `post-create.sh` (once per
  container), `post-start.sh` (every start), `setup-ai.sh` (AI tooling).
- `init.sh` runs on the host and must only need POSIX `sh` and standard
  Unix utilities (`sed`, `grep`, `od`, `mktemp`); everything else is
  installed inside the container.

## CI/CD

- Changes to the production build or deploy pipeline require approval.
