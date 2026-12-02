SHELLCHECK ?= shellcheck
BATS       ?= bats

SCRIPTS := bin/git-check install.sh uninstall.sh

.DEFAULT_GOAL := help
.PHONY: help install uninstall lint test

help: ## Show this help
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

install: ## Install git-check into ~/.local/bin
	@./install.sh

uninstall: ## Remove git-check from ~/.local/bin
	@./uninstall.sh

lint: ## Run ShellCheck on all scripts and tests
	$(SHELLCHECK) $(SCRIPTS) tests/*.bats

test: ## Run the bats test suite
	$(BATS) tests
