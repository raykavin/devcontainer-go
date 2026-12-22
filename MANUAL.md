# Usage Manual

Step-by-step guide to working with this template: creating a project,
day-to-day development inside the dev container, working with Claude Code,
building the production image and fixing common problems.

`README.md` is the overview and reference (layout, `make init` answers,
init and setup steps, AI tooling behavior, MCP details); this manual links to
it instead of repeating it. Architecture and coding rules live in `AGENTS.md`.

## Contents

1. [Prerequisites](#1-prerequisites)
2. [Create a project from the template](#2-create-a-project-from-the-template)
3. [Join an existing project](#3-join-an-existing-project)
4. [Configure the environment](#4-configure-the-environment)
5. [Daily development](#5-daily-development)
6. [Turn the template into a service](#6-turn-the-template-into-a-service)
7. [Work with Claude Code](#7-work-with-claude-code)
8. [Manage the optional AI tooling](#8-manage-the-optional-ai-tooling)
9. [Use ECC with this template](#9-use-ecc-with-this-template)
10. [Extend the AI setup](#10-extend-the-ai-setup)
11. [Build and publish the production image](#11-build-and-publish-the-production-image)
12. [Persistent data and resets](#12-persistent-data-and-resets)
13. [Troubleshooting](#13-troubleshooting)

## 1. Prerequisites

On the host you only need:

- Docker with Compose v2 (Docker Engine on Linux, Docker Desktop on macOS or
  Windows).
- VS Code with the Dev Containers extension
  (`ms-vscode-remote.remote-containers`).
- Git, `make` and a POSIX shell to run `make init` (Linux, macOS or WSL).
- Optional: the `code` command on your `PATH`, so `make init` can open the
  container for you.

Go, Node.js, Claude Code and every Go tool are installed inside the
container. Nothing else is required on the host.

## 2. Create a project from the template

1. Clone the template under the new project's name and run the configurator:

   ```sh
   git clone https://github.com/raykavin/devcontainer-go.git my-service
   cd my-service
   make init
   ```

2. Answer the questions (Enter accepts the default shown in brackets). The
   steps run in this order: project name, Go version and timezone
   (`init-project`); Git identity, remote and initial branch (`init-git`);
   whether to install Claude Code and ECC, and which Claude Code add-ons you
   want (`init-ai`, section 7); the Ruflo profile (`init-ruflo`). Each step
   saves its answers when it finishes. Where each answer is stored: README,
   [Configure](README.md#2-configure).

3. At the end, `make init` prints the configuration and offers to open VS
   Code directly in the dev container. Answer `n` to open it later: run
   `make init-open`, or open the folder in VS Code and run **Dev Containers:
   Reopen in Container**.

4. Wait for the first build. The container runs `make setup`, which
   configures Git, the optional private Go proxy, the AI tooling, Ruflo,
   `go.mod`, the Go tools and the shell; follow its progress in the terminal
   VS Code opens. It takes a few minutes the first time; later rebuilds reuse
   the cached volumes and skip what is already installed. Steps, order and
   dependencies: README, [Initialization and setup](README.md#initialization-and-setup).

5. Check the environment in the container terminal:

   ```sh
   go version
   golangci-lint version
   make help
   claude --version        # if you chose Claude Code or ECC
   ```

6. Finish the manual steps: tokens in `.devcontainer/.env.local` (section 4),
   application config (`cp configs/api.example.yml configs/api.yml`) and the
   Claude Code sign-in (section 7).

### Change one setting later

Every answer belongs to one step, and a step can run alone. It offers the
current values as defaults and edits only its own files:

| To change | On the host | Then |
| --- | --- | --- |
| Project name, Go version, timezone | `make init-project` | Rebuild the container |
| Git identity, remote, initial branch | `make init-git` | Rebuild the container |
| Claude Code, ECC, add-ons | `make init-ai` | Rebuild, or `make ai-setup` in the container for new add-ons |
| Ruflo profile | `make init-ruflo` | `make ruflo-setup` in the container |
| Check the current values | `make init-summary` | — |

Inside the container, re-run a setup step the same way: `make setup-go`,
`make setup-proxy`, `make ai-setup` or the whole `make setup`. Finished work
is skipped.

## 3. Join an existing project

After cloning a project created from this template:

```sh
make init-git    # creates .devcontainer/.env.local and asks for your Git identity
# add any tokens you need to .devcontainer/.env.local
cp configs/api.example.yml configs/api.yml
# edit configs/api.yml with real values for local development
```

`make init-git` changes only your gitignored `.env.local`; the project's
versioned choices (Go version, AI tooling, Ruflo profile) stay as committed.
To create the file by hand instead:
`cp .devcontainer/.env.example .devcontainer/.env.local`, then edit it.

Then open the folder in VS Code and run **Dev Containers: Reopen in
Container**. The container does not start without `.devcontainer/.env.local`.

Both files are gitignored and stay on your machine. If you want personal
Claude Code instructions, also copy `CLAUDE.local.example.md` to
`CLAUDE.local.md` (section 7).

## 4. Configure the environment

### Personal settings: `.devcontainer/.env.local`

Loaded into the container by `docker-compose.yml` (`env_file`). Never commit
it; `.devcontainer/.env.example` is the versioned template.

| Variable | Used for |
| --- | --- |
| `PROJECT_NAME` | `go mod init` on the first start |
| `TZ` | Container timezone |
| `GIT_CONFIG_DEV_USERNAME`, `GIT_CONFIG_DEV_EMAIL` | `git config --global user.name/user.email` |
| `GIT_REPO_ADDRESS`, `GIT_INIT_DEFAULT_BRANCH` | `origin` remote and initial branch |
| `GIT_CONFIG_TOKEN`, `GO_PRIVATE_PROXY_HOST`, `GO_PRIVATE_PROXY_PORT` | Private Go module proxy (all three required) |
| `GITHUB_PERSONAL_ACCESS_TOKEN`, `CONTEXT7_API_KEY` | Optional MCP servers |

Rules:

- Values are read literally. Wrap a value in single quotes if it contains
  `$` or ` #`.
- Changes apply only to a new container: run **Dev Containers: Rebuild
  Container**. Reloading the window is not enough.
- Every lifecycle step is idempotent, so rebuilding is always safe.

### Private Go module proxy

When `GO_PRIVATE_PROXY_HOST`, `GO_PRIVATE_PROXY_PORT`,
`GIT_CONFIG_DEV_USERNAME` and `GIT_CONFIG_TOKEN` are all set,
`make setup-proxy` (`.devcontainer/setup/proxy.sh`) runs on container
creation. It starts a local nginx TLS proxy for the host, points the host
name to it in `/etc/hosts`, configures Git to authenticate with your token
and sets `GOPRIVATE`, `GONOSUMDB` and `GONOPROXY`. The token is written only
to the container's Git configuration, never to the repository. nginx does
not survive a container restart: run `make setup-proxy` again, which keeps
the certificate and only reloads or starts nginx.

### Application configuration: `configs/api.yml`

- Copy it from `configs/api.example.yml`. The real file is gitignored and
  holds secrets (OIDC client secret, DSN).
- Sections: `application`, `server`, `oidc`, `cors`, `databases`. Every
  field is documented in `internal/config/config.go`.
- Add new settings with `/add-config` in Claude Code, or by hand following
  `.claude/rules/go.md` ("Configuration"): field, validation and example
  entry in the same change.

## 5. Daily development

All commands run in the container terminal (fish shell) from the repository
root.

| Task | Command |
| --- | --- |
| Compile and vet | `go build ./...` and `go vet ./...` |
| Run tests (race detector) | `make test` |
| Lint | `make lint` |
| Run the API | `make run` (port 3000, forwarded to the host) |
| Generate Swagger docs | `make swagger` (installs `swag` on first use) |
| Debug | VS Code **Run and Debug** → "API Launcher" (Delve, passes `-config configs/api.yml`) |

Notes:

- `cmd/api/main.go` is a placeholder until you wire it (section 6). The
  debug launcher passes `-config configs/api.yml`; `make run` passes no
  flags, so give the flag a default or update the target when you wire
  `cmd/api`.
- Go tools (`gopls`, `goimports`, `dlv`, `staticcheck`, `golangci-lint`)
  live in `/go/bin`, a persistent volume. Files are formatted on save.
- The template has no `.golangci.yml` yet, so golangci-lint runs with its
  defaults until you add one.

### Where new code goes

The layers and dependency rules are in `AGENTS.md`. A typical feature
touches, in order:

| Step | Location |
| --- | --- |
| Entity, value objects, business rules | `internal/domain/` |
| Repository or external service interface | `internal/port/` |
| Business operation (one file per operation) | `internal/usecase/<context>/` |
| Database or third-party implementation | `internal/adapter/outbound/<tech>/` |
| Request/response structs | `internal/dto/` |
| HTTP handler, presenter and route | `internal/adapter/inbound/http/` |
| Wiring | `internal/app/` (databases → repositories → services → use cases → handlers) |
| Tests | Next to the code (`*_test.go`) |

Before writing infrastructure code (logger, config, pagination, OIDC,
database factory, HTTP client, retry), check whether
[gobox](https://github.com/raykavin/gobox) already provides it
(`.claude/docs/gobox.md`).

### Definition of done

A change is complete when `go build ./...`, `go vet ./...`, `make lint` and
`make test` pass, new behavior has tests, public contracts are preserved,
and the docs are updated. The full list and the changes that need approval
are in `AGENTS.md` ("Working agreement").

## 6. Turn the template into a service

The skeleton has real infrastructure wrappers, but the application is not
wired yet. Run `/bootstrap-project` in Claude Code, or follow
`.claude/skills/bootstrap-project/checklist.md` by hand. It covers:

- decisions to confirm (module path, ID type, schema strategy, workers,
  production database);
- renaming the module (`go mod edit -module ...`) and wiring
  `cmd/api/main.go` (config, logger, database, `internal/app`, HTTP and
  health servers with graceful shutdown);
- configuration, authentication, health checks, lint config, CI and docs;
- known template issues to fix before the first production build
  (section 11).

## 7. Work with Claude Code

### First session

1. Open the Claude Code panel in VS Code, or run `claude` in the terminal,
   and sign in. Sign-in is never automated; credentials persist in the
   `claude_code` volume, so you sign in once per machine, not per rebuild.
2. Accept the folder trust prompt. Until you do, the project's permissions,
   hook and MCP approvals in `.claude/settings.json` are ignored.
3. Optional: create `CLAUDE.local.md` from `CLAUDE.local.example.md`
   (`make init-ai` does it for you) with personal preferences. It is gitignored
   and loads in every session.

Claude reads `CLAUDE.md` and `AGENTS.md` at startup, and the rules in
`.claude/rules/` when it touches matching files. You don't need to repeat
the project's conventions in your prompts.

### Named sessions

Use this optional mode to work with terminals you control. Start from a
trusted repository with a committed HEAD. Open four terminals as the same
user in the same container and run one line in each from the project root.

```sh
make ai-polaris
make ai-sirius
make ai-vega
make ai-rigel
```

Each command starts only its own session. You can omit an unused writer.
For a dedicated code review session, run `make ai-nash` in a fifth terminal.
Otherwise Polaris delegates Nash's review to the existing `code-reviewer`
subagent on demand. Use one review route per revision.

Polaris coordinates with Sonnet and the Opus advisor. Sirius owns the Go
domain, use cases and ports. Vega handles adapters, persistence,
infrastructure and integrations. Each writer gets a fresh
`--worktree` based on local HEAD. Uncommitted changes stay in the main
checkout. Rigel and Nash use that checkout without direct editing or
delegation tools. They retain Bash, so their instructions limit its use
to testing and inspection for Rigel and read-only inspection for Nash.

In Polaris, run `/list-agents` and confirm the local names and working
directories. Then try the following request.

```text
/orchestrate sessions Implement the agreed lookup use case and its database adapter, then check the acceptance criteria and review the diff.
```

Polaris sends the agreed contract, task ID, baseline, owned paths and checks
to each selected writer. The writers leave their changes uncommitted.
Polaris verifies the reports and integrates the changes. Two independent
checks can then run in parallel on the same revision.

- **Rigel (QA)** tests behavior against the acceptance criteria. The report
  includes expected and observed results, failures and skipped checks.
- **Nash (code review)** checks the diff for correctness, architecture,
  security risks, performance and test quality. Findings include severity
  and source locations.

Polaris checks both reports, coordinates fixes and runs `/validate`.
Keep worktrees until integration is verified.
For a new baseline, start new writers after closing the old sessions.
Only publish or merge with explicit approval.

**If a session is missing**, check `claude --version`, project trust and
[local messaging](https://code.claude.com/docs/en/cross-session-messaging).
The CLI needs access to local sockets. If messaging is unavailable, paste
each unsent assignment into its intended terminal and return the JSON
report to Polaris. Relay QA and dedicated code review reports separately.
If delivery is uncertain, check the receiving terminal before resending
or switching to a subagent.

**Custom names** are optional. Set any of `AI_POLARIS_NAME`,
`AI_SIRIUS_NAME`, `AI_VEGA_NAME`, `AI_RIGEL_NAME` and `AI_NASH_NAME` in
`.devcontainer/.env.local` and rebuild, or export the same values in all
terminals before launch. For example, `export AI_POLARIS_NAME=Orion`
renames the lead while the command stays `make ai-polaris`. Use distinct
names with letters, digits, dots, underscores or hyphens. Avoid a leading
hyphen. For individual work, `make ai` has no profile or roster.

### Coordinate a complex change

Start `make ai`. Try `/orchestrate pipeline Trace the request flow and verify the contract`
for dependent stages. Use `/orchestrate workers Implement two independent outbound adapters`
after agreeing on the shared interfaces and tests. The coordinator checks
the current commit, assigns exact files to `go-implementer` and
inspects the worktrees before integration. Uncommitted inputs stay in
the main session. The coordinator runs the combined checks there.

Check each JSON handoff against the actual worktree, including untracked
files. In `/orchestrated-run`, inspect `reason` on rejected reports and
`summaryReason` on rejected synthesis. Keep successful siblings and resolve
the missing evidence before integration. A received report still requires
independent verification.

Use `/orchestrate compare` or `swarm` for independent hypotheses. Request
`mesh` for a direct peer exchange or `hierarchical` for one lead with
specialists. These investigations are read only. Check `/tasks` or
`/workflows` for actual runs. Ruflo remains optional.

Run `make ai-test` for the offline suite and `make ai-test-cli` for the
installed CLI with a local simulated provider. See the
[orchestration guide](.claude/docs/orchestration.md) for structured
inputs, costs and how to handle blocked or incomplete results.

### Start a Sonnet session with an Opus advisor

From the project root inside the container, run `make ai`. It starts
`claude --model sonnet --advisor opus` for this session. Sonnet edits files,
runs checks and can ask Opus for guidance on a difficult decision. `Explore`
uses Haiku for file searches. In an application built from this template,
ask it to locate a Go port, its implementations and its callers and return
file and line references.

To use the same models when starting from VS Code, merge these two keys
into your `.claude/settings.local.json` and open a new Claude session.

```json
{
  "model": "sonnet",
  "advisorModel": "opus"
}
```

Check `/advisor` for the selected advisor and `/tasks` for the model of a
running subagent. The transcript shows `Advising` and the result when an
advisor call occurs. The advisor is experimental and requires a compatible
CLI, provider and model pair. If unavailable, `claude --model opusplan`
uses Opus in plan mode and Sonnet for execution when both are available.
See the [advisor requirements](https://code.claude.com/docs/en/advisor#requirements).

To measure usage, run the same task in two fresh checkouts of the same
commit. Use your usual setup in one and `make ai` in the other. Record
`/usage` before and after each run and compare API cost or subscription
usage alongside validation results and rework. Each advisor call reads the
full conversation, and eligible subagents can also consult it.

### Skills and commands

Type `/` in Claude Code to list them.

| Use | Type |
| --- | --- |
| Implement a feature end to end | `/implement-feature Add GET /api/v1/customers/{id} returning the customer or 404` |
| Fix a bug test-first | `/fix-issue Creating a customer with a duplicate email returns 500 instead of 409` |
| Review pending changes | `/review-changes` (or `/review-changes main..HEAD`, or file paths) |
| Add tests | `/add-tests internal/usecase/customer` |
| Hand-written mock of a port | `/add-mock CustomerRepository` |
| New configuration setting | `/add-config server.max_body_bytes int64 request body limit, default 1 MiB, optional` |
| Dependency audit | `/audit-deps` |
| Run the definition-of-done checks | `/validate` |
| Bootstrap the template | `/bootstrap-project` |
| Build and push the image (on the host) | `/deploy` |

Claude can also start `/orchestrate`, `/implement-feature` and `/validate` on its own when a
request matches them. The others run only when you type them. Details and
the reasoning behind the split are in `CLAUDE.md`. With ECC installed, its
commands show up in the same menu as `/ecc:<name>` (section 9).

### Optional add-ons

Installed when you select them in `make init-ai` (sources, licenses and install
method: README, [Add-ons](README.md#add-ons)). See what you have with
`claude plugin list` and `ls ~/.claude/skills`.

| Add-on | How to use it | Notes for this repository |
| --- | --- | --- |
| `ponytail` | Always on. `/ponytail lite\|full\|ultra\|off` changes the level; `/ponytail-review` reviews the current diff, `/ponytail-audit` the whole repository | Aims for the smallest change that solves the task and prefers what the project already has over the standard library, which matches the "use gobox first" rule. Its band (cost, tokens, agent time above the prompt) shows in the terminal CLI, not in the VS Code panel; `/ponytail band` hides it. Task data stays local in `~/.config/ponytail/band/`; no webhook is configured |
| `grill-me` | `/grill-me` before `/implement-feature`, to settle open decisions | Asks in rounds, with a recommended answer for each question, and looks up in the code what it can answer itself |
| `caveman` | `/caveman` or "caveman mode"; "stop caveman" or "normal mode" to go back | Shortens prose only: code, commands, paths and error messages stay exact. Off until you call it |
| `agent-browser` | Ask Claude to open a page, check a UI or take a screenshot. The CLI is on your PATH too: `agent-browser open example.com`, `agent-browser snapshot -i`, `agent-browser close` | Its skill tells Claude to prefer it over other web tools, so Claude may open a browser where a plain fetch would do; say so if you want otherwise. Chrome is downloaded again on each new container |
| `find-skills` | Ask "is there a skill for X?" | Installing runs `npx skills add`, which asks for your permission. Install globally (`-g`): a project install writes into this repository's `.claude/skills/` and shows up in `git status`. Read a third-party skill before keeping it |

The repository's `AGENTS.md`, `CLAUDE.md` and rules still win when an add-on
suggests something different.

### Renew context with a handoff

Based on [Aysllan Ferreira's handoff guide](https://cta.aysllan.com/plano).
The native `/handoff` skill implements the guide's six-part handoff
without requiring an external plugin or additional installation.

1. When a session grows long, starts repeating mistakes, or needs to
   pause for the day, invoke `/handoff` (or `/handoff foca no <problem>`).
2. Claude checks actual files and Git state, writes `handoff.md` in
   the project root, and shows failed attempts and the next step for
   confirmation.
3. After confirming, run `/clear` yourself or open a new session in
   the same project.
4. Run `/handoff ler` (English alias: `/handoff read`). Claude verifies
   the files against the handoff, reports drift and asks whether to
   proceed before implementing.

The file records objective, current state (tested and untested), files
involved, changes made, failed attempts (FAILED, DISCARDED, DO NOT REPEAT)
and the first next step. Explicitly recording why attempts failed is
essential; do not turn this into a generic conversation summary.

The handoff is local and ignored by Git by default. It never replaces
commits, project rules, tests or required approvals. Do not include
secrets; inspect it before sharing. Earlier compacted history may be
missing, and the skill must disclose that limitation. No fixed context
threshold or automatic clearing is imposed. Use it for long sessions,
not every minor edit; keep normal project validation and reviewer
selection after resuming. Ponytail, Caveman and ECC remain optional.

### A typical feature workflow

1. Describe the feature with `/implement-feature`. For large changes, ask
   for a plan first (plan mode: Shift+Tab in the CLI) and approve it.
2. Answer the questions Claude raises: API contract, schema changes and
   anything listed under "Ask for explicit approval before" in `AGENTS.md`.
3. Run `/review-changes` and ask Claude to fix the findings you agree with.
4. Make sure `/validate` passed, then review the diff and commit yourself.

### Guardrails

| Behavior | Examples |
| --- | --- |
| Runs without asking | `go build/vet/test`, `golangci-lint`, `make test/lint/swagger`, read-only Git |
| Asks first | `git push`, `git reset --hard`, `git clean`, `make build/deploy`, and write options of the commands above: `go env -w/-u`, `gofmt -w`, `go build -o`, `go test` output and profile files, `golangci-lint run --fix`, `git diff/log/show --output` |
| Denied | Reading `.devcontainer/.env.local`, `configs/api.yml`, `.env*` |
| Blocked by the hook | `--no-verify`, deleting `/go/bin`, `/go/pkg`, `~/.claude` or `.git`, printing secret files |

When the hook blocks a command, Claude explains why it needed it. If you
agree, run the command yourself. Personal permission tweaks go in
`.claude/settings.local.json` (gitignored), never in the shared
`settings.json`.

### MCP servers

None is active by default. The fastest useful one is `gopls` (Go code
intelligence, no credentials):

```sh
claude mcp add --scope local gopls -- gopls mcp
```

To share it with the team, or to enable GitHub or Context7, follow README,
[MCP servers](README.md#mcp-servers). Check with `/mcp` inside Claude Code.

### Other agents

Codex, Cursor, Copilot and other agents read `AGENTS.md` at the repository
root. It points to the rules and references under `.claude/` as plain
Markdown files, so those agents can follow the same conventions.

## 8. Manage the optional AI tooling

| Task | How |
| --- | --- |
| Change what is installed | Run `make init-ai` on the host (or edit `AI_INSTALL_CLAUDE`, `AI_INSTALL_ECC` and the `ai:claude-extension` line in `.devcontainer/devcontainer.json`), then rebuild |
| Retry a failed install | `make ai-setup` in the container |
| Update the Claude Code CLI | `claude update` (the VS Code extension updates through VS Code) |
| Check installed plugins | `claude plugin list` |
| Pause ECC / remove ECC | `claude plugin disable ecc@ecc` / `claude plugin uninstall ecc@ecc` |
| Change the add-ons | Run `make init-ai` on the host (or edit `AI_ADDONS` in `.devcontainer/devcontainer.json`), then rebuild or run `make ai-setup` |
| Update a skill add-on | Run its install command again: `npx skills add <repo> --skill <name> --global --agent claude-code --copy` (repositories in README, [Add-ons](README.md#add-ons)) |
| Remove an add-on | `claude plugin uninstall ponytail@ponytail`; for a skill, delete its folder in `~/.claude/skills/`; `sudo npm uninstall -g agent-browser` |
| Configure ECC hooks | `/plugin configure ecc@ecc` inside Claude Code |

Turning a choice off stops future installs; it does not uninstall what is
already in the `claude_code` volume. ECC adds roughly 35k tokens of context
to every session; read README, [AI tooling](README.md#ai-tooling) before
enabling it, and section 9 for how to use it here.

## 9. Use ECC with this template

[ECC](https://github.com/affaan-m/ECC) is a generic, multi-language plugin
(version 2.2.3: 72 agents, 328 skills, 99 commands, plus hooks). Nothing in
the repository has to change to use it: once installed, all of it is
available under the `ecc:` namespace. Only a few pieces matter for a Go
backend, and some of them conflict with this repository's rules.

### Recommended daily workflow

Use Ponytail full mode for ordinary Go work and ECC on demand with minimal
hooks. The installer prints these recommendations without changing user
preferences. Keep project guardrails active.

| Task | Workflow |
| --- | --- |
| Small bug or feature | Existing code, gobox and standard library first; minimal coherent change; native validation |
| Complex or cross-package feature | Plan mode or ECC planning; implementation; targeted review; validation |
| Substantial diff | Native review; Ponytail simplicity review if available; ECC Go specialist only for a concrete gap |
| Repository simplification | Explicit Ponytail audit; agree on scope; implement and validate |

Preserve Go API contracts, architectural boundaries, error semantics,
cancellation, concurrency safety and tests. Do not introduce service layers
into libraries or CLI projects without a requirement. Skip unrelated
language and UI specialists. Use `/context` to inspect usage, `/compact`
at logical milestones and `/clear` between independent tasks after retaining
needed decisions. Compare token usage, diff size, dependencies and
regressions across comparable tasks rather than minimizing lines alone.
No global model or compaction threshold is imposed.

### Communication efficiency with Caveman

Caveman is an optional skill, not an always-on hook. Claude is instructed
to select it automatically for routine development communication when
installed, enabled and callable. You can also invoke `/caveman` manually
and say "stop caveman" to return to normal communication; that preference
must be respected. Keep progress updates, summaries and validation reports
concise, but retain technical details, failures and blockers. Documentation,
source code, commit messages, pull requests and application content retain
their normal quality and style. Expand architectural or security explanations
when needed. If the skill is unavailable, use concise communication directly.

Ponytail targets implementation complexity; Caveman targets conversational
output; ECC provides targeted development assistance. None is a substitute
for project rules or validation.

### Native review agents

The project reviewers are the primary review layer; ECC and Ponytail
supplement concrete gaps, not every review.

| Agent | Model | Automatic trigger |
| --- | --- | --- |
| code-reviewer | Sonnet | Substantial features, non-trivial fixes, contract changes and refactors |
| security-auditor | Opus | Security-sensitive changes, regardless of size |

Explicit review requests also trigger the relevant reviewer. Trivial
low-risk fixes can be inspected directly. Reviewers are read-only,
do not spawn other agents, and report evidence, impact and suggested
fixes using Critical, Blocking, Should fix and Nit; security severity
is retained separately. The parent may run independent reviews in parallel,
deduplicate findings, correct in-scope issues and validate. Reuse review
results only for unchanged inputs. Model choices are per agent, not a
global subagent model override. If delegation is unavailable, report the
limitation and review directly.

### Calling ECC components

| Component | How |
| --- | --- |
| Commands and skills | Type `/ecc:<name>`, e.g. `/ecc:go-review`, `/ecc:plan "Add customer import"` |
| Subagents | Claude may delegate to them based on their description. Ask explicitly with `@agent-ecc:<name>` or "use the ecc:go-reviewer agent" |
| Hooks | Run automatically in every session, alongside the project's hook |

The prefix keeps ECC apart from the repository: `code-reviewer` is the
project's subagent, `ecc:code-reviewer` is ECC's.

### What is useful here

Start with the repository's own tool; use ECC as a complement.

| Need | Repository first | ECC complement |
| --- | --- | --- |
| Plan a large change | Plan mode, then `/implement-feature` | `/ecc:plan "<feature>"`: a written plan from the `planner` agent before any code |
| Review changes | `/review-changes` | `/ecc:go-review`: a second review focused on Go idioms, concurrency and error handling (`go-reviewer` agent) |
| Fix build, vet or lint errors | `/validate` to see the failures | `/ecc:go-build`: minimal fixes by the `go-build-resolver` agent |
| Test patterns | `/add-tests`, `/fix-issue` | `/ecc:golang-testing`: table-driven tests, benchmarks, fuzzing |
| Go idioms | `.claude/rules/go.md` | `/ecc:golang-patterns` |

### Conflicts and which side wins

The repository's `AGENTS.md`, `CLAUDE.md` and `.claude/rules/` win when ECC
says something different; `CLAUDE.md` tells Claude so. Known differences:

- **Coverage.** `/ecc:go-test` and the `tdd-guide` agent aim for 80%+
  coverage. This repository has no coverage gate unless a task asks for one
  (`.claude/rules/testing.md`); treat the number as a suggestion.
- **Proactive agents.** The descriptions of `go-reviewer`, `code-reviewer`,
  `planner` and `tdd-guide` ask Claude to use them proactively. If Claude
  delegates to them where you expected the repository's workflow, name the
  tool you want (`/implement-feature`, `/review-changes`).
- **Architecture.** ECC's patterns are generic and don't know gobox or this
  project's layers. Follow `AGENTS.md` and `.claude/docs/gobox.md`.
- **Rule packs.** Don't copy ECC's `common` rule pack into `~/.claude/rules`
  (README, [AI tooling](README.md#ai-tooling)).

### Context cost

- ECC adds about 35k tokens of always-on context
  (`claude plugin details ecc@ecc`).
- Every skill and command name is listed in every turn. Their descriptions
  share a budget of 1% of the context window, and the least-used
  descriptions are dropped first. With hundreds of ECC entries, Claude rarely
  finds one on its own: call the ones you want by name.
- Pause ECC when you don't need it: `claude plugin disable ecc@ecc` (and
  `enable` later). To turn it off only in this project, on your machine,
  add this to `.claude/settings.local.json`:

  ```json
  { "enabledPlugins": { "ecc@ecc": false } }
  ```

### Hooks and profiles

ECC's hooks need Node.js 18 or later (installed by `make ai-setup`). Choose how
much they do with `/plugin configure ecc@ecc`:

| Option | Effect |
| --- | --- |
| `hook_profile: standard` (default) | Adds GateGuard, which asks Claude for concrete facts before the first edit of each file and before Bash commands, and config protection, which blocks edits to existing linter and formatter configs. Its end-of-turn format and type check covers JS/TS only |
| `hook_profile: minimal` | Keeps a small set of session hooks (session summary and evaluation, cost tracking, hookify rules) |
| `hooks_enabled: false` | Keeps ECC's skills, commands and agents without any hook |

`minimal` is a reasonable start for this repository: the project's own hook
already blocks destructive commands, and most of the `standard` extras
target JS/TS or add questions before edits. Switch to `standard` if you
want GateGuard's checks.

## 10. Extend the AI setup

Keep shared, tool-agnostic guidance in `AGENTS.md` and Claude Code-specific
notes in `CLAUDE.md`. Everything else has a dedicated place:

| To add | Create | Notes |
| --- | --- | --- |
| A mandatory rule for an area | `.claude/rules/<area>.md` | Start with a `paths:` list so it loads only for matching files; add it to the table in `AGENTS.md` |
| Background or patterns | `.claude/docs/<topic>.md` | Never loaded automatically; reference it from a rule or skill |
| A multi-step procedure | `.claude/skills/<name>/SKILL.md` | `name` and `description` frontmatter; add `disable-model-invocation: true` if only people should start it |
| A prompt shortcut | `.claude/commands/<name>.md` | `description`, `argument-hint`, `$ARGUMENTS` in the body; this repository marks commands `disable-model-invocation: true` |
| A specialized reviewer or helper | `.claude/agents/<name>.md` | `name`, `description`, `tools`; read-only agents also set `disallowedTools: Write, Edit` |
| A command that must never run | `.claude/hooks/validate-bash.sh` | Add a pattern and a `block` message; keep the list short |
| How a `domain-lead` may delegate | `.claude/hooks/limit-delegation.cjs` | Keep the allowed list read-only; update `.claude/tests/test-limit-delegation.cjs` |
| A shared permission | `.claude/settings.json` | `allow`, `ask` or `deny` rules |

Use the existing files as models, avoid names that clash with built-in
commands (`/review`, `/init`, `/security-review`, ...) and list new skills
and commands in `CLAUDE.md`.

## 11. Build and publish the production image

Docker is not available inside the dev container: run these on the host.

```sh
make build PROJECT_NAME=my-service VERSION=1.2.0   # image my-service-api:1.2.0
make deploy PROJECT_NAME=my-service VERSION=1.2.0  # docker push my-service-api:1.2.0
```

- `make deploy` pushes the image name as built, which targets Docker Hub.
  For another registry, `docker tag` the image with the registry prefix and
  push that name (`.claude/skills/deploy/deploy-config.md`).
- The container runs `/usr/local/bin/<name> -config /<name>/config.yml`.
  Mount the real config file there; it is never baked into the image.
- Known template issues to fix first (both listed in the bootstrap
  checklist): `.dockerignore` excludes `scripts/` while the Dockerfile copies
  `scripts/sh/healthcheck.sh`, so the build fails; and the healthcheck uses
  port 3001 while `configs/api.example.yml` uses 8081.
- In Claude Code, `/deploy` runs the pre-flight checks and asks before
  building or pushing.

## 12. Persistent data and resets

Three named volumes survive rebuilds:

| Volume | Mounted at | Holds |
| --- | --- | --- |
| `go_bin` | `/go/bin` | Go tools (`make setup-go` keeps them across rebuilds; update one with `GOTOOLCHAIN=auto go install <package>@latest`) |
| `go_pkg` | `/go/pkg` | Module and build cache, downloaded toolchains |
| `claude_code` | `/home/vscode/.claude` | Claude Code credentials, settings, history, plugins |

- Sign out of Claude Code: `/logout` inside Claude Code.
- Full reset: close VS Code, find the project's volumes with
  `docker volume ls` (their names start with the Compose project name) and
  remove them with `docker volume rm`. You will need to sign in to Claude
  Code again, and Go tools and modules will be downloaded again.
- Free disk space used by old image layers: `docker builder prune` on the
  host.

## 13. Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| Container doesn't start; Compose says `.env.local` is not found | Create it: `cp .devcontainer/.env.example .devcontainer/.env.local` |
| Changed `.env.local` but nothing changed | Run **Dev Containers: Rebuild Container**; env files are read when the container is created |
| Port 3000 already allocated | Another container from this template is running. Stop it or change the published port in `docker-compose.yml` |
| Build log shows "AI tooling setup incomplete" | Usually network or proxy. Fix it and run `make ai-setup`; the rest of the container works |
| `make ai-setup` fails while installing Node.js | `.devcontainer/setup/node.sh` downloads Node.js from nodejs.org (the orchestration checks, ECC and add-ons need it; add-ons need 22.20 or later). Allow access to nodejs.org through your proxy and retry |
| agent-browser can't start Chrome | Run `agent-browser install --with-deps` again; it reinstalls the browser and its system libraries |
| `claude: command not found` | Claude Code wasn't selected or its install failed: `make ai-setup`, then open a new terminal |
| Claude ignores project permissions, hook or MCP approvals | The folder isn't trusted yet: accept the trust prompt in a new session |
| `claude mcp list` warns `Missing environment variables` | Set the variable in `.devcontainer/.env.local` and rebuild |
| ECC's `chrome-devtools` MCP server shows as failed | Expected: it needs Chrome and `npx`, which this container doesn't have. Harmless |
| A Bash command was blocked by `validate-bash.sh` | Intended guardrail (section 7). Run the command yourself if you really need it |
| `go mod tidy` or `go get` can't reach private modules | Check the private proxy variables (section 4), then rebuild |
| `make build` fails on `healthcheck.sh` | Known template issue (section 11) |
| Container creation stops with an error from `make setup` | A required step failed (Git, Go module or tools, shell). Fix the cause and run `make setup`, or only the failed step, in the container terminal |
| `make setup-...` says it runs inside the dev container | Setup targets change global Git and system settings, so they refuse to run on the host. Use `make init` there |
| Private modules fail after the container restarted | nginx stopped with the container: run `make setup-proxy` |
