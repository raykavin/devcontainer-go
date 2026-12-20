<!--
Template for CLAUDE.local.md: personal Claude Code instructions for this
project. CLAUDE.local.md is gitignored; this example is versioned.

  cp CLAUDE.local.example.md CLAUDE.local.md

make init-ai creates the copy for you when you enable Claude Code or ECC.

Claude Code loads CLAUDE.local.md with CLAUDE.md in every session. Block-level
HTML comments like this one are stripped before loading, so the commented
examples below cost no context until you uncomment them. Keep the file short.

Never write passwords, tokens or other credentials here. Point to where they
live instead (e.g. "the OIDC client secret is in configs/api.yml").
-->

# Personal preferences

<!-- Examples:
- Reply in Brazilian Portuguese; keep code, comments, commits and docs in English.
- Show the plan and wait for my confirmation before editing more than 3 files.
- Never commit or push; I review and commit myself.
- Prefer table-driven tests with stdlib `testing`.
-->

# Local environment

<!-- Examples:
- API: http://localhost:3000 · health server: http://localhost:8081/healthz
- Local config: configs/api.yml (copied from configs/api.example.yml).
- Dev database: SQLite file myapp.db at the repository root.
- Test identity provider: https://auth.dev.example.com/realms/example
- Private modules are served by the Go proxy configured in .devcontainer/.env.local.
-->

# Current focus

<!-- Examples:
- Working on <ticket> in branch feat/<name>; main packages: internal/usecase/<context>/.
- Known flaky test: <TestName>; ignore it unless the task is about it.
-->
