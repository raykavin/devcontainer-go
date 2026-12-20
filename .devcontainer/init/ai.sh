#!/bin/sh
# Optional AI tooling: Claude Code, ECC and the Claude Code add-ons. Nothing is
# installed here; make ai-setup installs the selection inside the container.
#
# Writes:
#   .devcontainer/devcontainer.json   AI_INSTALL_CLAUDE, AI_INSTALL_ECC,
#                                     AI_ADDONS and the Claude Code extension
#                                     line ("ai:claude-extension")
#   CLAUDE.local.md                   copied from CLAUDE.local.example.md when
#                                     Claude Code or ECC is enabled (if missing)
#
# Usage: make init-ai
. "$(dirname "$0")/lib.sh"

ADDONS_KNOWN="ponytail grill-me caveman agent-browser find-skills"

ask_addons() {
  # ask_addons "Question" "default" -> prints known add-ons in canonical
  # order (empty for none); repeats until every name is known
  while true; do
    v=$(ask "$1" "$2") || exit 1
    case "$v" in
      all) echo "$ADDONS_KNOWN"; return ;;
      none) echo ""; return ;;
    esac
    bad=""
    for name in $v; do
      case " $ADDONS_KNOWN " in *" $name "*) ;; *) bad="$bad $name" ;; esac
    done
    if [ -z "$bad" ]; then
      picked=""
      for name in $ADDONS_KNOWN; do
        case " $v " in *" $name "*) picked="$picked $name" ;; esac
      done
      echo "${picked# }"
      return
    fi
    echo "  Unknown add-on(s):$bad (choose from: $ADDONS_KNOWN, 'all' or 'none')" >&2
  done
}

CLAUDE_EXT_ON='^[[:space:]]*"anthropic\.claude-code",'

set_claude_extension() {
  # Comments/uncomments the "anthropic.claude-code" line marked
  # "ai:claude-extension" in customizations.vscode.extensions
  if [ "$1" = "true" ]; then
    sed_inplace "$DEVCONTAINER_JSON" -e 's|^\([[:space:]]*\)//[[:space:]]*\("anthropic\.claude-code",\)|\1\2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" && return 0
  else
    sed_inplace "$DEVCONTAINER_JSON" -e 's|^\([[:space:]]*\)\("anthropic\.claude-code",\)|\1// \2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" || return 0
  fi
  warn "Could not find the 'ai:claude-extension' line in $DEVCONTAINER_JSON."
  echo "      Edit customizations.vscode.extensions by hand (\"anthropic.claude-code\")." >&2
}

section "AI tooling"
echo "AI tooling (installed inside the dev container; nothing is installed on this host)"
echo "  Claude Code: official VS Code extension + CLI. You sign in yourself."
echo "  ECC (https://github.com/affaan-m/ECC): Claude Code plugin with extra skills,"
echo "    agents and hooks. Needs the Claude Code CLI (installed automatically)."
echo "    Adds ~35k tokens of skill descriptions to every session (ECC 2.2.3)."
AI_CLAUDE=$(ask_yes_no "Install the Claude Code extension for VS Code?" "$(to_yn "$(json_get AI_INSTALL_CLAUDE)")")
AI_ECC=$(ask_yes_no    "Install ECC?"                                   "$(to_yn "$(json_get AI_INSTALL_ECC)")")

if [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; then
  if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
    CUR_ADDONS="$(json_get AI_ADDONS)"
    [ -n "$CUR_ADDONS" ] || CUR_ADDONS="none"
  else
    CUR_ADDONS="$ADDONS_KNOWN"
  fi
  echo ""
  echo "Claude Code add-ons (also installed inside the dev container):"
  echo "  ponytail       plugin, active in every session: smallest-solution mode, /ponytail-review"
  echo "  grill-me       skill: /grill-me, Claude interviews you to stress-test a plan"
  echo "  caveman        skill: /caveman, terse replies until you say 'stop caveman'"
  echo "  agent-browser  browser automation CLI + skill; downloads Chrome for Testing"
  echo "  find-skills    skill: finds and installs more skills from skills.sh"
  AI_ADDONS=$(ask_addons "Add-ons (names separated by spaces, 'all' or 'none')" "$CUR_ADDONS")
else
  AI_ADDONS=""
fi

log "Updating $DEVCONTAINER_JSON"
json_set AI_INSTALL_CLAUDE "$AI_CLAUDE"
json_set AI_INSTALL_ECC    "$AI_ECC"
if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
  json_set AI_ADDONS       "$AI_ADDONS"
elif [ -n "$AI_ADDONS" ]; then
  warn "No \"AI_ADDONS\" entry in $DEVCONTAINER_JSON; add it to containerEnv by hand:"
  echo "      \"AI_ADDONS\": \"$AI_ADDONS\"" >&2
fi
set_claude_extension "$AI_CLAUDE"

# Personal Claude instructions
if { [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; } \
  && [ ! -e "$CLAUDE_LOCAL" ] && [ -f "$CLAUDE_LOCAL_EXAMPLE" ]; then
  cp "$CLAUDE_LOCAL_EXAMPLE" "$CLAUDE_LOCAL"
  log "Created $CLAUDE_LOCAL from $CLAUDE_LOCAL_EXAMPLE (gitignored)"
fi
