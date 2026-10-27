SHELL := /bin/bash

# A transcodely/api checkout to generate from. Deliberately no default: the
# generated files name the api commit they came from, so point this at a clean
# checkout of a known commit (a detached worktree), never a working copy.
API_REPO ?=

SKILL_DIR := skills/transcodely
ERRORS_MD := $(SKILL_DIR)/reference/errors.md
TOOLS_JSON := $(SKILL_DIR)/reference/mcp-tools.json

.PHONY: help errors errors-check mcp-tools mcp-tools-check check check-snippets check-sdk check-links check-mcp-tools require-api-repo

## help: List targets
help:
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/## //'

require-api-repo:
	@test -n "$(API_REPO)" && test -d "$(API_REPO)" || { \
		echo "Set API_REPO to a transcodely/api checkout: make $(MAKECMDGOALS) API_REPO=/path/to/api"; \
		exit 1; \
	}

## errors: Regenerate reference/errors.md from the api checkout at $$API_REPO
errors: require-api-repo
	@commit=$$(git -C "$(API_REPO)" rev-parse HEAD) && \
	 out=$$(pwd)/$(ERRORS_MD) && \
	 (cd "$(API_REPO)" && go run ./cmd/errors-export -commit "$$commit" -o "$$out") && \
	 echo "regenerated $(ERRORS_MD) from api $$commit"

## errors-check: Fail if errors.md differs from a fresh export (ignores the provenance line)
errors-check: require-api-repo
	@tmp=$$(mktemp) && \
	 (cd "$(API_REPO)" && go run ./cmd/errors-export -o "$$tmp") && \
	 diff -u \
	   <(grep -v 'Generated from api commit' "$(ERRORS_MD)") \
	   <(grep -v 'Generated from api commit' "$$tmp") && \
	 echo "errors.md matches a fresh export from $(API_REPO)"

## mcp-tools: Regenerate reference/mcp-tools.json from the MCP server's own export
mcp-tools: require-api-repo
	@out=$$(pwd)/$(TOOLS_JSON) && \
	 (cd "$(API_REPO)" && go run ./cmd/mcp --dump-tools > "$$out") && \
	 echo "regenerated $(TOOLS_JSON) from api $$(git -C "$(API_REPO)" rev-parse HEAD)"

## mcp-tools-check: Fail if mcp-tools.json differs from a fresh export
mcp-tools-check: require-api-repo
	@tmp=$$(mktemp) && \
	 (cd "$(API_REPO)" && go run ./cmd/mcp --dump-tools > "$$tmp") && \
	 diff -u "$(TOOLS_JSON)" "$$tmp" && \
	 echo "mcp-tools.json matches a fresh export from $(API_REPO)"

## check: Every check that needs neither the api repo nor the network
check: check-snippets check-mcp-tools
	@./scripts/check-links.sh --offline

## check-snippets: Syntax-check every snippet (shellcheck, node --check, py_compile)
check-snippets:
	@./scripts/check-snippets.sh

## check-sdk: Type-check the JS/Python snippets against the published SDKs (network)
check-sdk:
	@./scripts/check-sdk-surface.sh

## check-mcp-tools: SKILL.md's MCP table matches reference/mcp-tools.json
check-mcp-tools:
	@./scripts/check-mcp-tools.sh

## check-links: Relative links resolve; absolute links answer (ARGS=--offline to skip fetching)
check-links:
	@./scripts/check-links.sh $(ARGS)
