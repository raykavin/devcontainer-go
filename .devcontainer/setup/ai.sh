#!/bin/sh
# ============================================================================
# Optional AI tooling for the dev container (runs inside the container).
#
# Run by `make setup` when the container is created. Safe to re-run at any time:
#   make ai-setup      (or)      sh .devcontainer/setup/ai.sh
#
# Driven by containerEnv in .devcontainer/devcontainer.json (set by make init-ai):
#   AI_INSTALL_CLAUDE=true  Claude Code CLI. The VS Code extension is listed
#                           in devcontainer.json and installed by VS Code; it
#                           bundles its own binary for the chat panel, the CLI
#                           adds `claude` to the integrated terminal.
#   AI_INSTALL_ECC=true     ECC plugin (https://github.com/affaan-m/ECC) via
#                           the official Claude Code plugin marketplace.
#   AI_ADDONS="..."         Space-separated Claude Code add-ons:
#     ponytail       plugin  https://github.com/DietrichGebert/ponytail
#     grill-me       skills  https://github.com/mattpocock/skills (grill-me + grilling)
#     caveman        skill   https://github.com/JuliusBrussee/caveman (skill only)
#     agent-browser  CLI + skill  https://github.com/vercel-labs/agent-browser
#     find-skills    skill   https://github.com/vercel-labs/skills
#
# Requirements are installed when missing: the Claude Code CLI (for ECC and
# the add-ons), Git, and Node.js >= 22.20 (ECC/ponytail hooks, the `skills`
# installer, agent-browser, the orchestration checks `make ai-test` and
# `make ai-test-cli`), taken from the official Node.js LTS builds by node.sh.
#
# Guarantees:
#   - Idempotent: each step checks the current state and skips what exists.
#   - User scope only: plugins and skills go to ~/.claude (the claude_code
#     volume, so they survive rebuilds). Node.js, the CLIs and Chrome live in
#     the container and are reinstalled on a new container. Project files
#     (.claude/, CLAUDE.md, AGENTS.md, .mcp.json) are never modified.
#   - Never logs in and never stores credentials. The `skills` installer runs
#     with its telemetry disabled.
# ============================================================================

log()  { echo "> $*"; }
info() { echo "  $*"; }
warn() { echo "  [!] $*" >&2; }

is_true() {
  case "$1" in true | TRUE | True | 1 | yes | y) return 0 ;; *) return 1 ;; esac
}

CLAUDE_INSTALL_URL="https://claude.ai/install.sh"
CLAUDE_BIN="$HOME/.local/bin/claude"
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
ECC_MARKETPLACE="affaan-m/ECC"
ECC_PLUGIN="ecc@ecc"
PONYTAIL_MARKETPLACE="DietrichGebert/ponytail"
PONYTAIL_PLUGIN="ponytail@ponytail"
ADDONS_KNOWN="ponytail grill-me caveman agent-browser find-skills"
SETUP_DIR="$(dirname "$0")"

WANT_CLAUDE=false
WANT_ECC=false
is_true "$AI_INSTALL_CLAUDE" && WANT_CLAUDE=true
is_true "$AI_INSTALL_ECC" && WANT_ECC=true

# Known add-ons, in a fixed order; unknown names are reported and ignored
ADDONS=""
for name in $AI_ADDONS; do
  case " $ADDONS_KNOWN " in
    *" $name "*) ;;
    *) warn "Unknown add-on '$name' in AI_ADDONS (known: $ADDONS_KNOWN), ignoring"; continue ;;
  esac
done
for name in $ADDONS_KNOWN; do
  case " $AI_ADDONS " in *" $name "*) ADDONS="$ADDONS $name" ;; esac
done
ADDONS="${ADDONS# }"

