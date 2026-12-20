#!/bin/sh
# Node.js for the AI tooling and Ruflo (runs inside the container). The Go
# image ships no Node.js; ECC/ponytail hooks, the `skills` installer,
# agent-browser, Ruflo and the orchestration checks (`make ai-test`,
# `make ai-test-cli`) need it.
#
# Called by setup/ai.sh and by `ruflo.sh setup` when they need Node.js. Keeps
# any node >= NODE_MIN; otherwise installs the latest official Node.js
# NODE_MAJOR.x LTS build from nodejs.org into /usr/local, after verifying its
# SHA-256 checksum. Safe to re-run:  sh .devcontainer/setup/node.sh

log()  { echo "> $*"; }
info() { echo "  $*"; }
warn() { echo "  [!] $*" >&2; }

# Node.js line installed from nodejs.org when node is missing or too old.
# The `skills` installer needs >= 22.20; Debian's nodejs package is older.
NODE_MAJOR=24
NODE_MIN="22.20"

# True when node >= NODE_MIN and npx are available
node_ok() {
  command -v npx > /dev/null 2>&1 || return 1
  node -e '
    const [a, b] = process.versions.node.split(".").map(Number);
    const [ma, mb] = process.argv[1].split(".").map(Number);
    process.exit(a > ma || (a === ma && b >= mb) ? 0 : 1);
  ' "$NODE_MIN" 2> /dev/null
}

ensure_node() {
  if node_ok; then
    info "Node.js $(node --version) found"
    return 0
  fi
  case "$(uname -m)" in
    x86_64 | amd64) arch=x64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) warn "No official Node.js build for CPU architecture $(uname -m)."; return 1 ;;
  esac
  base="https://nodejs.org/dist/latest-v${NODE_MAJOR}.x"
  log "Installing Node.js ${NODE_MAJOR}.x LTS (official build from nodejs.org) into /usr/local"
  tmp="$(mktemp -d)"
  if ! curl -fsSL "$base/SHASUMS256.txt" -o "$tmp/SHASUMS256.txt"; then
    rm -rf "$tmp"
    warn "Could not download $base/SHASUMS256.txt (network or proxy issue)."
    return 1
  fi
  file="$(grep -o "node-v[0-9.]*-linux-$arch\.tar\.xz" "$tmp/SHASUMS256.txt" | head -n 1)"
  if [ -z "$file" ] || ! curl -fsSL "$base/$file" -o "$tmp/$file"; then
    rm -rf "$tmp"
    warn "Could not download the Node.js ${NODE_MAJOR}.x build for linux-$arch."
    return 1
  fi
  if ! (cd "$tmp" && grep " $file\$" SHASUMS256.txt | sha256sum -c - > /dev/null 2>&1); then
    rm -rf "$tmp"
    warn "Checksum verification failed for $file; not installing it."
    return 1
  fi
  # Same layout as the official instructions (prefix /usr/local), so global
  # npm packages land in /usr/local/bin. Skip only the top-level docs.
  if ! sudo tar -xJf "$tmp/$file" -C /usr/local --strip-components=1 --no-same-owner \
    --no-wildcards-match-slash --exclude='*/CHANGELOG.md' --exclude='*/README.md' --exclude='*/LICENSE'; then
    rm -rf "$tmp"
    warn "Could not extract $file into /usr/local."
    return 1
  fi
  rm -rf "$tmp"
  hash -r 2> /dev/null || true
  if ! node_ok; then
    warn "Node.js >= $NODE_MIN is required, found: $(node --version 2> /dev/null || echo none)."
    return 1
  fi
  info "Node.js $(node --version) installed"
}

ensure_node
