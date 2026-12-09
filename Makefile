# ==============================================================================
# Cruise Infrastructure Management Automation (Makefile)
# Convenient short commands for local development and fleet operations
# ==============================================================================

COMPOSE := docker compose --env-file .env -f compose/docker-compose.base.yml
COMPOSE_APP := docker compose --env-file .env -f compose/docker-compose.base.yml -f compose/docker-compose.app.yml
COMPOSE_ALL := docker compose --env-file .env -f compose/docker-compose.base.yml -f compose/docker-compose.app.yml -f compose/docker-compose.web.yml
COMPOSE_PROD := docker compose --env-file .env -f compose/docker-compose.base.yml -f compose/docker-compose.prod.yml

.PHONY: help init up up-backend up-all up-prod pull-prod build-backend build-all down down-backend down-all down-prod restart status status-backend status-all status-prod logs logs-backend logs-all logs-prod clean prune check-env

help: ## Show this help message
	@echo "Cruise Management System - Infrastructure CLI"
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}'

init: ## Initialize environment from template (.env) with restricted permissions and unique passwords
	@if [ ! -f .env ]; then \
		(umask 077 && cp .env.example .env && chmod 0600 .env) && \
		PG_PASS=$$(openssl rand -hex 16 2>/dev/null || od -vN 16 -An -tx1 /dev/urandom | tr -d ' \n') && \
		REDIS_PASS=$$(openssl rand -hex 16 2>/dev/null || od -vN 16 -An -tx1 /dev/urandom | tr -d ' \n') && \
		REPL_PASS=$$(openssl rand -hex 16 2>/dev/null || od -vN 16 -An -tx1 /dev/urandom | tr -d ' \n') && \
		GRAF_PASS=$$(openssl rand -hex 16 2>/dev/null || od -vN 16 -An -tx1 /dev/urandom | tr -d ' \n') && \
		JWT_KEY=$$(openssl rand -hex 32 2>/dev/null || od -vN 32 -An -tx1 /dev/urandom | tr -d ' \n') && \
		QR_KEY=$$(openssl rand -hex 32 2>/dev/null || od -vN 32 -An -tx1 /dev/urandom | tr -d ' \n') && \
		BANK_KEY=$$(openssl rand -hex 32 2>/dev/null || od -vN 32 -An -tx1 /dev/urandom | tr -d ' \n') && \
		SEED_PW="Cruise@$$(openssl rand -hex 6 2>/dev/null || od -vN 6 -An -tx1 /dev/urandom | tr -d ' \n')" && \
		(sed -i "s/POSTGRES_PASSWORD=cruise_secret_password_change_me/POSTGRES_PASSWORD=$$PG_PASS/" .env 2>/dev/null || \
		 sed -i '' "s/POSTGRES_PASSWORD=cruise_secret_password_change_me/POSTGRES_PASSWORD=$$PG_PASS/" .env) && \
		(sed -i "s/REDIS_PASSWORD=redis_secret_password_change_me/REDIS_PASSWORD=$$REDIS_PASS/" .env 2>/dev/null || \
		 sed -i '' "s/REDIS_PASSWORD=redis_secret_password_change_me/REDIS_PASSWORD=$$REDIS_PASS/" .env) && \
		(sed -i "s/POSTGRES_REPL_PASSWORD=repl_secret_password_change_me/POSTGRES_REPL_PASSWORD=$$REPL_PASS/" .env 2>/dev/null || \
		 sed -i '' "s/POSTGRES_REPL_PASSWORD=repl_secret_password_change_me/POSTGRES_REPL_PASSWORD=$$REPL_PASS/" .env) && \
		(sed -i "s/GRAFANA_ADMIN_PASSWORD=grafana_admin_password_change_me/GRAFANA_ADMIN_PASSWORD=$$GRAF_PASS/" .env 2>/dev/null || \
		 sed -i '' "s/GRAFANA_ADMIN_PASSWORD=grafana_admin_password_change_me/GRAFANA_ADMIN_PASSWORD=$$GRAF_PASS/" .env) && \
		(sed -i "s/JWT_SECRET=jwt_secret_key_change_me_must_be_at_least_32_bytes/JWT_SECRET=$$JWT_KEY/" .env 2>/dev/null || \
		 sed -i '' "s/JWT_SECRET=jwt_secret_key_change_me_must_be_at_least_32_bytes/JWT_SECRET=$$JWT_KEY/" .env) && \
		(sed -i "s/CRUISE_QR_SECRET=cruise_qr_secret_change_me_must_be_at_least_32_bytes/CRUISE_QR_SECRET=$$QR_KEY/" .env 2>/dev/null || \
		 sed -i '' "s/CRUISE_QR_SECRET=cruise_qr_secret_change_me_must_be_at_least_32_bytes/CRUISE_QR_SECRET=$$QR_KEY/" .env) && \
		(sed -i "s/BANK_WEBHOOK_SECRET=bank_webhook_secret_change_me_must_be_at_least_32_bytes/BANK_WEBHOOK_SECRET=$$BANK_KEY/" .env 2>/dev/null || \
		 sed -i '' "s/BANK_WEBHOOK_SECRET=bank_webhook_secret_change_me_must_be_at_least_32_bytes/BANK_WEBHOOK_SECRET=$$BANK_KEY/" .env) && \
		(sed -i "s/SEED_ADMIN_PASSWORD=seed_admin_password_change_me/SEED_ADMIN_PASSWORD=$$SEED_PW/" .env 2>/dev/null || \
		 sed -i '' "s/SEED_ADMIN_PASSWORD=seed_admin_password_change_me/SEED_ADMIN_PASSWORD=$$SEED_PW/" .env) && \
		echo "Created .env with mode 0600 and generated secure unique credentials."; \
	else \
		echo ".env already exists."; \
	fi
	@echo "Infrastructure skeleton ready."

