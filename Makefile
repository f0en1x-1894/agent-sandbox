TAG ?= latest
REGISTRY ?=
CN ?= 0

.PHONY: help list build lint test push clean

help: ## Show this help
	@awk 'BEGIN{FS=":.*##"; printf "Usage: make \033[36m<target>\033[0m [NAME=<name>] [TAG=<tag>] [REGISTRY=<reg>] [CN=1]\n\nTargets:\n"} /^[a-zA-Z_-]+:.*##/ {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

list: ## List all containers
	@./scripts/build.sh list

build: ## Build all, or one with NAME=<name>; CN=1 for CN mirrors
	@./scripts/build.sh build --tag $(TAG) --registry $(REGISTRY) --cn $(CN) $(if $(NAME),--name $(NAME))

lint: ## hadolint Dockerfiles + shellcheck scripts (skips missing tools)
	@./scripts/lint.sh

test: ## Run each container's tests/smoke.sh
	@./scripts/test.sh

push: ## Push all images (requires REGISTRY=<registry>)
	@./scripts/build.sh push --tag $(TAG) --registry $(REGISTRY)

clean: ## Remove local images for all containers
	@./scripts/build.sh clean --tag $(TAG)
