#!/bin/sh
set -e

log() { echo "> $*"; }
info() { echo "  $*"; }

WORKSPACE="/workspaces/app"

log "Configuring Git"
cd "$WORKSPACE"

if [ ! -d ".git" ]; then
  info "Initializing repository (branch: $GIT_INIT_DEFAULT_BRANCH)"
  git init --initial-branch="$GIT_INIT_DEFAULT_BRANCH"
else
  info "Repository already exists, skipping init"
fi

git config --global --add safe.directory "$WORKSPACE"
git config --global user.name  "$GIT_CONFIG_DEV_USERNAME"
git config --global user.email "$GIT_CONFIG_DEV_EMAIL"

if git remote | grep -q "^origin$"; then
  CURRENT_URL="$(git remote get-url origin)"
  if [ "$CURRENT_URL" != "$GIT_REPO_ADDRESS" ]; then
    info "Updating origin URL"
    git remote set-url origin "$GIT_REPO_ADDRESS"
  else
    info "Origin already configured correctly"
  fi
else
  info "Adding origin remote"
  git remote add origin "$GIT_REPO_ADDRESS"
fi

if git show-ref --verify --quiet "refs/heads/$GIT_INIT_DEFAULT_BRANCH"; then
  git branch --set-upstream-to="origin/$GIT_INIT_DEFAULT_BRANCH" "$GIT_INIT_DEFAULT_BRANCH" 2>/dev/null || true
fi

if [ -n "$GO_PRIVATE_PROXY_HOST" ] && [ -n "$GO_PRIVATE_PROXY_PORT" ] && [ -n "$GIT_CONFIG_DEV_USERNAME" ] && [ -n "$GIT_CONFIG_TOKEN" ]; then
  log "Go private proxy env vars detected, running proxy-setup.sh"
  sh "$WORKSPACE/.devcontainer/proxy-setup.sh"
else
  info "Go private proxy env vars not set, skipping proxy-setup.sh"
fi

# Claude Code state is a named volume, owned by root on first creation.
# Fixed before the AI tooling step, which installs plugins into it.
sudo chown -R vscode:vscode /home/vscode/.claude 2>/dev/null || true

# Optional AI tooling (Claude Code CLI, ECC). Never fails the container setup.
log "Setting up optional AI tooling"
sh "$WORKSPACE/.devcontainer/setup-ai.sh" \
  || info "AI tooling setup incomplete (see messages above). Retry with: make ai-setup"

log "Setting up Go module"
cd "$WORKSPACE"

# Independent of Claude and application packages. Failure stays non-blocking.
sh "$WORKSPACE/.devcontainer/ruflo.sh" setup \
  || info "Optional Ruflo setup failed. Retry with make ruflo-setup."

# /go/bin and /go/pkg are named volumes and are owned by root on first creation
log "Adjusting Go directory permissions"
sudo chmod -R 777 /go/bin /go/pkg

export PATH="$PATH:/go/bin"

if [ ! -f go.mod ]; then
  info "Creating module: $PROJECT_NAME"
  go mod init "$PROJECT_NAME"
else
  info "go.mod already exists, skipping"
fi

go mod tidy

if [ -n "$GOPRIVATE" ]; then
  log "Setting private Go repositories"
  go env -w GOPRIVATE="$GOPRIVATE"
fi

log "Installing Go development tools"
# A tool's latest release may require a newer Go than the image ships (e.g.
# gopls v0.24 needs go1.27). GOTOOLCHAIN=auto lets `go install` download that
# toolchain (cached in the go_pkg volume) only to build the tool; the project
# keeps using the image's Go version.
GOTOOLCHAIN=auto go install golang.org/x/tools/gopls@latest
GOTOOLCHAIN=auto go install golang.org/x/tools/cmd/goimports@latest
GOTOOLCHAIN=auto go install github.com/go-delve/delve/cmd/dlv@latest
GOTOOLCHAIN=auto go install honnef.co/go/tools/cmd/staticcheck@latest
GOTOOLCHAIN=auto go install github.com/golangci/golangci-lint/cmd/golangci-lint@latest

log "Verifying installed Go tools"
gopls version
dlv version
golangci-lint version

log "Running initial lint"
golangci-lint run || true

# Safe to change the login shell now: everything that runs `su vscode -c` already finished
log "Setting fish as default shell for vscode user"
sudo chsh -s /usr/bin/fish vscode || true

cd "$WORKSPACE"
log "Checking out develop branch"
if git show-ref --verify --quiet "refs/heads/develop"; then
  if git rev-parse --abbrev-ref HEAD | grep -q "^develop$"; then
    info "Already on develop branch"
  else
    info "Switching to develop branch"
    git checkout develop
  fi
fi

echo ""
log "Post-create completed successfully"
info "Run: make run   (http://localhost:3000)"
