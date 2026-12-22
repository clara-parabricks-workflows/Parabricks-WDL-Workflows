.DEFAULT_GOAL := help

# Configurable defaults
VERBOSE ?= 0
NAME ?= *
VERSION ?= all
TYPE ?= all
TARGET ?= ci
NUM_RETRIES ?= 0
WOMTOOL ?= 92
WOMTOOL_JAR ?= womtool-$(WOMTOOL).jar
CROMWELL ?= 92
CROMWELL_JAR ?= cromwell-$(CROMWELL).jar
MINIWDL ?= 1.16.0
SPROCKET_MIN ?= 0.35.0
SPROCKET_CONFIG ?=
SPROCKET_CONFIG_FLAG := $(if $(SPROCKET_CONFIG),-c $(SPROCKET_CONFIG),)

ifeq ($(VERSION),all)
  WDL_VERSIONS := 1.1 1.2
else
  WDL_VERSIONS := $(VERSION)
endif

ifeq ($(TYPE),all)
  TIERS := modules pipelines
else
  TIERS := $(TYPE)
endif

.PHONY: help check_submodules check_sprocket check_uv check_java check_womtool check_cromwell \
	lint_sprocket lint_miniwdl lint_womtool lint_module_json lint \
	run_sprocket run_miniwdl run_cromwell run \
	docs-preview docs-serve docs

help: ## Show this help message
	@echo "Usage: make [target] [VERSION=1.1|1.2|all] [TYPE=modules|pipelines|all] [NAME=<item>] [TARGET=ci|hpc]"
	@echo ""
	@echo "Targets:"
	@awk 'BEGIN {FS = ":.*##"; printf "\033[36m\033[0m"} /^[a-zA-Z0-9_-]+:.*?##/ { printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2 } /^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) } ' $(MAKEFILE_LIST)

check_submodules:
	@if [ ! -f "wilds-wdl-library/modules/ww-bwa/ww-bwa.wdl" ]; then \
		echo >&2 "Error: wilds-wdl-library git submodule is not initialized."; \
		echo >&2 "Run: git submodule update --init --recursive"; \
		exit 1; \
	fi

check_sprocket:
	@if ! command -v sprocket >/dev/null 2>&1; then \
		echo >&2 "Error: sprocket is not installed or not in PATH (https://sprocket.bio/installation.html)"; \
		exit 1; \
	fi

check_uv:
	@if ! command -v uv >/dev/null 2>&1; then \
		echo >&2 "Error: uv is not installed or not in PATH (https://docs.astral.sh/uv/getting-started/installation/)"; \
		exit 1; \
	fi

check_java:
	@if ! command -v java >/dev/null 2>&1; then \
		echo >&2 "Error: java is not installed or not in PATH (Java 17+ required for WOMtool/Cromwell)"; \
		exit 1; \
	fi

check_womtool:
	@if [ ! -f "$(WOMTOOL_JAR)" ]; then \
		echo "Downloading $(WOMTOOL_JAR)..."; \
		curl -fsSL -o "$(WOMTOOL_JAR)" "https://github.com/broadinstitute/cromwell/releases/download/$(WOMTOOL)/$(WOMTOOL_JAR)"; \
	fi

check_cromwell:
	@if [ ! -f "$(CROMWELL_JAR)" ]; then \
		echo "Downloading $(CROMWELL_JAR)..."; \
		curl -fsSL -o "$(CROMWELL_JAR)" "https://github.com/broadinstitute/cromwell/releases/download/$(CROMWELL)/$(CROMWELL_JAR)"; \
	fi

##@ Linting

