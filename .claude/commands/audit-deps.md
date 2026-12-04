---
description: Audit Go module dependencies - known vulnerabilities, available updates, gobox version and unused modules. Report only; nothing is upgraded without approval.
argument-hint: "[module path to focus on]"
disable-model-invocation: true
allowed-tools:
  - Bash(go list *)
  - Bash(go mod why *)
  - Bash(go version)
---

# Audit dependencies

Focus: $ARGUMENTS

1. **Vulnerabilities.** Run `go version` (standard-library vulnerabilities
   depend on it), then the gopls MCP tool `go_vulncheck` on the module. If
   the gopls MCP server is not enabled, say so; don't install
   `govulncheck` without asking.
2. **Updates.** `go list -m -u -f '{{if and (not .Main) .Update}}{{.Path}} {{.Version}} -> {{.Update.Version}}{{end}}' all`.
   Separate direct dependencies (listed in `go.mod` without
   `// indirect`) from indirect ones, and flag major-version jumps.
3. **gobox.** Report the `github.com/raykavin/gobox` version in use and the
   latest available. Check whether something implemented locally is now
   provided by gobox (`.claude/docs/gobox.md`).
4. **Hygiene.** Modules that look unused (`go mod why -m <module>`), and
   `replace` directives (acceptable only for an unpublished library of our
   own, per `.claude/rules/go.md`).
5. **Report** a table: module, current, available, risk (vulnerability,
   breaking change, routine) and recommendation. Do not run `go get`,
   `go mod tidy` or edit `go.mod`; upgrades of high-impact dependencies
   need approval per `AGENTS.md`.