check-env: ## Verify that placeholder passwords are not being used in .env
	@if [ ! -f .env ]; then $(MAKE) init; fi
	@if ! grep -q '^BANK_WEBHOOK_SECRET=' .env; then \
		BANK_KEY=$$(openssl rand -hex 32 2>/dev/null || od -vN 32 -An -tx1 /dev/urandom | tr -d ' \n') && \
		printf '\nBANK_WEBHOOK_SECRET=%s\n' "$$BANK_KEY" >> .env && \
		echo "Added generated BANK_WEBHOOK_SECRET to existing .env."; \
	fi
	@if ! grep -q '^SEED_ADMIN_PASSWORD=' .env; then \
		SEED_PW="Cruise@$$(openssl rand -hex 6 2>/dev/null || od -vN 6 -An -tx1 /dev/urandom | tr -d ' \n')" && \
		printf '\nSEED_ADMIN_PASSWORD=%s\n' "$$SEED_PW" >> .env && \
		echo "Added generated SEED_ADMIN_PASSWORD to existing .env."; \
	fi
	@if grep -E 'POSTGRES_PASSWORD=.*change_me|REDIS_PASSWORD=.*change_me|JWT_SECRET=.*change_me|CRUISE_QR_SECRET=.*change_me|BANK_WEBHOOK_SECRET=.*change_me|SEED_ADMIN_PASSWORD=.*change_me' .env >/dev/null 2>&1; then \
		echo "[ERROR] Default placeholder passwords/secrets detected in .env. Please configure secure unique credentials or re-run 'make init' before starting the stack." >&2; \
		exit 1; \
	fi

up: check-env ## Start core infrastructure services (Database & Cache)
	$(COMPOSE) up -d

up-backend: check-env ## Build and start full backend stack (DB + Redis + all 5 API services)
	$(COMPOSE_APP) up -d --build

up-all: check-env ## Build and start full local stack (DB + Redis + 5 APIs + Web + Nginx Proxy)
	$(COMPOSE_ALL) up -d --build

pull-prod: check-env ## Pull pre-built production images from container registry
	$(COMPOSE_PROD) pull

up-prod: check-env ## Pull and start production stack from container registry
	$(COMPOSE_PROD) pull && $(COMPOSE_PROD) up -d

build-backend: check-env ## Build Docker images for all 5 backend services
	$(COMPOSE_APP) build

build-all: check-env ## Build Docker images for all 5 backend services and Cruise-web
	$(COMPOSE_ALL) build

down: ## Stop all active core infrastructure containers
	$(COMPOSE) down

down-backend: ## Stop full backend stack (DB + Redis + all 5 API services)
	$(COMPOSE_APP) down

down-all: ## Stop full local stack (DB + Redis + API + Web + Proxy)
	$(COMPOSE_ALL) down

down-prod: ## Stop production registry stack
	$(COMPOSE_PROD) down

restart: check-env ## Restart all infrastructure containers
	$(COMPOSE) down
	$(COMPOSE) up -d

status: ## Inspect runtime status and health probes of containers
	$(COMPOSE) ps

status-backend: ## Inspect runtime status of full backend stack
	$(COMPOSE_APP) ps

status-all: ## Inspect runtime status of full local stack
	$(COMPOSE_ALL) ps

status-prod: ## Inspect runtime status of production stack
	$(COMPOSE_PROD) ps

logs: ## Follow real-time container log output
	$(COMPOSE) logs -f --tail=100

logs-backend: ## Follow real-time logs of full backend stack
	$(COMPOSE_APP) logs -f --tail=100

logs-all: ## Follow real-time logs of full local stack
	$(COMPOSE_ALL) logs -f --tail=100

logs-prod: ## Follow real-time logs of production stack
	$(COMPOSE_PROD) logs -f --tail=100

clean: ## Stop and remove containers, networks, and orphaned resources
	$(COMPOSE_ALL) down --remove-orphans

prune: ## DANGER: Clean system and purge unused Docker volumes
	docker system prune -f --volumes
