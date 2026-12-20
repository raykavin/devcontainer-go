---
name: bootstrap-project
description: Turns a fresh clone of this Go devcontainer template into a real service - module rename, cmd/api wiring, configuration, lint, CI and placeholder cleanup - confirming each architectural decision with the user. Use when starting a new project from the template or when asked to set up, bootstrap or initialize the service.
disable-model-invocation: true
---

# Bootstrap a project from the template

Goal: leave the repository compiling, wired, tested and documented for the
real service, without inventing decisions.

## How to run it

1. Read `AGENTS.md` (template status) and `README.md`.
2. Walk through [checklist.md](checklist.md) section by section.
3. Items marked **[decision]** need the user's answer. Collect them in a
   single question round at the start, with a recommendation for each; don't
   decide alone.
4. Apply the changes for each section, then run `/validate`.
5. Report: decisions taken (and by whom), files changed, items left open.

## Notes

- `make init` (host) already configured the dev container: project name,
  Git, Go version, timezone and AI tooling. Don't redo that here; a single
  answer can be changed later with its `make init-<step>` target.
- The module path in `go.mod` is still `my-app`; renaming it touches every
  internal import (`go mod edit -module <path>` + rewrite imports). Do it
  first, before adding code.
- Real configuration files (`configs/api.yml`) and `.devcontainer/.env.local`
  are personal and gitignored: create or edit them only when the user asks,
  and never write real secrets into them yourself.
