SHELL := /bin/sh

.PHONY: cert htpasswd build up down logs install permissions magento-shell test-headers

cert:
	./scripts/generate-self-signed-cert.sh

htpasswd:
	./scripts/create-pma-htpasswd.sh

build:
	docker compose build php-fpm
	docker compose build nginx varnish cron

up:
	docker compose up -d

down:
	docker compose down

logs:
	docker compose logs -f --tail=100

install: cert htpasswd build up
	./scripts/install-magento.sh

permissions:
	docker compose exec -u root php-fpm magento-permissions

magento-shell:
	docker compose exec php-fpm bash

test-headers:
	curl -Ik http://test.dyna.com/
	curl -Ik https://test.dyna.com/