lint_sprocket: check_submodules check_sprocket ## Run sprocket lint across modules and pipelines
	@echo "Running sprocket lint (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME))..."
	@set -e; for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			for dir in $$tier/$$ver/$(NAME); do \
				if [ -d "$$dir" ]; then \
					echo "Linting $$dir"; \
					sprocket lint --suppress-imports "$$dir"/*.wdl; \
				fi; \
			done; \
		done; \
	done

lint_miniwdl: check_submodules check_uv ## Run miniwdl check on WDL 1.1 modules and pipelines
	@echo "Running miniwdl check (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME))..."
	@set -e; for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			if [ "$$ver" = "1.2" ]; then \
				echo "Skipping miniwdl for WDL 1.2 ($$tier/$$ver)"; \
				continue; \
			fi; \
			for file in $$tier/$$ver/$(NAME)/*.wdl; do \
				if [ -f "$$file" ]; then \
					echo "Checking $$file"; \
					if [ "$(VERBOSE)" = "1" ]; then \
						uv run --with miniwdl==$(MINIWDL) miniwdl check "$$file"; \
					else \
						uv run --with miniwdl==$(MINIWDL) miniwdl check "$$file" >/dev/null; \
					fi; \
				fi; \
			done; \
		done; \
	done

lint_womtool: check_submodules check_java check_womtool ## Run WOMtool validate on WDL 1.1 modules and pipelines (skips 1.2 and WILDS 1.0 cross-version imports)
	@echo "Running WOMtool validate (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME))..."
	@set -e; for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			if [ "$$ver" = "1.2" ]; then \
				echo "Skipping WOMtool for WDL 1.2 ($$tier/$$ver)"; \
				continue; \
			fi; \
			for file in $$tier/$$ver/$(NAME)/*.wdl; do \
				if [ -f "$$file" ]; then \
					if grep -qE '^version 1\.2' "$$file"; then \
						echo "Skipping WOMtool (WDL 1.2 not supported): $$file"; \
						continue; \
					fi; \
					if grep -q 'wilds-wdl-library' "$$file" || { [ "$$(basename "$$file")" != "$$(basename "$$(dirname "$$file")").wdl" ] && grep -q 'wilds-wdl-library' "$$(dirname "$$file")/$$(basename "$$(dirname "$$file")").wdl" 2>/dev/null; }; then \
						echo "Skipping WOMtool (WDL 1.1 importing WDL 1.0 WILDS module): $$file"; \
						continue; \
					fi; \
					echo "Validating $$file"; \
					java -jar "$(WOMTOOL_JAR)" validate "$$file"; \
				fi; \
			done; \
		done; \
	done

lint_module_json: ## Validate module.json manifests across modules and pipelines
	@echo "Validating module.json manifests (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME))..."
	@if [ "$(NAME)" != "*" ]; then \
		python3 .github/scripts/validate_module_json.py --version "$(VERSION)" --type "$(TYPE)" "$(NAME)"; \
	else \
		python3 .github/scripts/validate_module_json.py --version "$(VERSION)" --type "$(TYPE)"; \
	fi

lint: lint_sprocket lint_miniwdl lint_womtool lint_module_json ## Run all linting checks

##@ Execution

run_sprocket: check_submodules check_sprocket ## Run sprocket on testrun WDLs (TARGET=ci|hpc, SPROCKET_CONFIG=path)
	@echo "Running sprocket tests (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME), TARGET=$(TARGET))..."
	@failed=""; max_attempts=$$(($(NUM_RETRIES) + 1)); \
	for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			for dir in $$tier/$$ver/$(NAME); do \
				if [ ! -d "$$dir" ]; then continue; fi; \
				wdl=""; \
				if [ "$(TARGET)" = "hpc" ] && [ -f "$$dir/testrun_hpc.wdl" ]; then \
					wdl="$$dir/testrun_hpc.wdl"; \
				elif [ -f "$$dir/testrun.wdl" ]; then \
					wdl="$$dir/testrun.wdl"; \
				fi; \
				if [ -z "$$wdl" ]; then continue; fi; \
				echo "... Running $$dir ($$wdl)"; \
				attempt=1; passed=0; \
				while [ $$attempt -le $$max_attempts ]; do \
					if sprocket run $(SPROCKET_CONFIG_FLAG) "$$wdl"; then \
						passed=1; break; \
					fi; \
					attempt=$$((attempt + 1)); \
				done; \
				if [ $$passed -eq 0 ]; then failed="$$failed $$dir"; fi; \
			done; \
		done; \
	done; \
	if [ -n "$$failed" ]; then \
		echo "FAILED (sprocket):$$failed"; exit 1; \
	fi

run_miniwdl: check_submodules check_uv ## Run miniwdl on WDL 1.1 testrun WDLs (TARGET=ci|hpc)
	@echo "Running miniwdl tests (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME), TARGET=$(TARGET))..."
	@failed=""; \
	for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			if [ "$$ver" = "1.2" ]; then continue; fi; \
			for dir in $$tier/$$ver/$(NAME); do \
				if [ ! -d "$$dir" ]; then continue; fi; \
				wdl=""; \
				if [ "$(TARGET)" = "hpc" ] && [ -f "$$dir/testrun_hpc.wdl" ]; then \
					wdl="$$dir/testrun_hpc.wdl"; \
				elif [ -f "$$dir/testrun.wdl" ]; then \
					wdl="$$dir/testrun.wdl"; \
				fi; \
				if [ -z "$$wdl" ]; then continue; fi; \
				echo "... Running $$dir ($$wdl)"; \
				if ! uv run --with miniwdl==$(MINIWDL) miniwdl run "$$wdl"; then \
					failed="$$failed $$dir"; \
				fi; \
			done; \
		done; \
	done; \
	if [ -n "$$failed" ]; then \
		echo "FAILED (miniwdl):$$failed"; exit 1; \
	fi

run_cromwell: check_submodules check_java check_cromwell ## Run Cromwell on WDL 1.1 testrun WDLs (skips 1.2)
	@echo "Running Cromwell tests (VERSION=$(VERSION), TYPE=$(TYPE), NAME=$(NAME), TARGET=$(TARGET))..."
	@failed=""; \
	for tier in $(TIERS); do \
		for ver in $(WDL_VERSIONS); do \
			if [ "$$ver" = "1.2" ]; then continue; fi; \
			for dir in $$tier/$$ver/$(NAME); do \
				if [ ! -d "$$dir" ]; then continue; fi; \
				wdl=""; \
				if [ "$(TARGET)" = "hpc" ] && [ -f "$$dir/testrun_hpc.wdl" ]; then \
					wdl="$$dir/testrun_hpc.wdl"; \
				elif [ -f "$$dir/testrun.wdl" ]; then \
					wdl="$$dir/testrun.wdl"; \
				fi; \
				if [ -z "$$wdl" ]; then continue; fi; \
				echo "... Running $$dir ($$wdl)"; \
				if ! java -jar "$(CROMWELL_JAR)" run "$$wdl"; then \
					failed="$$failed $$dir"; \
				fi; \
			done; \
		done; \
	done; \
	if [ -n "$$failed" ]; then \
		echo "FAILED (Cromwell):$$failed"; exit 1; \
	fi

run: run_sprocket run_miniwdl run_cromwell ## Run all engines on testrun WDLs

##@ Documentation

docs-preview: check_submodules check_sprocket ## Build Sprocket HTML documentation locally in docs/
	@python3 .github/scripts/make_preambles.py
	@printf '%s\n' '# Exclude WILDS submodule and testrun WDLs from docs' 'wilds-wdl-library/' 'modules/**/testrun.wdl' 'modules/**/testrun_hpc.wdl' 'pipelines/**/testrun.wdl' 'pipelines/**/testrun_hpc.wdl' 'pipelines/**/testrun_giab.wdl' > .sprocketignore
	@sprocket dev doc .
	@python3 .github/scripts/postprocess_docs.py
	@git checkout -- modules/ pipelines/ 2>/dev/null || true
	@rm -f .sprocketignore
	@echo "Documentation built in docs/index.html"

docs-serve: ## Serve generated documentation at http://localhost:8000
	@cd docs && python3 -m http.server 8000

docs: docs-preview docs-serve ## Build and serve documentation locally
