SHELL := /bin/bash
.PHONY: lint helm-lint template compose-config shellcheck smoke

lint: helm-lint template compose-config shellcheck

helm-lint:
	helm lint helm/bianque

template:
	helm template bianque helm/bianque >/dev/null
	helm template bianque helm/bianque --set bianque.openaiApiKey=sk-test >/dev/null
	helm template bianque helm/bianque --set bianque.openaiApiKey=sk-test --set frontend.enabled=false >/dev/null
	@echo "helm template OK"

# 只做配置解析，不需要 docker daemon（CI 可用）
compose-config:
	POSTGRES_PASSWORD=ci-test docker compose -f compose/docker-compose.yml config -q
	POSTGRES_PASSWORD=ci-test docker compose \
	  -f compose/docker-compose.yml -f compose/docker-compose.build.yml config -q
	@echo "compose config OK"

shellcheck:
	shellcheck scripts/*.sh

smoke:
	bash scripts/smoke.sh