has_addon() {
  case " $ADDONS " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

if [ "$WANT_CLAUDE" = false ] && [ "$WANT_ECC" = false ] && [ -z "$ADDONS" ]; then
  log "AI tooling disabled (AI_INSTALL_CLAUDE / AI_INSTALL_ECC are not true, AI_ADDONS is empty), skipping"
  exit 0
fi

# Prints the path of an installed Claude Code CLI, if any
claude_path() {
  if [ -x "$CLAUDE_BIN" ]; then
    echo "$CLAUDE_BIN"
  else
    command -v claude 2>/dev/null
  fi
}

install_claude_cli() {
  cli="$(claude_path)"
  if [ -n "$cli" ]; then
    info "Claude Code CLI already installed: $("$cli" --version 2>/dev/null)"
  else
    log "Installing Claude Code CLI (official native installer)"
    installer="$(mktemp)"
    # Download first so a network error is not hidden by the pipe into bash
    if ! curl -fsSL "$CLAUDE_INSTALL_URL" -o "$installer"; then
      rm -f "$installer"
      warn "Could not download $CLAUDE_INSTALL_URL (network or proxy issue)."
      return 1
    fi
    bash "$installer"
    status=$?
    rm -f "$installer"
    if [ "$status" -ne 0 ] || [ ! -x "$CLAUDE_BIN" ]; then
      warn "Claude Code installer failed (exit $status)."
      return 1
    fi
    info "Installed: $("$CLAUDE_BIN" --version 2>/dev/null)"
  fi

  # ~/.local/bin is not on PATH for every shell (fish, sh, VS Code tasks):
  # expose the CLI through /usr/local/bin. Recreated on each rebuild.
  if [ -x "$CLAUDE_BIN" ] && [ "$(readlink /usr/local/bin/claude 2>/dev/null)" != "$CLAUDE_BIN" ]; then
    sudo ln -sf "$CLAUDE_BIN" /usr/local/bin/claude || warn "Could not link /usr/local/bin/claude; use $CLAUDE_BIN"
  fi
}

# Installs a Claude Code plugin at user scope from a GitHub marketplace
# install_plugin LABEL MARKETPLACE_REPO PLUGIN_ID
install_plugin() {
  cli="$(claude_path)"
  if [ -z "$cli" ]; then
    warn "$1 needs the Claude Code CLI, which is not installed."
    return 1
  fi
  if ! command -v git > /dev/null 2>&1; then
    warn "$1 needs git, which is not installed."
    return 1
  fi

  if "$cli" plugin list --json 2>/dev/null | grep -Eq "\"id\": *\"$3\""; then
    info "$1 already installed ($3), skipping"
    info "Update it with: claude plugin marketplace update ${3#*@} && claude plugin update $3"
    return 0
  fi

  log "Installing $1 plugin ($3 from $2, user scope)"
  # Both commands are no-ops when the marketplace/plugin already exist
  "$cli" plugin marketplace add "$2" --scope user || {
    warn "Could not add the $1 marketplace ($2)."
    return 1
  }
  "$cli" plugin install "$3" --scope user || {
    warn "Could not install $3."
    return 1
  }
}

# Copies skills into ~/.claude/skills with the official `skills` installer
# (https://github.com/vercel-labs/skills). --copy keeps real files in the
# claude_code volume instead of symlinks into a directory lost on rebuild.
# install_skills LABEL SOURCE_REPO SKILL...
install_skills() {
  label="$1"
  source="$2"
  shift 2
  missing=""
  for skill in "$@"; do
    [ -f "$CLAUDE_HOME/skills/$skill/SKILL.md" ] || missing="$missing $skill"
  done
  if [ -z "$missing" ]; then
    info "$label already installed ($CLAUDE_HOME/skills), skipping"
    return 0
  fi

  log "Installing $label from $source:$missing"
  set --
  for skill in $missing; do set -- "$@" --skill "$skill"; done
  if ! DISABLE_TELEMETRY=1 npx -y skills@latest add "$source" "$@" \
    --global --agent claude-code --copy --yes; then
    warn "Could not install $label from $source."
    return 1
  fi
  for skill in $missing; do
    if [ ! -f "$CLAUDE_HOME/skills/$skill/SKILL.md" ]; then
      warn "$label: skill '$skill' was not installed into $CLAUDE_HOME/skills."
      return 1
    fi
  done
}

install_agent_browser() {
  if command -v agent-browser > /dev/null 2>&1; then
    info "agent-browser CLI already installed: $(agent-browser --version 2>/dev/null)"
  else
    log "Installing the agent-browser CLI (npm, global)"
    if ! sudo env "PATH=$PATH" npm install -g --no-fund --no-audit agent-browser; then
      warn "npm could not install agent-browser."
      return 1
    fi
  fi

  if ls -d "$HOME"/.agent-browser/browsers/chrome-* > /dev/null 2>&1; then
    info "Chrome for Testing already installed (~/.agent-browser/browsers), skipping"
  else
    log "Installing Chrome for Testing and its system libraries (agent-browser install --with-deps)"
    if ! agent-browser install --with-deps; then
      warn "agent-browser could not install Chrome or its system libraries."
      return 1
    fi
  fi

  install_skills "agent-browser skill" "vercel-labs/agent-browser" agent-browser
}

install_addon() {
  case "$1" in
    ponytail) install_plugin "ponytail" "$PONYTAIL_MARKETPLACE" "$PONYTAIL_PLUGIN" ;;
    grill-me) install_skills "grill-me" "mattpocock/skills" grill-me grilling ;;
    caveman) install_skills "caveman" "JuliusBrussee/caveman" caveman ;;
    agent-browser) install_agent_browser ;;
    find-skills) install_skills "find-skills" "vercel-labs/skills" find-skills ;;
  esac
}

