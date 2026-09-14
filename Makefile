SHELL := /bin/bash

API_REPO ?= ../api

.PHONY: help errors errors-check check check-snippets check-links

## help: List targets
help:
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/## //'

## errors: Regenerate transcodely/reference/errors.md from the api checkout at $$API_REPO
errors:
	@test -d "$(API_REPO)" || { \
		echo "API_REPO=$(API_REPO) is not a directory."; \
		echo "Point it at a transcodely/api checkout: make errors API_REPO=/path/to/api"; \
		exit 1; \
	}
	@commit=$$(git -C "$(API_REPO)" rev-parse HEAD) && \
	 out=$$(cd "$(PWD)" && pwd)/transcodely/reference/errors.md && \
	 (cd "$(API_REPO)" && go run ./cmd/errors-export -commit "$$commit" -o "$$out") && \
	 echo "regenerated transcodely/reference/errors.md from api $$commit"

## errors-check: Fail if the checked-in errors.md differs from a fresh export
##               (ignores the provenance line, which names the commit it came from)
errors-check:
	@test -d "$(API_REPO)" || { echo "API_REPO=$(API_REPO) is not a directory"; exit 1; }
	@tmp=$$(mktemp) && \
	 out=$$(cd "$(PWD)" && pwd)/transcodely/reference/errors.md && \
	 (cd "$(API_REPO)" && go run ./cmd/errors-export -o "$$tmp") && \
	 diff -u \
	   <(grep -v 'Generated from api commit' "$$out") \
	   <(grep -v 'Generated from api commit' "$$tmp") && \
	 echo "errors.md matches a fresh export from $(API_REPO)"

## check: Run every check the CI workflow runs
check: check-snippets check-links

## check-snippets: Syntax-check every snippet
check-snippets:
	@./scripts/check-snippets.sh

## check-links: Check relative and absolute links in the markdown
check-links:
	@./scripts/check-links.sh
