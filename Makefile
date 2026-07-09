NAME ?=
TAG ?= latest
REGISTRY ?=

.PHONY: help list build profiles lint test push clean

help: ## Show this help
	@awk 'BEGIN{FS=":.*##"; printf "Usage: make \033[36m<target>\033[0m  (vars: NAME=<name> TAG=<version>[-<profile>] REGISTRY=<reg>)\n\nTargets:\n"} /^[a-zA-Z_-]+:.*##/ {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

list: ## List all containers
	@./scripts/build.sh list

build: ## Build all, or one with NAME=<name>; TAG=<version>-<profile> selects a build profile
	@./scripts/build.sh build --tag $(TAG) $(if $(REGISTRY),--registry $(REGISTRY)) $(if $(NAME),--name $(NAME))

profiles: ## List declared build profiles per container
	@./scripts/build.sh profiles

lint: ## hadolint Dockerfiles + shellcheck scripts (skips missing tools)
	@./scripts/lint.sh

test: ## Run each container's tests/smoke.sh
	@./scripts/test.sh

push: ## Push all images (requires REGISTRY=<registry>)
	@./scripts/build.sh push --tag $(TAG) $(if $(REGISTRY),--registry $(REGISTRY))

clean: ## Remove local images for all containers
	@./scripts/build.sh clean --tag $(TAG)