failed=""

cli_ok=true
if [ "$WANT_CLAUDE" = true ] || [ "$WANT_ECC" = true ] || [ -n "$ADDONS" ]; then
  [ "$WANT_CLAUDE" = false ] && info "Claude Code CLI is required by ECC and the add-ons; installing it"
  install_claude_cli || { cli_ok=false; failed="$failed claude-cli"; }
fi

# The Go image ships no Node.js. The orchestration checks need it as soon as
# Claude Code is selected, even without ECC or add-ons.
node_ready=true
if [ "$WANT_CLAUDE" = true ] || [ "$WANT_ECC" = true ] || [ -n "$ADDONS" ]; then
  sh "$SETUP_DIR/node.sh" || { node_ready=false; failed="$failed node"; }
fi

if [ "$WANT_ECC" = true ]; then
  if [ "$cli_ok" = true ] && [ "$node_ready" = true ]; then
    install_plugin "ECC" "$ECC_MARKETPLACE" "$ECC_PLUGIN" || failed="$failed ecc"
  else
    warn "Skipping ECC: it needs the Claude Code CLI and Node.js."
    failed="$failed ecc"
  fi
fi

for addon in $ADDONS; do
  if [ "$node_ready" = false ] || { [ "$addon" = ponytail ] && [ "$cli_ok" = false ]; }; then
    warn "Skipping $addon: its requirements (Claude Code CLI / Node.js) are missing."
    failed="$failed $addon"
    continue
  fi
  install_addon "$addon" || failed="$failed $addon"
done

echo ""
if [ -n "$failed" ]; then
  warn "AI tooling setup did not complete (failed:$failed). The rest of the dev container is unaffected."
  warn "Fix the issue above (usually network/proxy access) and retry inside the container:"
  warn "    make ai-setup"
  warn "To disable a component instead, run make init-ai on the host (or edit AI_INSTALL_* /"
  warn "AI_ADDONS in .devcontainer/devcontainer.json) and rebuild the container."
  exit 1
fi

log "AI tooling ready"
info "Sign in once: run 'claude' in the terminal or open the Claude Code panel in VS Code."
info "Credentials and settings persist in the claude_code volume (~/.claude)."
if [ "$WANT_ECC" = true ]; then
  info "ECC options: /plugin configure $ECC_PLUGIN inside Claude Code (minimal hook profile recommended; preserves your choice)."
fi
if [ -n "$ADDONS" ]; then
  info "Add-ons:$(for a in $ADDONS; do printf ' %s' "$a"; done)"
  has_addon ponytail && info "  ponytail: '/ponytail full' is recommended for daily work; '/ponytail off' disables the mode, /ponytail-help lists its commands."
  has_addon grill-me && info "  /grill-me starts an interview about your plan."
  has_addon caveman && info "  /caveman for concise development communication; 'stop caveman' disables it. Project instructions recommend automatic selection when callable."
  has_addon find-skills && info "  Ask Claude to find a skill for a task (find-skills)."
  has_addon agent-browser && info "  agent-browser drives a headless Chrome; Claude uses it for web pages and UI checks."
fi
exit 0
