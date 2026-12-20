PROJECT_NAME ?= my-app
VERSION      ?= 1.0.0

# The Makefile orchestrates; the scripts do the work and can also run alone.
#   make init   on the host, before the first build: asks the configuration
#               questions and writes .devcontainer/* (.devcontainer/init/)
INIT := .devcontainer/init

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
	@echo "  ai-test            Run offline orchestration tests (Node.js)"
	@echo "  ai-test-cli        Exercise Claude Code with a simulated local provider"
	@echo "  ai-setup           Install/repair optional AI tooling"
	@echo "  ruflo-setup        Install or verify the selected Ruflo profile"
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

.PHONY: ai-test
ai-test:
	@node --test .claude/tests/*.cjs

.PHONY: ai-test-cli
ai-test-cli:
	@node --test .claude/tests/cli/smoke.cjs

.PHONY: ai-setup
ai-setup:
	@sh .devcontainer/setup/ai.sh

.PHONY: ruflo-setup ruflo-status
ruflo-setup:
	@sh .devcontainer/ruflo.sh setup

ruflo-status:
	@sh .devcontainer/ruflo.sh status
