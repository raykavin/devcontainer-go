# CLAUDE.md

Claude Code entry point. The project context, architecture, commands and
rules shared with other agents live in `AGENTS.md`, imported below. Add only
Claude Code-specific guidance to this file.

@AGENTS.md

## How context is loaded

- **Every session:** this file, `AGENTS.md` (import above) and, if present,
  your personal `CLAUDE.local.md`.
- **On demand:** `.claude/rules/*.md` declare `paths:` and load when you read
  or edit a matching file. When you are about to *create* files in an area,
  read its rule first (table in `AGENTS.md`).
- **Never automatically:** `.claude/docs/*.md` references. Open one when a
  rule or skill points to it.

## Skills (`.claude/skills/`)

| Skill | When |
| --- | --- |
| `/implement-feature` | Adding or changing an endpoint, use case, entity, repository or integration. |
| `/orchestrate [pattern] <task>` | Coordinate independent work, ordered handoffs or competing hypotheses. |
| `/validate` | Before reporting any code change as done. |
| `/handoff [ler\\|focus]` | Save verified session state or read it in a fresh session. User-invoked only. |
| `/bootstrap-project` | Turning a fresh clone of the template into a real service. User-invoked only. |
| `/deploy` | Building/pushing the production image. User-invoked only. |

Use the user-invoked `/handoff` skill before clearing a long session or
when repeated failures indicate context degradation. The skill writes the
root `handoff.md` from verified files and Git evidence, including failed
attempts. After the user runs `/clear`, `/handoff ler` verifies the current
state and asks before continuing. Do not clear automatically or resume
unrelated work from an old handoff.

## Commands (`.claude/commands/`)

Shortcuts that only the user triggers (`disable-model-invocation:
true`), so they add nothing to the context until they are typed. Multi-step
procedures that Claude should also pick up on its own belong in skills.

| Command | What it does |
| --- | --- |
| `/fix-issue <bug>` | Reproduce with a failing test, fix the root cause, validate. |
| `/review-changes [range\|paths]` | `code-reviewer` (+ `security-auditor` for sensitive paths) on pending changes; one consolidated, read-only report. |
| `/add-tests <target>` | Tests for a package, file or function per `.claude/rules/testing.md`. |
| `/add-mock <Interface>` | Hand-written functional mock of a `port` interface. |
| `/add-config <key> <type> <purpose>` | New setting: field, `ValidateX`, `configs/*.example.yml`, tests. |
| `/audit-deps [module]` | Vulnerabilities, available updates, gobox version; report only. |

## Subagents (`.claude/agents/`)

Optional named sessions use `/orchestrate sessions` from Polaris. Sirius and
Vega implement in separate worktrees. Rigel tests acceptance criteria.
Nash reviews the integrated diff in a dedicated session or via one native
`code-reviewer` call. This satisfies the general review below. Keep required
specialist reviews. Only the coordinator delegates.

`make ai` runs Sonnet with Opus as its advisor. The main session owns
integration and final validation. Keep simple changes direct. For useful
independent work or explicit coordination use `/orchestrate`. Assign only
disjoint approved paths to `go-implementer`
in separate worktrees based on local HEAD. Verify actual worker paths and
revisions before integration. Leave dependent edits in the main checkout
when they need uncommitted inputs. Use `evidence-analyst` for independent
hypotheses. Only explicit mesh and hierarchical requests use `peer-analyst`
and `domain-lead`, respectively. See `.claude/docs/orchestration.md`.

Consult the advisor for a difficult
architecture or contract decision, a recurring error, or an unresolved risk
before delivery.

For a scoped search across files, give `Explore` (Haiku) the question and
relevant paths. Ask for `path:line` references. Handle quick lookups
directly and prefer `gopls` for Go symbol queries when available. Use each
subagent's configured model when delegating.

Project reviewers are the primary review layer. Select them automatically
after implementation and before final validation, according to risk:

- `code-reviewer` (Sonnet): substantial features, non-trivial fixes,
  cross-package refactors, changed contracts and explicit code reviews.
  Review correctness, architecture, reuse, complexity and tests.
- `security-auditor` (Opus): security-sensitive changes, including
  auth, permissions, inputs, secrets, sensitive data, database queries,
  external integrations, webhooks and security-relevant dependencies.
  Run even for a small change if the risk warrants it.

