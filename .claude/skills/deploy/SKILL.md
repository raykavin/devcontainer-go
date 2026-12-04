---
name: deploy
description: Builds and pushes the production Docker image of this service with make build / make deploy, after validation and pre-flight checks. Use only when the user explicitly asks to build or publish the production image.
disable-model-invocation: true
argument-hint: "[version, e.g. 1.2.0]"
---

# Build and publish the production image

Version requested: $ARGUMENTS

Image details, variables and known issues: [deploy-config.md](deploy-config.md).

## Steps

1. **Environment.** Docker is required and is not available inside the dev
   container. If `docker version` fails, stop and give the user the exact
   commands to run on the host.
2. **Version.** Use the version given above; if none was given, ask. Never
   reuse a tag that was already pushed.
3. **Validation.** Run `/validate`; stop on any failure.
4. **Pre-flight.** Check every item under "Pre-flight checks" in
   `deploy-config.md`; stop and report if one fails.
5. **Build.** `make build VERSION=<version> PROJECT_NAME=<name>` (asks for
   permission). Report the resulting image tag.
6. **Push.** Confirm the target registry and tag with the user, tag the image
   for the registry if needed, then `make deploy VERSION=<version>
   PROJECT_NAME=<name>` or `docker push <registry>/<image>:<version>`.
7. **Report.** Image reference, digest (`docker inspect --format
   '{{index .RepoDigests 0}}'`), validation results, and anything skipped.

Never change the production Dockerfile, scripts or pipeline as part of a
deploy without approval (`AGENTS.md`).
