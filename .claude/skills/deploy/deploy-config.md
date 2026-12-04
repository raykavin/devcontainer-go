# Deploy configuration

## Make targets

| Target | Runs | Variables |
| --- | --- | --- |
| `make build` | `docker build -f Dockerfile --build-arg APP_NAME=$(PROJECT_NAME) -t $(PROJECT_NAME)-api:$(VERSION) .` | `PROJECT_NAME` (default `my-app`), `VERSION` (default `1.0.0`) |
| `make deploy` | `scripts/sh/deploy.sh $(PROJECT_NAME)-api $(VERSION)` → `docker push <image>:<version>` | same |

`scripts/sh/build.sh <image> <version>` is an equivalent standalone script.

## Image (`Dockerfile`)

- Build stage `golang:1.26-alpine3.22`, `CGO_ENABLED=1` (needed by the SQLite
  driver), entrypoint `cmd/api/main.go` (`GO_BUILD_ENTRYPOINT`), extra flags
  via `GO_BUILD_FLAGS`.
- Runtime stage `alpine:3.22`, non-root user `APP_NAME` (uid/gid 1001),
  timezone from `TZ`, logs in `/var/log/<APP_NAME>`.
- Starts `/usr/local/bin/<APP_NAME> -config <APP_HOME>/config.yml`: mount the
  real config file at `/<APP_NAME>/config.yml`; it is never baked into the image.
- `HEALTHCHECK` runs `scripts/sh/healthcheck.sh` (`wget` on
  `http://localhost:${HEALTH_SERVER_LISTEN_PORT:-3001}/healthz`).

## Registry naming

`deploy.sh` pushes `<PROJECT_NAME>-api:<VERSION>` exactly as built, which
targets Docker Hub. To push elsewhere, tag first and push the tagged name:

```sh
docker tag my-app-api:1.2.0 registry.example.com/team/my-app-api:1.2.0
docker push registry.example.com/team/my-app-api:1.2.0
```

Don't put the registry into `PROJECT_NAME`: it is also the binary and user
name inside the image.

## Pre-flight checks

- [ ] `/validate` passed for the commit being built; working tree clean.
- [ ] Every `COPY` source exists and is not excluded by `.dockerignore`.
      **Known template issue:** `.dockerignore` excludes `scripts/`, but the
      Dockerfile copies `scripts/sh/healthcheck.sh`, so the build fails until
      one of them changes (requires approval: it alters the build).
- [ ] The healthcheck port matches `application.health_server_listen_port`
      (template: script defaults to 3001, `configs/api.example.yml` uses 8081;
      set `HEALTH_SERVER_LISTEN_PORT` at runtime or align them).
- [ ] No secrets in the build context (`.dockerignore` excludes
      `.devcontainer/`, `.env*` and `configs/`).
- [ ] The version tag was never pushed before.
