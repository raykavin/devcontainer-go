PROJECT_NAME ?= my-app
VERSION      ?= 1.0.0

# The Makefile orchestrates; the scripts do the work and can also run alone.
#   make init   on the host, before the first build: asks the configuration
#               questions and writes .devcontainer/* (.devcontainer/init/)
#   make setup  inside the dev container, run once by postCreateCommand:
#               applies that configuration (.devcontainer/setup/)
INIT  := .devcontainer/init
SETUP := .devcontainer/setup

.PHONY: help
help:
	@echo "Initialization (host, before opening the container):"
	@echo "  init               Run every init step below, then offer to open VS Code"
	@echo "  init-env           Create .devcontainer/.env.local from .env.example (if missing)"
	@echo "  init-project       Project name, Go version and timezone"
	@echo "  init-git           Git identity, origin URL and initial branch"
	@echo "  init-ai            Claude Code, ECC and add-ons (+ CLAUDE.local.md)"
	@echo "  init-ruflo         Ruflo profile"
	@echo "  init-summary       Show the current configuration and the manual steps left"
	@echo "  init-open          Open VS Code inside the dev container"
	@echo ""
	@echo "Container setup (inside the dev container; postCreateCommand runs make setup):"
	@echo "  setup              Run every setup step below (AI tooling and Ruflo never fail it)"
	@echo "  setup-git          Repository, Git identity, origin and develop branch"
	@echo "  setup-proxy        Private Go module proxy (only when its variables are set)"
	@echo "  setup-volumes      Fix the ownership of the named volumes"
	@echo "  ai-setup           Install/repair optional AI tooling"
	@echo "  ruflo-setup        Install or verify the selected Ruflo profile"
	@echo "  setup-go           Go module and development tools"
	@echo "  setup-shell        fish configuration and default shell"
	@echo ""
	@echo "Development (inside the dev container unless noted):"
	@echo "  run                Run the Go application"
	@echo "  test               Run tests"
	@echo "  lint               Run golangci-lint"
	@echo "  build              Build production image (Dockerfile; on the host)"
	@echo "  deploy             Push the production image (scripts/sh/deploy.sh; on the host)"
	@echo "  swagger            Generate Swagger docs (scripts/sh/swagger.sh)"
	@echo ""
	@echo "AI tooling (inside the dev container):"
	@echo "  ai                 Start Claude Code with Sonnet and an Opus advisor"
	@echo "  ai-polaris         Coordinate open sessions in the main checkout"
	@echo "  ai-sirius          Go domain, use cases and ports (new worktree)"
	@echo "  ai-vega            Go adapters, persistence, infrastructure and integrations (new worktree)"
	@echo "  ai-nash            Review the integrated diff (optional fifth terminal)"
	@echo "  ai-rigel           Test acceptance criteria and regressions"
	@echo "  ai-test            Run offline orchestration tests (Node.js)"
	@echo "  ai-test-cli        Exercise Claude Code with a simulated local provider"
	@echo "  ruflo-status       Check the profile and native storage"

# --- Initialization (host) ------------------------------------------------------
# Each step saves its answers when it finishes and offers the current values as
# defaults, so any step can be re-run alone. Steps run in the order listed.
.PHONY: init init-env init-project init-git init-ai init-ruflo init-summary init-open
init: init-project init-git init-ai init-ruflo
	@sh $(INIT)/summary.sh
	@sh $(INIT)/open.sh --ask

init-env:
	@sh $(INIT)/env.sh

# Both steps write .devcontainer/.env.local
init-project init-git: init-env

init-project:
	@sh $(INIT)/project.sh

init-git:
	@sh $(INIT)/git.sh

init-ai:
	@sh $(INIT)/ai.sh

init-ruflo:
	@sh $(INIT)/ruflo.sh

init-summary:
	@sh $(INIT)/summary.sh

init-open:
	@sh $(INIT)/open.sh

# --- Container setup ------------------------------------------------------------
# Order matters: Git first, the volume ownership before the AI tooling writes
# to ~/.claude, the login shell last. AI tooling and Ruflo are optional: their
# failure is reported and the setup goes on (retry with make ai-setup or make
# ruflo-setup).
.PHONY: setup setup-git setup-proxy setup-volumes setup-go setup-shell require-container
setup: setup-git setup-proxy
	@$(MAKE) --no-print-directory ai-setup \
		|| echo "  AI tooling setup incomplete (see messages above). Retry with: make ai-setup"
	@$(MAKE) --no-print-directory ruflo-setup \
		|| echo "  Optional Ruflo setup failed. Retry with: make ruflo-setup"
	@$(MAKE) --no-print-directory setup-go setup-shell
	@echo ""
	@echo "> Setup completed successfully"
	@echo "  Run: make run   (http://localhost:3000)"

# These steps change global Git, shell and system settings: never on the host
setup-git setup-proxy setup-volumes setup-go setup-shell: require-container

require-container:
	@[ -f /.dockerenv ] || [ -f /run/.containerenv ] || { \
		echo "make $(MAKECMDGOALS) runs inside the dev container; on the host use make init." >&2; exit 1; }

setup-git:
	@sh $(SETUP)/git.sh

setup-proxy:
	@sh $(SETUP)/proxy.sh

# Also runs on every container start (postStartCommand)
setup-volumes:
	@sh .devcontainer/post-start.sh

setup-go:
	@sh $(SETUP)/go.sh

setup-shell:
	@sh $(SETUP)/shell.sh

# --- Development ----------------------------------------------------------------
.PHONY: run
run:
	@go run ./cmd/api

.PHONY: test
test:
	@go test -v -race ./...

.PHONY: lint
lint:
	@golangci-lint run

.PHONY: build
build:
	@docker build -f Dockerfile \
		--build-arg APP_NAME=$(PROJECT_NAME) \
		-t $(PROJECT_NAME)-api:$(VERSION) .

.PHONY: deploy
deploy:
	@scripts/sh/deploy.sh $(PROJECT_NAME)-api $(VERSION)

.PHONY: swagger
swagger:
	@scripts/sh/swagger.sh

# --- AI tooling -----------------------------------------------------------------
.PHONY: ai
ai:
	@claude --model sonnet --advisor opus

.PHONY: ai-polaris ai-sirius ai-vega ai-rigel ai-nash
ai-polaris ai-sirius ai-vega ai-rigel ai-nash:
	@sh scripts/sh/ai-session.sh $(@:ai-%=%)

.PHONY: ai-test
ai-test:
	@node --test .claude/tests/*.cjs

.PHONY: ai-test-cli
ai-test-cli:
	@node --test .claude/tests/cli/smoke.cjs

.PHONY: ai-setup
ai-setup: setup-volumes
	@sh $(SETUP)/ai.sh

.PHONY: ruflo-setup ruflo-status
ruflo-setup:
	@sh .devcontainer/ruflo.sh setup

ruflo-status:
	@sh .devcontainer/ruflo.sh status