Trivial changes need only direct inspection and applicable validation.
Explicit review requests take precedence over the automatic scope.
Run independent reviews in parallel when useful, pass the exact scope
and evidence, and reuse findings only while relevant inputs are unchanged.
Native reviewers are read-only and do not delegate recursively. The parent
agent consolidates findings (Critical, Blocking, Should fix, Nit), resolves
in-scope issues subject to approval gates, and validates the final change.
Use Ponytail or ECC specialists only for concrete gaps in native review,
not as a mandatory second review. If delegation is unavailable, inspect
directly and disclose that limitation. Never claim a review ran if it did not.

## Guardrails (`.claude/settings.json`)

- Pre-approved: Go build/vet/test, lint, `make test|lint|swagger`,
  read-only Git. Asks first: `git push`, `git reset --hard`, `git clean`,
  `make build|deploy`, and the write options of pre-approved commands
  (`go env -w|-u`, `gofmt -w`, `go build -o`, `go test` output files,
  `golangci-lint run --fix`, `git diff|log|show --output`). Denied: reading `.devcontainer/.env.local`,
  `configs/api.yml` and `.env*` files.
- `PreToolUse` hook `.claude/hooks/validate-bash.sh` blocks `--no-verify`,
  deleting the Go/Claude caches or `.git`, and printing local secret files.
  When a command is blocked, do not look for a workaround; explain why the
  command was needed and let the user decide.
- `PreToolUse` hook `.claude/hooks/limit-delegation.sh` lets a
  `domain-lead` make at most two foreground calls per session and lead ID
  to `Explore` or `evidence-analyst`. Never retry a refused delegation.
  Calls from the main session are unaffected.

## MCP servers

- No server is active by default. `.mcp.example.json` documents `gopls`,
  GitHub and Context7; a developer enables them in `.mcp.json` or at local
  scope (`README.md`, "MCP servers").
- When `gopls` is available (pre-approved through `enabledMcpjsonServers`),
  prefer its tools for Go code intelligence before grepping:
  `go_workspace`, `go_search`, `go_file_context`, `go_package_api`,
  `go_symbol_references`, `go_diagnostics`, `go_vulncheck`.

## Plugins and add-ons

ECC and the optional add-ons (ponytail, grill-me, caveman, agent-browser,
find-skills) are installed per developer at user scope, and their skills,
agents and hooks are generic. When they conflict with this repository's
`AGENTS.md`, `CLAUDE.md` or `.claude/rules/`, follow the repository.
Suggest skills found with `find-skills`, but install one only after the user
approves, and only globally (`-g`), never into this repository's
`.claude/skills/`.

## Development efficiency

Prefer the smallest correct, readable and maintainable Go implementation.
Inspect existing packages, gobox and the standard library before writing
helpers or introducing dependencies. Avoid speculative interfaces, wrappers,
generic abstractions and unrelated refactoring. Preserve public contracts,
required architectural boundaries, error handling, context cancellation,
concurrency safety, security and meaningful tests.

- **Ponytail:** when enabled, apply its simplicity guidance throughout
  implementation. Full mode is recommended for daily work; lite for complex
  architecture and ultra for focused simplification. Respect the selected
  mode. Use read-only Ponytail review for substantial changes and a
  repository-wide audit only when requested.
- **ECC:** when enabled, use planning for complex or cross-package changes,
  Go review for concrete gaps in project-native review, and targeted Go
  build or testing assistance when useful. Prefer the project workflows
  and avoid unrelated language, UI and browser specialists for Go tasks.
  Minimal hooks are recommended; keep the project's guardrails active.
- **Caveman:** when installed, enabled and callable by the model, activate
  it for routine development communication unless the developer opts out.
  Respect the selected mode and requests to stop; do not reactivate it
  after an opt-out. Keep progress updates, implementation reports, errors
  and validation summaries concise without omitting technical details,
  blockers or failed checks. Expand when requested or when architectural
  and security decisions need context. Never compress source code,
  comments, documentation, specifications, commit messages, PR descriptions,
  or user-facing application content. If unavailable, communicate concisely
  without claiming the skill was invoked.
- **Context:** prefer gopls when available, scope exploration to affected
  packages, delegate independent tasks only when useful, and compact at
  logical milestones while retaining contracts, decisions and pending
  checks. Use fresh sessions for unrelated tasks.
- **Fallback:** if an optional capability is unavailable, use native
  workflows. Never install or enable tools automatically, override user
  preferences or claim an unexecuted review ran.

Scale the workflow to task risk. Small fixes need no separate planner or
specialist. For libraries, workers and CLI projects derived from this
template, follow their actual structure and public contracts rather than
introducing HTTP layers or service scaffolding. Project rules and approval
gates take precedence over generic plugin guidance. See MANUAL.md, section 9.
