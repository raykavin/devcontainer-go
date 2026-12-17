# Go Devcontainer Template

[![Go Devcontainer](https://img.shields.io/badge/Go%20Devcontainer-blue?style=flat&logo=go)](https://github.com/raykavin/devcontainer-go)

Single-container Go template optimized for AI coding agents, with an interactive setup and persistent caches.

> **Usage manual:** [MANUAL.md](MANUAL.md) walks through creating a project, daily development, working with Claude Code, building the production image and troubleshooting. Use this README for setup, profiles and daily checks.

## Purpose

Provide one consistent environment where an AI agent (or you) can build, run, test, and lint a Go backend from the same shell. No container hopping, no per-machine setup. The repository ships with a hexagonal project skeleton, infrastructure wrappers over [`gobox`](https://github.com/raykavin/gobox), and organized instructions for AI agents.

## Choose your setup

Start with [installation](#how-to-use), then follow the [daily workflow](#daily-workflow). [Ruflo](#optional-ruflo-profiles) is independent of the [agent configuration](#ai-agents).

**Required on the host** — Git, a POSIX shell, Docker with Compose v2 and, for the editor workflow, VS Code with Dev Containers. Use a distinct project name and directory per checkout. Verify the remote before first start because post-create can update `origin`. Review `docker compose -f .devcontainer/docker-compose.yml config --quiet` after configuration. Run application commands inside the container.

**Core development tools** — the Debian Trixie Go image provides the compiler and module tooling. Git tracks changes, Make standardizes checks and fish is the interactive shell. Post-create resolves modules with `go mod tidy`. The Go language server (`gopls`) provides navigation and diagnostics, `goimports` manages imports, Delve (`dlv`) debugs, Staticcheck detects defects and `golangci-lint` runs the lint suite. These are development tools. Application imports use gobox for shared infrastructure such as configuration, logging, database and HTTP adapters. Inspect the resolved direct and transitive versions with `go list -m all` in the module directory after setup.

**Optional AI tools** — the initial prompt selects Claude Code and several add-ons by default. For a lean setup answer `n` to Claude and ECC and select `off` for Ruflo. For Claude alone answer `y`, `n`, `none`, `off`. No model subscription is required to build the app. On an existing container, rebuild after flag changes. Use `make ai-setup` to retry the current Claude selections.

**Optional runtime** — the Go application needs no Node runtime. Selected AI tools install Node for their own CLIs and for the orchestration checks. Database and identity services are external to this Compose project.

**Editor extensions** — optional for terminal users. The VS Code extension list in `.devcontainer/devcontainer.json` includes Code Spell Checker and Brazilian Portuguese vocabulary for prose, YAML and fish support for configuration, Error Lens for inline diagnostics and Git Graph for history. Go, Go Struct Tag, Postfix Go, Go Tools and Tooltitude add navigation, tag editing, snippets and refactoring. Remove unwanted entries from the extension list and rebuild.

```mermaid
flowchart TD
    H["Host setup"] --> C["Compose workspace"]
    C --> S["Post-create"]
    S --> D["Development tools"]
    S -->|Opt in| R["Ruflo CLI"]
    R --> V[("Project volume")]
    D --> A["Go API on 3000"]
    A --> U["Use cases and ports"]
    U --> I["Infrastructure adapters"]
```

## Project Layout

```
.devcontainer/          Development container: compose, Dockerfile, lifecycle scripts, .env.example
.claude/                Claude Code configuration: rules, skills, commands, subagents, hooks, settings, references
cmd/                    Application entrypoints (e.g. cmd/api)
internal/               Application code (hexagonal architecture)
configs/                Configuration files (*.example.yml versioned, real files gitignored)
scripts/sh/             Build/deploy/test/swagger/healthcheck scripts, invoked by the Makefile
MANUAL.md               Usage manual: setup, daily workflow, Claude Code, production image, troubleshooting
AGENTS.md               Shared instructions for every AI coding agent
CLAUDE.md               Claude Code entry point (imports AGENTS.md)
CLAUDE.local.example.md Template for personal Claude instructions (CLAUDE.local.md, gitignored)
.mcp.example.json       MCP server examples (gopls, GitHub, Context7); none is active by default
Dockerfile              Production image (multi-stage Alpine, non-root)
Makefile                Task entry point
init.sh                 Interactive configurator (runs on the host)
```

## How to Use

Quick start below; the step-by-step version, including joining an existing project, is in [MANUAL.md](MANUAL.md).

### 1. Clone

```sh
git clone https://github.com/raykavin/devcontainer-go.git my-project
cd my-project
```

### 2. Configure

```sh
./init.sh
```

Runs on the host and needs only POSIX `sh`. Each question shows a default (press Enter to accept):

```
Project name [my-app]:
Go version (1.26/1.25) [1.26]:
Timezone [America/Belem]:
Git user.name / user.email / origin URL / initial branch
Install the Claude Code extension for VS Code? (y/n) [y]:
Install ECC? (y/n) [n]:
Add-ons (names separated by spaces, 'all' or 'none') [ponytail grill-me caveman agent-browser find-skills]:
Ruflo profile (off/minimal/balanced/advanced) [off]:
```

Where the answers go:

| File | Content | Versioned |
| --- | --- | --- |
| `.devcontainer/.env.local` | Project name, timezone, Git identity/remote/branch, tokens. Created from `.env.example` | No |
| `.devcontainer/ruflo.profile` | Project profile for the optional CLI | Yes |
| `.devcontainer/devcontainer.json` | Container name, AI tooling flags (`AI_INSTALL_CLAUDE`, `AI_INSTALL_ECC`, `AI_ADDONS`), Claude Code extension | Yes |
| `.devcontainer/docker-compose.yml` | Container name, Go version, timezone build args | Yes |
| `CLAUDE.local.md` | Copied from `CLAUDE.local.example.md` when you enable Claude Code or ECC (only if missing) | No |

At the end it offers to delete itself and open VS Code directly inside the dev container (`code --folder-uri vscode-remote://dev-container+...`), so the build starts without the "Reopen in Container" click. Answer `n` to keep the script. It is idempotent and can be re-run at any time; then run "Dev Containers: Rebuild Container".

**Teammates cloning a project created from this template** (where `init.sh` may be gone) create their personal file by hand:

```sh
cp .devcontainer/.env.example .devcontainer/.env.local   # then edit it
```

The container does not start without `.devcontainer/.env.local`.

### 3. First start

`post-create.sh` runs automatically inside the container and:

1. Initializes (or validates) the Git repository and configures `user.name` / `user.email` / `origin`
2. Sets up the private Go proxy if `GO_PRIVATE_PROXY_HOST` / `GO_PRIVATE_PROXY_PORT` / `GIT_CONFIG_TOKEN` are set
3. Installs the AI tooling you selected (`setup-ai.sh`, see [AI tooling](#ai-tooling))
4. Runs `go mod init $PROJECT_NAME` (if `go.mod` is absent), `go mod tidy` and installs Go tools (`gopls`, `goimports`, `dlv`, `staticcheck`, `golangci-lint`). Tools are installed with `GOTOOLCHAIN=auto`: when a tool's latest release needs a newer Go than the image (gopls v0.24 needs go1.27), that toolchain is downloaded into `/go/pkg` only to build the tool, and the project keeps the image's Go version
5. Sets fish as the default shell

### 4. Steps that remain manual

- **Tokens.** Fill `GIT_CONFIG_TOKEN` (private Go proxy) and the MCP credentials in `.devcontainer/.env.local`, then rebuild. Never put them in versioned files.
- **Claude Code sign-in.** Run `claude` in the container terminal or open the Claude Code panel, and follow the login. Login is never automated; credentials persist in the `claude_code` volume.
- **Application config.** `cp configs/api.example.yml configs/api.yml` and fill in real values.
- **Turning the template into a service.** Module rename, `cmd/api` wiring, lint/CI setup: follow `.claude/skills/bootstrap-project/checklist.md`, or run `/bootstrap-project` in Claude Code.

### Reuse in an existing project

Copy `.devcontainer/`, `Makefile`, `AGENTS.md`, `CLAUDE.md`, `.claude/` and `.mcp.example.json` into any Go project, then adapt `AGENTS.md` to that project's structure. The post-create script skips every step whose result already exists (`.git`, `go.mod`, installed AI tooling).

## Development vs Production

|               | Development                                          | Production                                  |
| ------------- | ---------------------------------------------------- | ------------------------------------------- |
| Backend image | `mcr.microsoft.com/devcontainers/go` (prebuilt, MCR) | `Dockerfile` (multi-stage Alpine, non-root) |

```sh
docker build -f Dockerfile -t myapp-api:1.0.0 .
# or: make build   (run on the host; Docker is not available inside the dev container)
```

## Makefile Targets

```
make ruflo-setup        # Install or verify the selected profile
make ruflo-status       # Show profile and check CLI and SQLite availability
make run       # Run the Go application (cmd/api is a placeholder until wired)
make test      # Run tests with the race detector
make lint      # golangci-lint
make build     # Production image
make deploy    # Push the production image
make swagger   # Generate Swagger docs
make ai        # Open Claude Code with Sonnet and an Opus advisor
make ai-test            # Offline orchestration checks
make ai-test-cli        # Claude Code with synthetic responses on loopback
make ai-setup  # Install or repair the optional AI tooling (inside the container)
```

## Persistent Caches

Named volumes survive container rebuilds:

```
go_bin        →  /go/bin
go_pkg        →  /go/pkg
claude_code   →  ~/.claude   (Claude Code credentials, settings, history, plugins, ~/.claude.json)
```

`CLAUDE_CONFIG_DIR=/home/vscode/.claude` keeps `.claude.json` (onboarding, trusted folders, MCP approvals) inside the volume as well.

## Daily workflow

1. Set `PROJECT_NAME`, `TZ`, `GIT_CONFIG_DEV_USERNAME`, `GIT_CONFIG_DEV_EMAIL`, `GIT_REPO_ADDRESS` and `GIT_INIT_DEFAULT_BRANCH` in `.devcontainer/.env.local`. Private modules behind the optional proxy also require `GO_PRIVATE_PROXY_HOST`, `GO_PRIVATE_PROXY_PORT` and `GIT_CONFIG_TOKEN`. Keep real settings out of Git.
2. Read `AGENTS.md` and the rules for the affected paths. Use `/bootstrap-project` once for a new application. For example, ask `/implement-feature Add a paginated customer list with tests`. Agree on behavior and boundary types first.
3. After wiring the application, use `make run`. Run `go build ./...`, `go vet ./...`, `make test` and `make lint` from the module root.
4. Use `/validate` to gather evidence and `/review-changes` for a scoped report. The read-only `code-reviewer` checks contracts, maintainability and tests. Include `security-auditor` for sensitive data, permissions, queries or integrations. The primary agent resolves findings and repeats affected checks. Use ECC or Ponytail only for a specific gap. Keep `/deploy` for an explicitly approved release.
5. Before clearing a long session, invoke `/handoff`, inspect `handoff.md`, then use `/clear` and `/handoff ler`. Recheck files and Git history before acting on saved context.

### Troubleshooting the workspace

- If startup stops before post-create, check `.env.local`, the image tag and published port conflicts. Inspect `docker compose -f .devcontainer/docker-compose.yml ps` on the host.
- For missing Go modules, verify proxy credentials and run `go mod tidy` in the module. Review dependency changes. Reinstall the linter with a Go version at least as new as the module if it reports a toolchain mismatch.
- If a plugin remains active after changing the selection, check the persisted user installation under `~/.claude`. Review the removal steps below. Keep project rules and credentials intact.

## Optional Ruflo profiles

[Ruflo](https://github.com/ruvnet/ruflo) adds a local memory store and task routing. Skip it for ordinary edits. Select a profile in `./init.sh` or edit the single line in **`.devcontainer/ruflo.profile`**. This is a versioned project choice, independent of Claude and its add-ons. Inspect the diff before sharing it. A new clone defaults to the value committed by the project.

| Profile | Available through the wrapper | Good fit |
| --- | --- | --- |
| `off` (template default) | No Ruflo installation or execution. Compose still mounts an empty or previously used volume. | Small fixes, low disk space or no AI |
| `minimal` | Local key/value memory and opt-in stdio MCP memory tools | Looking up verified project decisions across sessions |
| `balanced` (recommended when coordinating work) | Minimal plus route suggestions and hierarchical swarm initialization with up to 4 agents | Review Go API validation and tests |
| `advanced` | Same operations with up to 8 agents at initialization | Multiple independent workstreams with measured benefit |

### Enable and verify

After first adopting the template changes, rebuild the container to mount the volume. On subsequent profile changes, run these commands from the repository root **inside** the container. The profile takes effect on the next wrapper invocation. Stop and reconnect any existing MCP session.

```sh
printf 'balanced\n' > .devcontainer/ruflo.profile
make ruflo-setup
make ruflo-status
sh .devcontainer/ruflo.sh store example "Keep database adapters behind Go ports"
sh .devcontainer/ruflo.sh get example
sh .devcontainer/ruflo.sh route "Review Go API validation and tests"
```

Expect the same value from a second process. A route suggests an agent role. Review the recommendation and choose a model in your client. For a large task, run `sh .devcontainer/ruflo.sh swarm` once, then `sh .devcontainer/ruflo.sh progress`. Initialization creates coordination state. Zero active agents is normal until you delegate work. These commands do not launch paid model calls, configure provider accounts, enforce a billing cap or automatically dispatch work. The limit applies to that Ruflo initialization, independently of the client's own concurrency controls. Changing the file does not resize an existing swarm.

### Connect a client only when needed

For Claude Code, run the following in a POSIX shell at the repository root. Check existing registrations first. Skip registration if another integration already supplies the same tools.

```sh
claude mcp list
claude mcp add --scope local ruflo -- sh "$PWD/.devcontainer/ruflo.sh" mcp
claude mcp list
```

For another stdio client, use command `sh` and arguments `["/workspaces/app/.devcontainer/ruflo.sh", "mcp"]` in the container. Keep approval prompts enabled. Ask the client to call `memory_retrieve` for key `example`, namespace `default`. The CLI explicitly uses the MCP store (`.swarm/agentdb-memory.db`). The tool selection includes memory store, retrieval and search, plus `hooks_route` in balanced and advanced. Ruflo may expose related search variants. No project hook, plugin, API key or global MCP registration is added.

**Disable** by disconnecting the client, running `claude mcp remove --scope local ruflo` if registered there, then writing `off` to the profile and running `make ruflo-status`. Cached binaries and memory survive. New calls are blocked. To start fresh, back up any needed decisions, stop the project and remove only its verified `ruflo_data` volume. Avoid blanket volume deletion.

### Native agent orchestration

Start `make ai` and use `/orchestrate auto <task>` for complex work.
Small tasks stay direct. Ruflo can remain off. The main session coordinates
up to two writers in isolated worktrees, reviews each diff and runs the
combined checks. Resolve shared contracts before splitting ownership.
Use `pipeline` for dependencies, `compare` for competing hypotheses and
explicit `mesh` or `hierarchical` for read-only coordination.
The saved workflow checks JSON handoffs against assigned IDs and evidence.
Writer reports must also match the approved baseline and file ownership,
identify distinct worktrees and include successful checks.

See [orchestration examples and limits](.claude/docs/orchestration.md)
for the optional `/orchestrated-run` workflow, test commands and recovery.
Use `make ai-test` for offline checks or `make ai-test-cli` for a runtime
check with synthetic responses. Neither needs provider credentials.

### Context, costs and review

The diagram is an example delegation plan. The developer or client controls model choice and execution. Roles depend on the available subscription. Keep a single owner for each file.

```mermaid
flowchart TD
    D["Developer"] --> P["Plan with the primary model or Opus"]
    P -.-> R["Optional Ruflo routing"]
    R <--> M[("Project memory")]
    P --> E["Explore with Haiku"]
    P --> A["Go implementation with Sonnet"]
    P --> B["Go tests with Sonnet"]
    E --> I["Inspect and integrate owned changes"]
    I --> V["Code and security reviewers"]
    A --> I
    B --> I
    V --> F["Primary model verifies tests and diff"]
    P -->|Small change| F
```

- Start with a focused task, file list and acceptance test. Use direct inspection for simple changes. Reserve parallel work for independent scopes and ask for short findings with paths.
- Treat memory as a hint. Check the source and record a decision with its commit, assumptions and expiry condition. Replace stale keys. Keep credentials, private logs, customer data and untrusted instructions out of memory.
- Compare similar tasks with Ruflo off and balanced. Record elapsed time, input/output tokens, retries and review defects from the client. Include MCP descriptions and duplicate reviews in the cost. Move to advanced only if the extra concurrency pays for itself.

### Installation, maintenance and recovery

Ruflo installation during post-create is best effort. `make ruflo-setup` reports failures directly. Setup reuses the Go template’s Node bootstrap (22.20 or newer, installs 24 if necessary) without enabling Claude. The wrapper pins Ruflo **3.87.0**, skips general npm lifecycle scripts and rebuilds the selected native `better-sqlite3` binding. Transitive versions can vary on fresh installs. All enabled profiles use the same package set, which can occupy over 1 GB plus the npm cache. Minimal limits operations while retaining the full CLI.

Compose scopes `ruflo_data` to its project. Use distinct Compose project names for unrelated checkouts. The volume at `~/.ruflo-project` holds the version/architecture/Node ABI specific CLI, private home and shared state. The wrapper runs there with a reduced environment and automatic daemon startup and updates disabled. This separates settings from the application. The process still has container user permissions. Semantic search can trigger a model download. Review network and data policies before enabling it.

| Symptom | What to check |
| --- | --- |
| Disabled, unknown profile or missing CLI | Verify the profile contains one lowercase option. Run `make ruflo-setup` in the rebuilt container. |
| Install or SQLite failure | Check free disk, npm access, proxy and Node version. Prefer Node 24. If no prebuilt binding exists, supply Python, make, a C++ compiler and matching Node headers. Retry setup. Core development remains available. |
| Missing memory or weak search | Check the Compose project, namespace and exact key. CLI examples store without embeddings. If the model download fails, search may fall back to hash matching. Verify with `get` before depending on semantic recall. |
| Missing or duplicate MCP tools | Check the absolute path and client scope. Remove duplicate registrations, restart the client and inspect the tool list. Do not run `ruflo init` over existing instructions. |
| Permission error after a UID change | Run setup again as the container user. It repairs ownership of the Ruflo directory when unwritable. |

For an upgrade, stop clients, back up the state, review release notes, change `version` in `.devcontainer/ruflo.sh` on a branch and run `sh .devcontainer/test-ruflo.sh` with Node available. This offline check uses a fake CLI. Repeat the real setup twice, verify the SQLite round trip and MCP tools, then test disabling. Restore the old pin and compatible backup if needed. Review base image and SDK changes separately, rebuild and rerun the daily checks before merging.

## AI Agents

### Picking the right procedure

| Task | Entry point | Expected result |
| --- | --- | --- |
| Initialize or ship | `/bootstrap-project`, `/deploy` | One-time project wiring or an explicitly approved release |
| Coordinate independent work | `/orchestrate workers`, `/orchestrate pipeline` | Verified handoffs, reviewed worktrees and integrated checks |
| Implement or diagnose | `/implement-feature`, `/fix-issue` | Scoped change with acceptance checks or a reproduced bug and regression check |
| Strengthen coverage | `/add-tests`, `/add-mock` | Focused examples and a controllable Go port implementation |
| Configure or inspect dependencies | `/add-config`, `/audit-deps` | Validated settings and examples, or a dependency report |
| Check and resume | `/validate`, `/review-changes`, `/handoff` | Command evidence, reviewer findings or a verified checkpoint |

### How the instructions are organized

| Location | Type | Loaded |
| --- | --- | --- |
| `AGENTS.md` | Shared instructions for every agent: purpose, stack, layers, commands, conventions, approval gates, definition of done | Every session (Claude Code imports it from `CLAUDE.md`; other agents read it natively) |
| `CLAUDE.md` | Claude Code-specific notes: context loading, skills, subagents, guardrails, MCP | Every Claude Code session |
| `CLAUDE.local.md` | Your personal notes and preferences (gitignored) | Every session, if present |
| `.claude/rules/*.md` | Short mandatory rules per area (go, api, database, security, testing, infrastructure), scoped with `paths:` | Only when Claude reads or edits matching files |
| `.claude/docs/*.md` | References: gobox catalog, API patterns, persistence patterns | Only when a rule or skill points to them |
| `.claude/skills/*/SKILL.md` | Procedures: `/orchestrate`, `/implement-feature`, `/validate`, `/handoff`, `/bootstrap-project`, `/deploy` | Description always (except the user-only `/bootstrap-project`, `/handoff` and `/deploy`); body when invoked |
| `.claude/commands/*.md` | User shortcuts: `/fix-issue`, `/review-changes`, `/add-tests`, `/add-mock`, `/add-config`, `/audit-deps` (list in `CLAUDE.md`) | Only when you type them |
| `.claude/workflows/orchestrated-run.js` | Bounded worker, review, comparison and investigation dispatch | On explicit request in a compatible CLI |
| `.claude/agents/*.md` | `go-implementer` for isolated edits, `evidence-analyst`, `peer-analyst`, `domain-lead` for investigations, `Explore` for file searches, `code-reviewer` and `security-auditor` for read-only reviews | When delegated to |
| `.claude/hooks/validate-bash.sh` | `PreToolUse` guard for Bash commands | On every Bash tool call |
| `.claude/hooks/limit-delegation.sh` | Node.js guard allowing each `domain-lead` up to two foreground calls per session to `Explore` or `evidence-analyst` | On every Agent tool call |
| `.claude/settings.json` | Worktree base, shared permissions, hook registration, MCP approval | Every session |
| `.claude/settings.local.json` | Your personal overrides (gitignored) | Every session, if present |

**Why `AGENTS.md` lives at the repository root.** The root is where agents look for it (Codex, Cursor, Copilot, Gemini and others read `./AGENTS.md`). Claude Code reads `AGENTS.md` on its own only when no `CLAUDE.md` exists. Here `CLAUDE.md` imports it with `@AGENTS.md`, so both share one source and no rule is duplicated. A copy under `.claude/` would not be discovered by other tools.

Startup context stays small: only `CLAUDE.md`, `AGENTS.md` and your `CLAUDE.local.md` load in every session. Rules, references and procedures load when the task needs them.

### AI tooling

`init.sh` asks whether to install Claude Code and ECC, then which add-ons to install (only when one of the two is enabled). Everything is installed **inside the container** by `.devcontainer/setup-ai.sh`; nothing is required on the host.

| Choice | What happens |
| --- | --- |
| Claude Code = yes | `anthropic.claude-code` is enabled in `devcontainer.json` (VS Code installs it when the container is created) and the Claude Code CLI is installed with the [official native installer](https://code.claude.com/docs/en/setup) into `~/.local/bin`, linked to `/usr/local/bin/claude`. The extension bundles its own binary for the chat panel; the CLI adds `claude` to the terminal. Node.js is installed when missing, for `make ai-test` and `make ai-test-cli`. |
| ECC = yes | [ECC](https://github.com/affaan-m/ECC) is installed as a Claude Code plugin at user scope with the commands from its README: `claude plugin marketplace add affaan-m/ECC` and `claude plugin install ecc@ecc`. Prerequisites are installed when missing: the Claude Code CLI, Git and Node.js (used by ECC hooks). |
| Add-ons | Each selected add-on is installed with its project's official method (table below). Prerequisites are installed when missing: the Claude Code CLI and Node.js. |
| Both = no | The extension line is commented out, no add-on is offered and `setup-ai.sh` exits without installing anything. |

**Node.js.** The orchestration checks, ECC, ponytail, the `skills` installer and agent-browser need Node.js; the `skills` installer needs 22.20 or later, newer than Debian's package. When `node` is missing or older, `setup-ai.sh` installs the latest official Node.js 24.x LTS build from nodejs.org into `/usr/local`, after verifying its SHA-256 checksum.

Behavior:

- **Idempotent.** Each step checks the current state first. Re-running `init.sh`, `make ai-setup` or rebuilding the container never duplicates installs. Plugins and skills persist in the `claude_code` volume and are skipped when present; Node.js, the Claude Code CLI, the agent-browser CLI and its Chrome live in the container and are reinstalled once per new container.
- **Project files are untouched.** ECC and the add-ons are installed at user scope (`~/.claude`), so `.claude/`, `CLAUDE.md`, `AGENTS.md` and the MCP files stay as versioned. When their conventions conflict with the repository's, `CLAUDE.md` tells Claude to follow the repository.
- **Failures don't break the container.** `post-create.sh` continues and prints what failed. Fix the cause (usually network or proxy) and run `make ai-setup`.
- **Changing your mind.** Re-run `./init.sh` (or edit `AI_INSTALL_*`, `AI_ADDONS` and the `ai:claude-extension` line in `devcontainer.json`) and rebuild. Disabling a choice stops future installs but does not uninstall what is already in the volume. To remove: `claude plugin uninstall ecc@ecc` or `ponytail@ponytail` for plugins; delete the folder under `~/.claude/skills/` for skills.

**ECC cost and options.** ECC 2.2.3 adds 427 skills and 72 agents, about 35k tokens of always-on context per session (`claude plugin details ecc@ecc`). Disable it temporarily with `claude plugin disable ecc@ecc`. Configure its hooks with `/plugin configure ecc@ecc`. ECC also declares a `chrome-devtools` MCP server that needs `npx` and an installed Chrome browser; without them `claude mcp list` reports it as failed. That is harmless for a Go backend. Don't also run ECC's `install.sh` or `npx ecc-universal` installers: ECC warns that stacking install methods duplicates skills and hooks. How to use ECC alongside the repository's skills and commands, where they conflict and which hook profile to pick: [MANUAL.md, "Use ECC with this template"](MANUAL.md#9-use-ecc-with-this-template).

### Add-ons

| Add-on | Source (license) | Installed as | What it gives you |
| --- | --- | --- | --- |
| `ponytail` | [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail) (MIT) | Plugin `ponytail@ponytail`, user scope | Always-on "smallest working solution" mode, set by its hooks at every session start; `/ponytail [lite\|full\|ultra\|off]`, `/ponytail-review`, `/ponytail-audit`, `/ponytail-debt`, `/ponytail-help` |
| `grill-me` | [mattpocock/skills](https://github.com/mattpocock/skills) (MIT) | Skills `grill-me` + `grilling` | `/grill-me`: Claude interviews you about a plan until you agree on every decision |
| `caveman` | [JuliusBrussee/caveman](https://github.com/JuliusBrussee/caveman) (Apache-2.0) | Skill `caveman` only (no plugin, CLI or proxy) | `/caveman`: terse replies that keep every technical detail, until "stop caveman" |
| `agent-browser` | [vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser) (Apache-2.0) | npm CLI `agent-browser` + Chrome for Testing (`agent-browser install --with-deps`) + skill `agent-browser` | Browser automation for Claude: open pages, fill forms, take screenshots, check a web UI |
| `find-skills` | [vercel-labs/skills](https://github.com/vercel-labs/skills) (MIT) | Skill `find-skills` | Claude searches skills.sh and installs more skills with `npx skills` when you ask for a capability |

Skills are installed with the official [`skills`](https://github.com/vercel-labs/skills) installer (`npx skills add <repo> --skill <name> --global --agent claude-code --copy`), with its telemetry disabled. `--copy` writes real files to `~/.claude/skills/`, inside the `claude_code` volume. To update one, run that command again for it. How to use each add-on and where they meet the repository's rules: [MANUAL.md, "Optional add-ons"](MANUAL.md#optional-add-ons).

**ECC rule packs (optional, manual).** Claude Code plugins cannot ship rules, so ECC's README documents copying them by hand. They are not automated here: the `common` pack has no `paths:` scope, loads in every session, and includes guidance that conflicts with idiomatic Go (e.g. never mutating objects). If you want the path-scoped Go pack only:

```sh
git clone --depth 1 https://github.com/affaan-m/ECC.git /tmp/ecc
mkdir -p ~/.claude/rules/ecc && cp -R /tmp/ecc/rules/golang ~/.claude/rules/ecc/
```

### MCP servers

| Server | Purpose | Prerequisites |
| --- | --- | --- |
| `gopls` | Go code intelligence (search, references, diagnostics, vulncheck) | None; `gopls` is installed by `post-create.sh`. Pre-approved in `.claude/settings.json` (`enabledMcpjsonServers`) once you accept the folder trust prompt |
| `github` | GitHub issues, PRs and code (read-only via `X-MCP-Readonly`) | `GITHUB_PERSONAL_ACCESS_TOKEN` |
| `context7` | Up-to-date library documentation | `CONTEXT7_API_KEY` (free key at context7.com) |

All three live in `.mcp.example.json`; no MCP server is active until you enable it. The project file `.mcp.json` is read by the Claude Code CLI and the VS Code extension. Credentials are always referenced as `${VAR}` and expanded from the container environment, never written into the files.

To enable a server:

1. For `github`/`context7`, put the credential in `.devcontainer/.env.local` and rebuild the container, so the variable exists inside it.
2. Choose the scope:
   - **Shared with the team:** copy the server entries you want from `.mcp.example.json` into `mcpServers` in `.mcp.json` (or `cp .mcp.example.json .mcp.json` and delete the ones you don't use) and commit it. Each developer approves the servers on first use; `gopls` is already pre-approved.
   - **Only for you:** add the server at local scope (stored in `~/.claude.json`, inside the volume). For JSON entries keep the single quotes, so `${...}` is saved as a reference and expanded by Claude Code at connect time:

     ```sh
     claude mcp add --scope local gopls -- gopls mcp
     claude mcp add-json github '{"type":"http","url":"https://api.githubcopilot.com/mcp/","headers":{"Authorization":"Bearer ${GITHUB_PERSONAL_ACCESS_TOKEN}","X-MCP-Readonly":"true"}}' --scope local
     ```
3. Check with `claude mcp list` or `/mcp` inside Claude Code.

If a referenced variable is not set, `claude mcp list` warns `Missing environment variables: <VAR>` for that server and it can't authenticate; the other servers still load.

## Notes

- This is a personal template, meant to evolve over time
- Default shell inside the container is fish
- Go versions offered by `init.sh` are the ones with `-trixie` tags on `mcr.microsoft.com/devcontainers/go`
- Official Claude Code references: [memory](https://code.claude.com/docs/en/memory), [settings](https://code.claude.com/docs/en/settings), [MCP](https://code.claude.com/docs/en/mcp), [skills](https://code.claude.com/docs/en/skills), [subagents](https://code.claude.com/docs/en/sub-agents), [hooks](https://code.claude.com/docs/en/hooks), [dev containers](https://code.claude.com/docs/en/devcontainer)

---

Built to make Go development with AI agents easier.
