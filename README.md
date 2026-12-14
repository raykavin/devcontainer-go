# Go Devcontainer Template

[![Go Devcontainer](https://img.shields.io/badge/Go%20Devcontainer-blue?style=flat&logo=go)](https://github.com/raykavin/devcontainer-go)

Single-container Go template optimized for AI coding agents, with an interactive setup and persistent caches.

> **Usage manual:** [MANUAL.md](MANUAL.md) walks through creating a project, daily development, working with Claude Code, building the production image and troubleshooting. This README is the overview and reference.

## Purpose

Provide one consistent environment where an AI agent (or you) can build, run, test, and lint a Go backend from the same shell. No container hopping, no per-machine setup. The repository ships with a hexagonal project skeleton, infrastructure wrappers over [`gobox`](https://github.com/raykavin/gobox), and organized instructions for AI agents.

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
```

Where the answers go:

| File | Content | Versioned |
| --- | --- | --- |
| `.devcontainer/.env.local` | Project name, timezone, Git identity/remote/branch, tokens. Created from `.env.example` | No |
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
make run       # Run the Go application (cmd/api is a placeholder until wired)
make test      # Run tests with the race detector
make lint      # golangci-lint
make build     # Production image
make deploy    # Push the production image
make swagger   # Generate Swagger docs
make ai        # Open Claude Code with Sonnet and an Opus advisor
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

## AI Agents

### How the instructions are organized

| Location | Type | Loaded |
| --- | --- | --- |
| `AGENTS.md` | Shared instructions for every agent: purpose, stack, layers, commands, conventions, approval gates, definition of done | Every session (Claude Code imports it from `CLAUDE.md`; other agents read it natively) |
| `CLAUDE.md` | Claude Code-specific notes: context loading, skills, subagents, guardrails, MCP | Every Claude Code session |
| `CLAUDE.local.md` | Your personal notes and preferences (gitignored) | Every session, if present |
| `.claude/rules/*.md` | Short mandatory rules per area (go, api, database, security, testing, infrastructure), scoped with `paths:` | Only when Claude reads or edits matching files |
| `.claude/docs/*.md` | References: gobox catalog, API patterns, persistence patterns | Only when a rule or skill points to them |
| `.claude/skills/*/SKILL.md` | Procedures: `/implement-feature`, `/validate`, `/handoff`, `/bootstrap-project`, `/deploy` | Description always (except the user-only `/bootstrap-project` and `/deploy`); body when invoked |
| `.claude/commands/*.md` | User shortcuts: `/fix-issue`, `/review-changes`, `/add-tests`, `/add-mock`, `/add-config`, `/audit-deps` (list in `CLAUDE.md`) | Only when you type them |
| `.claude/agents/*.md` | `Explore` for file searches, `code-reviewer` and `security-auditor` for read-only reviews | When delegated to |
| `.claude/hooks/validate-bash.sh` | `PreToolUse` guard for Bash commands | On every Bash tool call |
| `.claude/settings.json` | Shared permissions, hook registration, MCP approval | Every session |
| `.claude/settings.local.json` | Your personal overrides (gitignored) | Every session, if present |

**Why `AGENTS.md` lives at the repository root.** The root is where agents look for it (Codex, Cursor, Copilot, Gemini and others read `./AGENTS.md`). Claude Code reads `AGENTS.md` on its own only when no `CLAUDE.md` exists. Here `CLAUDE.md` imports it with `@AGENTS.md`, so both share one source and no rule is duplicated. A copy under `.claude/` would not be discovered by other tools.

Startup context stays small: only `CLAUDE.md`, `AGENTS.md` and your `CLAUDE.local.md` load in every session. Rules, references and procedures load when the task needs them.

### AI tooling

`init.sh` asks whether to install Claude Code and ECC, then which add-ons to install (only when one of the two is enabled). Everything is installed **inside the container** by `.devcontainer/setup-ai.sh`; nothing is required on the host.

| Choice | What happens |
| --- | --- |
| Claude Code = yes | `anthropic.claude-code` is enabled in `devcontainer.json` (VS Code installs it when the container is created) and the Claude Code CLI is installed with the [official native installer](https://code.claude.com/docs/en/setup) into `~/.local/bin`, linked to `/usr/local/bin/claude`. The extension bundles its own binary for the chat panel; the CLI adds `claude` to the terminal. |
| ECC = yes | [ECC](https://github.com/affaan-m/ECC) is installed as a Claude Code plugin at user scope with the commands from its README: `claude plugin marketplace add affaan-m/ECC` and `claude plugin install ecc@ecc`. Prerequisites are installed when missing: the Claude Code CLI, Git and Node.js (used by ECC hooks). |
| Add-ons | Each selected add-on is installed with its project's official method (table below). Prerequisites are installed when missing: the Claude Code CLI and Node.js. |
| Both = no | The extension line is commented out, no add-on is offered and `setup-ai.sh` exits without installing anything. |

**Node.js.** ECC, ponytail, the `skills` installer and agent-browser need Node.js; the `skills` installer needs 22.20 or later, newer than Debian's package. When `node` is missing or older, `setup-ai.sh` installs the latest official Node.js 24.x LTS build from nodejs.org into `/usr/local`, after verifying its SHA-256 checksum.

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
