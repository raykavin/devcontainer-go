#!/bin/sh
# ============================================================================
# Interactive devcontainer configurator (runs on the host)
#
# Run this BEFORE opening the folder in VS Code. It asks a few questions and
# writes the answers to:
#   .devcontainer/.env.local          personal values (gitignored), created
#                                     from .devcontainer/.env.example
#   .devcontainer/devcontainer.json   container name, AI tooling flags, add-ons and the
#                                     Claude Code VS Code extension
#   .devcontainer/docker-compose.yml  container name, Go version, timezone
#
# Nothing is installed on the host: the AI tooling you select is installed
# inside the container by .devcontainer/setup-ai.sh. Safe to re-run at any
# time; current values are offered as defaults.
#
# Usage:  ./init.sh
# ============================================================================
set -e

DEVCONTAINER_JSON=".devcontainer/devcontainer.json"
COMPOSE_FILE=".devcontainer/docker-compose.yml"
ENV_EXAMPLE=".devcontainer/.env.example"
ENV_FILE=".devcontainer/.env.local"
CLAUDE_LOCAL_EXAMPLE="CLAUDE.local.example.md"
CLAUDE_LOCAL="CLAUDE.local.md"

[ -f "$DEVCONTAINER_JSON" ] || { echo "Run this script from the repository root."; exit 1; }

# --- helpers ----------------------------------------------------------------
ask() {
  # ask "Question" "default"
  printf "%s [%s]: " "$1" "$2" >&2
  if ! read -r answer; then
    echo "" >&2
    echo "No input received; aborting without further changes." >&2
    exit 1
  fi
  [ -z "$answer" ] && answer="$2"
  echo "$answer"
}

ask_choice() {
  # ask_choice "Question" "opt1 opt2 ..." "default"
  while true; do
    v=$(ask "$1 ($(echo "$2" | tr ' ' '/'))" "$3") || exit 1
    for opt in $2; do
      [ "$v" = "$opt" ] && echo "$v" && return
    done
    echo "  Invalid option: $v" >&2
  done
}

ask_match() {
  # ask_match "Question" "default" "ERE" "hint" -> repeats until the answer matches
  while true; do
    v=$(ask "$1" "$2") || exit 1
    if printf '%s' "$v" | grep -Eq "$3"; then
      echo "$v"
      return
    fi
    echo "  Invalid value: $v ($4)" >&2
  done
}

ask_yes_no() {
  # ask_yes_no "Question" "y|n" -> prints "true" or "false"
  v=$(ask_choice "$1" "y n" "$2") || exit 1
  if [ "$v" = "y" ]; then echo true; else echo false; fi
}

to_yn() { if [ "$1" = "true" ]; then echo y; else echo n; fi; }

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
to_yes_no() { if [ "$1" = "true" ]; then echo yes; else echo no; fi; }

sed_inplace() {
  # sed_inplace FILE EXPRESSION (portable across GNU and BSD sed)
  _tmp="$(mktemp)"
  sed "$2" "$1" > "$_tmp" && cat "$_tmp" > "$1"
  rm -f "$_tmp"
}

# --- devcontainer.json --------------------------------------------------------
cur() { grep -o "\"$1\": \"[^\"]*\"" "$DEVCONTAINER_JSON" | head -1 | sed 's/.*: "\(.*\)"/\1/'; }

json_set() {
  # json_set KEY VALUE -> rewrites "KEY": "..." inside devcontainer.json
  sed_inplace "$DEVCONTAINER_JSON" "s|\"$1\": \"[^\"]*\"|\"$1\": \"$2\"|"
}

CLAUDE_EXT_ON='^[[:space:]]*"anthropic\.claude-code",'
CLAUDE_EXT_OFF='^[[:space:]]*//[[:space:]]*"anthropic\.claude-code",'

set_claude_extension() {
  # Comments/uncomments the "anthropic.claude-code" line marked
  # "ai:claude-extension" in customizations.vscode.extensions
  if [ "$1" = "true" ]; then
    sed_inplace "$DEVCONTAINER_JSON" 's|^\([[:space:]]*\)//[[:space:]]*\("anthropic\.claude-code",\)|\1\2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" && return 0
  else
    sed_inplace "$DEVCONTAINER_JSON" 's|^\([[:space:]]*\)\("anthropic\.claude-code",\)|\1// \2|'
    grep -Eq "$CLAUDE_EXT_ON" "$DEVCONTAINER_JSON" || return 0
  fi
  echo "  [!] Could not find the 'ai:claude-extension' line in $DEVCONTAINER_JSON." >&2
  echo "      Edit customizations.vscode.extensions by hand (\"anthropic.claude-code\")." >&2
}

