PROJECT_NAME ?= my-app
VERSION      ?= 1.0.0

.PHONY: help
help:
	@echo "  ruflo-setup        Install or verify the selected Ruflo profile"
	@echo "  ruflo-status       Check the profile and native storage"
	@echo "Available targets:"
	@echo "  run                Run the Go application"
	@echo "  test               Run tests"
	@echo "  lint               Run golangci-lint"
	@echo "  build              Build production image (Dockerfile)"
	@echo "  deploy             Push the production image (scripts/sh/deploy.sh)"
	@echo "  swagger            Generate Swagger docs (scripts/sh/swagger.sh)"
	@echo "  ai                 Start Claude Code with Sonnet and an Opus advisor"
	@echo "  ai-test            Run offline orchestration tests (Node.js)"
	@echo "  ai-test-cli        Exercise Claude Code with a simulated local provider"
	@echo "  ai-setup           Install/repair optional AI tooling (inside the dev container)"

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
	@sh .devcontainer/setup-ai.sh

.PHONY: ruflo-setup ruflo-status
ruflo-setup:
	@sh .devcontainer/ruflo.sh setup

ruflo-status:
	@sh .devcontainer/ruflo.sh status
