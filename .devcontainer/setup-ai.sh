#!/bin/sh
# ============================================================================
# Optional AI tooling for the dev container (runs inside the container).
#
# Called by post-create.sh. Safe to re-run at any time:
#   make ai-setup      (or)      sh .devcontainer/setup-ai.sh
#
# Driven by containerEnv in .devcontainer/devcontainer.json (set by init.sh):
#   AI_INSTALL_CLAUDE=true  Claude Code CLI. The VS Code extension is listed
#                           in devcontainer.json and installed by VS Code; it
#                           bundles its own binary for the chat panel, the CLI
#                           adds `claude` to the integrated terminal.
#   AI_INSTALL_ECC=true     ECC plugin (https://github.com/affaan-m/ECC) via
#                           the official Claude Code plugin marketplace.
#                           Requires the Claude Code CLI, Git and Node.js >= 18.
#
# Guarantees:
#   - Idempotent: each step checks the current state and skips what exists.
#   - User scope only: the CLI lives in ~/.local, plugins in ~/.claude (the
#     claude_code volume, so they survive rebuilds). Project files (.claude/,
#     CLAUDE.md, AGENTS.md, .mcp.json) are never modified.
#   - Never logs in and never stores credentials.
# ============================================================================

log()  { echo "> $*"; }
info() { echo "  $*"; }
warn() { echo "  [!] $*" >&2; }

is_true() {
  case "$1" in true | TRUE | True | 1 | yes | y) return 0 ;; *) return 1 ;; esac
}

CLAUDE_INSTALL_URL="https://claude.ai/install.sh"
CLAUDE_BIN="$HOME/.local/bin/claude"
ECC_MARKETPLACE="affaan-m/ECC"
ECC_PLUGIN="ecc@ecc"
NODE_MIN_MAJOR=18

WANT_CLAUDE=false
WANT_ECC=false
is_true "$AI_INSTALL_CLAUDE" && WANT_CLAUDE=true
is_true "$AI_INSTALL_ECC" && WANT_ECC=true

if [ "$WANT_CLAUDE" = false ] && [ "$WANT_ECC" = false ]; then
  log "AI tooling disabled (AI_INSTALL_CLAUDE / AI_INSTALL_ECC are not true), skipping"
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

node_major() {
  node -p 'process.versions.node.split(".")[0]' 2>/dev/null
}

ensure_node() {
  major="$(node_major)"
  if [ -n "$major" ] && [ "$major" -ge "$NODE_MIN_MAJOR" ]; then
    info "Node.js $(node --version) found"
    return 0
  fi
  log "Installing Node.js from Debian packages (ECC hooks run with node >= $NODE_MIN_MAJOR)"
  if ! { sudo apt-get update -qq && sudo apt-get install -y -qq --no-install-recommends nodejs > /dev/null; }; then
    warn "apt-get could not install nodejs."
    return 1
  fi
  major="$(node_major)"
  if [ -z "$major" ] || [ "$major" -lt "$NODE_MIN_MAJOR" ]; then
    warn "Node.js >= $NODE_MIN_MAJOR is required, found: $(node --version 2>/dev/null || echo none)."
    return 1
  fi
  info "Node.js $(node --version) installed"
}

install_ecc() {
  cli="$(claude_path)"
  if [ -z "$cli" ]; then
    warn "ECC needs the Claude Code CLI, which is not installed."
    return 1
  fi
  if ! command -v git > /dev/null 2>&1; then
    warn "ECC needs git, which is not installed."
    return 1
  fi

  if "$cli" plugin list --json 2>/dev/null | grep -Eq "\"id\": *\"$ECC_PLUGIN\""; then
    info "ECC already installed ($ECC_PLUGIN), skipping"
    info "Update it with: claude plugin marketplace update ecc && claude plugin update $ECC_PLUGIN"
    return 0
  fi

  log "Installing ECC plugin ($ECC_PLUGIN from $ECC_MARKETPLACE, user scope)"
  # Both commands are no-ops when the marketplace/plugin already exist
  "$cli" plugin marketplace add "$ECC_MARKETPLACE" --scope user || {
    warn "Could not add the ECC marketplace ($ECC_MARKETPLACE)."
    return 1
  }
  "$cli" plugin install "$ECC_PLUGIN" --scope user || {
    warn "Could not install $ECC_PLUGIN."
    return 1
  }
}

failed=0

if [ "$WANT_CLAUDE" = true ] || [ "$WANT_ECC" = true ]; then
  [ "$WANT_CLAUDE" = false ] && info "Claude Code CLI is required by ECC; installing it"
  install_claude_cli || failed=1
fi

if [ "$WANT_ECC" = true ]; then
  if [ "$failed" -eq 0 ]; then
    { ensure_node && install_ecc; } || failed=1
  else
    warn "Skipping ECC because the Claude Code CLI is not available."
  fi
fi

echo ""
if [ "$failed" -ne 0 ]; then
  warn "AI tooling setup did not complete. The rest of the dev container is unaffected."
  warn "Fix the issue above (usually network/proxy access) and retry inside the container:"
  warn "    make ai-setup"
  warn "To disable it instead, re-run ./init.sh on the host (or set AI_INSTALL_* to \"false\""
  warn "in .devcontainer/devcontainer.json) and rebuild the container."
  exit 1
fi

log "AI tooling ready"
info "Sign in once: run 'claude' in the terminal or open the Claude Code panel in VS Code."
info "Credentials and settings persist in the claude_code volume (~/.claude)."
if [ "$WANT_ECC" = true ]; then
  info "ECC options (hooks, hook profile): /plugin configure $ECC_PLUGIN inside Claude Code."
fi