# --- .env.local ---------------------------------------------------------------
env_get() {
  # env_get KEY -> value from .env.local, without surrounding quotes
  line="$(grep -E "^$1=" "$ENV_FILE" 2>/dev/null | tail -n 1)" || true
  value="${line#*=}"
  case "$value" in
    \"*\") value="${value#\"}"; value="${value%\"}" ;;
    \'*\') value="${value#\'}"; value="${value%\'}" ;;
  esac
  printf '%s' "$value"
}

env_quote() {
  # Prints the value in a form docker compose reads literally
  case "$1" in
    *\$* | *" #"* | \#* | " "* | *" " | \"* | \'*)
      case "$1" in *\'*) return 1 ;; esac
      printf "'%s'" "$1"
      ;;
    *) printf '%s' "$1" ;;
  esac
}

env_set() {
  # env_set KEY VALUE -> replaces KEY in .env.local, or appends it
  if ! formatted="$(env_quote "$2")"; then
    echo "  [!] $1 mixes a single quote with \$ or #; set it by hand in $ENV_FILE" >&2
    return 0
  fi
  _tmp="$(mktemp)"
  found=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "$1="*) printf '%s=%s\n' "$1" "$formatted"; found=1 ;;
      *) printf '%s\n' "$line" ;;
    esac
  done < "$ENV_FILE" > "$_tmp"
  [ "$found" -eq 1 ] || printf '%s=%s\n' "$1" "$formatted" >> "$_tmp"
  cat "$_tmp" > "$ENV_FILE"
  rm -f "$_tmp"
}

# --- questions -----------------------------------------------------------------
echo "=== Go devcontainer setup ==="
echo ""

if [ ! -f "$ENV_FILE" ]; then
  cp "$ENV_EXAMPLE" "$ENV_FILE"
  echo "> Created $ENV_FILE from $ENV_EXAMPLE (gitignored)"
  echo ""
fi

