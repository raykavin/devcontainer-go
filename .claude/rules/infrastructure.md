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
---

# Build, scripts and environment rules

## Makefile and scripts

- The Makefile is the task entry point; non-trivial targets delegate to
  `scripts/sh/*.sh`. Every path a script references must exist.
- The Makefile orchestrates initialization and the scripts do the work:
  `make init` runs the host steps in `.devcontainer/init/` and `make setup`
  the container steps in `.devcontainer/setup/`. Keep one concern per
  script, each runnable alone through its `init-<name>` or `setup-<name>`
  target, and declare real dependencies as prerequisites.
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
- Lifecycle steps must be idempotent: `make setup` (`postCreateCommand`,
  once per container), `post-start.sh` (every start), and every
  `.devcontainer/setup/` step, which skips work already done. AI tooling
  and Ruflo never fail `make setup`. Setup targets refuse to run outside a
  container.
- The `.devcontainer/init/` steps run on the host and must only need `make`,
  POSIX `sh` and standard Unix utilities (`sed`, `grep`, `od`, `mktemp`);
  everything else is installed inside the container. Each step offers the
  current values as defaults and edits only its own files. Check them with
  `sh .devcontainer/test-init.sh`.

## CI/CD

- Changes to the production build or deploy pipeline require approval.
