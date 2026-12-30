# `make help` lists every target.
KIT := packages/PumaKit
STRICT := -Xswiftc -warnings-as-errors -Xswiftc -Xfrontend -Xswiftc -warn-long-function-bodies=300 -Xswiftc -Xfrontend -Xswiftc -warn-long-expression-type-checking=300

.PHONY: help install library build run lint test-lint lint-swift test walk pictures check
help: ## This list
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "  %-11s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

install: ## Fetch the tools that the linters need
	npm ci --no-fund --no-audit

library: ## Compile the speech library
	bash tools/native/vendor.sh library

build: ## Build Puma.app into build/native/
	bash tools/native/app.sh build

run: ## Build the app and open it
	bash tools/native/app.sh run

lint: ## Structure, design, repeated code and private data. Runs on any system
	npm run --silent lint

test-lint: ## Test the linters themselves
	npm test --silent

lint-swift: library ## Compile with every warning an error, and a limit on slow types
	swift build --quiet --package-path $(KIT) --scratch-path build/strict $(STRICT)

test: library ## Run the Swift tests
	swift test --quiet --package-path $(KIT)

walk: ## Walk through the real app, unseen, with spoken voices. Four minutes, on a Mac
	bash tools/native/app.sh check
	bash tools/native/walk.sh

pictures: walk ## Renew the pictures in the README
	bash tools/native/pictures.sh

check: lint test-lint lint-swift test build ## All that CI checks
