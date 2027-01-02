# `make help` lists every target.
KIT := packages/PumaKit
STRICT := -Xswiftc -warnings-as-errors -Xswiftc -Xfrontend -Xswiftc -warn-long-function-bodies=300 -Xswiftc -Xfrontend -Xswiftc -warn-long-expression-type-checking=300
# Only the Command Line Tools: Swift Testing is there, but not where swift test looks.
CLT := /Library/Developer/CommandLineTools/Library/Developer
TESTING := $(if $(shell xcodebuild -version 2>/dev/null),,-Xswiftc -F$(CLT)/Frameworks -Xlinker -rpath -Xlinker $(CLT)/Frameworks -Xlinker -rpath -Xlinker $(CLT)/usr/lib)

.PHONY: help install library build run lint test-lint lint-swift test ios ios-test ios-app phone-walk walk pictures bench call check
help: ## This list
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "  %-11s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

install: ## Fetch the tools that the linters need
	npm ci --no-fund --no-audit

library: ## Compile the speech library; IOS=1 adds the iPhone and its simulator
	bash tools/native/vendor.sh library
	bash tools/native/test-library.sh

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
	swift test --quiet --package-path $(KIT) $(TESTING)
	FULL_POOL=1 swift test --quiet --skip-build --package-path $(KIT) $(TESTING) --filter SharedPoolTests

ios: ## Build PumaKit for the iPhone simulator. Needs rustup and Xcode
	IOS=1 bash tools/native/vendor.sh library
	bash tools/native/test-library.sh
	cd $(KIT) && xcodebuild -quiet -scheme PumaKit-Package -destination 'generic/platform=iOS Simulator' -derivedDataPath ../../build/ios ARCHS=arm64 build

ios-test: ios ## Run the Swift tests on an iPhone simulator nobody sees
	bash tools/native/ios-test.sh

ios-app: ## Build the iPhone app and its keyboard for the simulator. Needs rustup, Xcode and xcodegen
	bash tools/native/ios-app.sh

phone-walk: ## Walk through the iPhone app and keyboard on simulators nobody sees, light and dark
	bash tools/native/phone-walk.sh

walk: ## Walk through the real app, unseen, with spoken voices. Four minutes, on a Mac
	bash tools/native/app.sh check
	bash tools/native/walk.sh

pictures: walk ## Renew the pictures in the README
	bash tools/native/pictures.sh

bench: ## Measure the real app, unseen: start, rest, dictation, a call, words right. RUNS=5, about six minutes each
	bash tools/native/app.sh check
	bash tools/native/bench.sh

call: ## A long call, unseen: stop to note, to speakers, memory, cpu, live lag. MINUTES=30 SPEED=1 RUNS=1
	bash tools/native/app.sh check
	bash tools/native/call.sh

check: lint test-lint lint-swift test build $(if $(and $(shell command -v rustup),$(shell xcodebuild -version 2>/dev/null)),ios-test,) ## All that CI checks; the iPhone tests where rustup and Xcode are