CUR_TZ="$(env_get TZ)"
[ -n "$CUR_TZ" ] || CUR_TZ="$(grep -o 'TZ: "[^"]*"' "$COMPOSE_FILE" | sed 's/.*"\(.*\)"/\1/')"

PROJECT_NAME=$(ask_match "Project name" "$(env_get PROJECT_NAME)" \
  '^[A-Za-z0-9][A-Za-z0-9_.-]*$' "letters, digits, '.', '_' or '-'")
GO_VERSION=$(ask_choice "Go version" "1.26 1.25" \
  "$(grep -o 'GO_VERSION: "[^"]*"' "$COMPOSE_FILE" | sed 's/.*"\(.*\)"/\1/')")
TIMEZONE=$(ask_match "Timezone" "$CUR_TZ" '^[A-Za-z0-9_+/-]+$' "e.g. America/Sao_Paulo")
echo ""
GIT_USERNAME=$(ask "Git user.name"                   "$(env_get GIT_CONFIG_DEV_USERNAME)")
GIT_EMAIL=$(ask    "Git user.email"                  "$(env_get GIT_CONFIG_DEV_EMAIL)")
GIT_REPO=$(ask     "Git remote (origin) URL"         "$(env_get GIT_REPO_ADDRESS)")
GIT_BRANCH=$(ask_match "Initial branch name"         "$(env_get GIT_INIT_DEFAULT_BRANCH)" \
  '^[^[:space:],]+$' "no spaces or commas")

echo ""
echo "AI tooling (installed inside the dev container; nothing is installed on this host)"
echo "  Claude Code: official VS Code extension + CLI. You sign in yourself."
echo "  ECC (https://github.com/affaan-m/ECC): Claude Code plugin with extra skills,"
echo "    agents and hooks. Needs the Claude Code CLI (installed automatically)."
echo "    Adds ~35k tokens of skill descriptions to every session (ECC 2.2.3)."
AI_CLAUDE=$(ask_yes_no "Install the Claude Code extension for VS Code?" "$(to_yn "$(cur AI_INSTALL_CLAUDE)")")
AI_ECC=$(ask_yes_no    "Install ECC?"                                   "$(to_yn "$(cur AI_INSTALL_ECC)")")

if [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; then
  if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
    CUR_ADDONS="$(cur AI_ADDONS)"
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

echo "Optional Ruflo: minimal (memory), balanced (+ routing, 4 agents), advanced (8 agents)."
echo "Balanced adds routing. Native agent orchestration also works with Ruflo off."
RUFLO_PROFILE=$(ask_choice "Ruflo profile" "off minimal balanced advanced" "$(cat .devcontainer/ruflo.profile)")
printf '%s\n' "$RUFLO_PROFILE" > .devcontainer/ruflo.profile

# --- .env.local -----------------------------------------------------------------
echo ""
echo "> Updating $ENV_FILE"
env_set PROJECT_NAME            "$PROJECT_NAME"
env_set TZ                      "$TIMEZONE"
env_set GIT_CONFIG_DEV_USERNAME "$GIT_USERNAME"
env_set GIT_CONFIG_DEV_EMAIL    "$GIT_EMAIL"
env_set GIT_REPO_ADDRESS        "$GIT_REPO"
env_set GIT_INIT_DEFAULT_BRANCH "$GIT_BRANCH"

# --- devcontainer.json ----------------------------------------------------------
echo "> Updating $DEVCONTAINER_JSON"
sed_inplace "$DEVCONTAINER_JSON" "s|\"name\": \"[^\"]*\"|\"name\": \"$PROJECT_NAME DevContainer (Go)\"|"
json_set AI_INSTALL_CLAUDE "$AI_CLAUDE"
json_set AI_INSTALL_ECC    "$AI_ECC"
if grep -q '"AI_ADDONS": "' "$DEVCONTAINER_JSON"; then
  json_set AI_ADDONS       "$AI_ADDONS"
elif [ -n "$AI_ADDONS" ]; then
  echo "  [!] No \"AI_ADDONS\" entry in $DEVCONTAINER_JSON; add it to containerEnv by hand:" >&2
  echo "      \"AI_ADDONS\": \"$AI_ADDONS\"" >&2
fi
set_claude_extension "$AI_CLAUDE"

# --- docker-compose.yml ---------------------------------------------------------
echo "> Updating $COMPOSE_FILE"
sed_inplace "$COMPOSE_FILE" "s|container_name: .*|container_name: dev_$PROJECT_NAME|"
sed_inplace "$COMPOSE_FILE" "s|GO_VERSION: \"[^\"]*\"|GO_VERSION: \"$GO_VERSION\"|"
sed_inplace "$COMPOSE_FILE" "s|TZ: \"[^\"]*\"|TZ: \"$TIMEZONE\"|"

# --- personal Claude instructions -----------------------------------------------
if { [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; } \
  && [ ! -e "$CLAUDE_LOCAL" ] && [ -f "$CLAUDE_LOCAL_EXAMPLE" ]; then
  cp "$CLAUDE_LOCAL_EXAMPLE" "$CLAUDE_LOCAL"
  echo "> Created $CLAUDE_LOCAL from $CLAUDE_LOCAL_EXAMPLE (gitignored)"
fi

echo ""
echo "> Done. Summary:"
echo "    Ruflo:        $RUFLO_PROFILE"
echo "    Project:      $PROJECT_NAME"
echo "    Go:           $GO_VERSION"
echo "    Timezone:     $TIMEZONE"
echo "    Git:          $GIT_USERNAME <$GIT_EMAIL> -> $GIT_REPO ($GIT_BRANCH)"
echo "    Claude Code:  $(to_yes_no "$AI_CLAUDE") (VS Code extension + CLI)"
echo "    ECC:          $(to_yes_no "$AI_ECC")"
echo "    Add-ons:      ${AI_ADDONS:-none}"
echo ""
echo "Still up to you:"
echo "  - Tokens (Go private proxy, MCP servers) go in $ENV_FILE, never in versioned files."
if [ "$AI_CLAUDE" = "true" ] || [ "$AI_ECC" = "true" ]; then
  echo "  - After the container builds, sign in once: run 'claude' or open the Claude Code panel."
  echo "  - If the AI step fails during the build, run 'make ai-setup' in the container."
fi
echo "  - Changed answers on an existing container? Run 'Dev Containers: Rebuild Container'."
echo ""

# --- open in VS Code + self-delete -------------------------------------------
OPEN_NOW=$(ask_choice "Delete init.sh and open VS Code in the dev container now?" "y n" "y")

if [ "$OPEN_NOW" = "y" ]; then
  # Encode the absolute folder path as lowercase hex, as required by the
  # vscode-remote://dev-container+<hex> URI scheme
  FOLDER="$(pwd)"
  HEX=$(printf '%s' "$FOLDER" | od -A n -t x1 | tr -d ' \n')

  rm -- "$0"
  echo "> init.sh removed"

  if command -v code > /dev/null 2>&1; then
    echo "> Opening VS Code directly in the dev container (build starts automatically)"
    exec code --folder-uri "vscode-remote://dev-container+${HEX}/workspaces/app"
  else
    echo "'code' CLI not found. Open the folder manually and choose 'Reopen in Container'."
  fi
else
  echo "Open the folder in VS Code and choose 'Reopen in Container'."
  echo "If the container was already built, run 'Dev Containers: Rebuild Container'."
fi
