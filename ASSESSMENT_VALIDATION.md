# Assessment Requirement Validation

This file maps the technical assessment requirements to the repository implementation and the validation evidence.

Status legend:

- `Implemented`: Artifact exists in the repo and is wired into the stack.
- `Locally validated`: Tested on local Docker Desktop.
- `Requires AWS`: Must be completed on the EC2 instance.
- `Requires Magento keys`: Needs real Adobe Commerce Marketplace Composer keys.
- `Gap`: Not yet complete.

## Current Summary

The Docker architecture, custom images, service split, TLS edge, phpMyAdmin protection, internal Docker networking, Redis/MySQL/Elasticsearch/Varnish/NGINX/PHP-FPM containers, cron sidecar, host bootstrap script, and documentation are implemented.

Local testing without Adobe Marketplace keys was validated using a temporary smoke app. This confirms the infrastructure path, but it is not a substitute for the final Magento install.

The final assessment still requires:

- Real Magento Open Source install via Composer.
- Magento Sample Data install.
- Magento admin login validation.
- Magento Redis/env.php validation from real `app/etc/env.php`.
- Magento-generated Varnish VCL replacement if you choose to export it from Admin.
- AWS EC2 deployment details in README.
- Live demo on `test.dyna.com`.

## Requirement Matrix

| Requirement | Repo Artifact | Validation | Status |
| --- | --- | --- | --- |
| Single AWS Free Tier EC2 instance | [README.md](README.md), [scripts/bootstrap-host.sh](scripts/bootstrap-host.sh) | Must run on Debian EC2 | Requires AWS |
| Debian 11/12 host bootstrap | [scripts/bootstrap-host.sh](scripts/bootstrap-host.sh) | Installs Docker, Compose plugin, swap, UFW, user/group | Implemented, Requires AWS |
| Security group only needed public ports | [README.md](README.md) | Documents 22, 80, 443 only | Implemented, Requires AWS |
| SSH key-based access, password disabled | [scripts/bootstrap-host.sh](scripts/bootstrap-host.sh) | Updates sshd config | Implemented, Requires AWS |
| Host user `test-ssh`, group `clp` | [scripts/bootstrap-host.sh](scripts/bootstrap-host.sh), Dockerfiles | UID/GID build args map containers to host user | Implemented |
| Docker Compose v2 stack | [docker-compose.yml](docker-compose.yml) | `docker compose up -d` locally starts services | Locally validated |
| One service per container | [docker-compose.yml](docker-compose.yml) | Separate services: nginx, varnish, php-fpm, mysql, elasticsearch, redis, phpmyadmin, cron | Implemented |
| Custom PHP-FPM/Magento image | [docker/php-fpm/Dockerfile](docker/php-fpm/Dockerfile) | Built locally as `magento2-php-fpm:8.3` | Locally validated |
| Custom NGINX image | [docker/nginx/Dockerfile](docker/nginx/Dockerfile) | Built locally as `magento2-nginx:1.27.4` | Locally validated |
| Custom Varnish image | [docker/varnish/Dockerfile](docker/varnish/Dockerfile) | Built locally as `magento2-varnish:7.5` | Locally validated |
| Custom cron image | [docker/cron/Dockerfile](docker/cron/Dockerfile) | Built locally as `magento2-cron:8.3` | Locally validated |
| No all-in-one Magento image | [docker-compose.yml](docker-compose.yml) | No Bitnami/Markoshust Magento images used | Implemented |
| Explicit/pinned image tags | [docker-compose.yml](docker-compose.yml), Dockerfiles | Uses explicit tags, no `:latest` | Implemented |
| Non-root app containers | PHP/NGINX/cron Dockerfiles | `php-fpm` and `cron` run as `test-ssh`; NGINX runs as `test-ssh` | Locally validated for PHP-FPM |
| Externalized config | [.env.example](.env.example), [docker-compose.yml](docker-compose.yml) | Secrets expected in `.env`; `.env` ignored | Implemented |
| No committed secrets | [.gitignore](.gitignore) | `.env`, certs, htpasswd, local password file ignored | Implemented |
| Named persistent volumes | [docker-compose.yml](docker-compose.yml) | MySQL, Elasticsearch, Redis, Magento app/media/static/var/generated volumes defined | Implemented |
| Internal service network | [docker-compose.yml](docker-compose.yml) | `internal` network is marked `internal: true`; PHP-FPM/cron also use an egress-only bridge for Composer downloads; only NGINX publishes ports | Implemented |
| NGINX publishes only 80/443 | [docker-compose.yml](docker-compose.yml) | Local Compose shows `0.0.0.0:80` and `0.0.0.0:443` only | Locally validated |
| HTTP to HTTPS redirect | [docker/nginx/conf.d/test.dyna.com.conf](docker/nginx/conf.d/test.dyna.com.conf) | `curl -I http://test.dyna.com/` should return 301 | Implemented |
| Self-signed cert with SAN | [scripts/generate-self-signed-cert.sh](scripts/generate-self-signed-cert.sh) | `make cert` generated local cert | Locally validated |
| TLS 1.2/1.3 and HTTP/2 | [docker/nginx/conf.d/test.dyna.com.conf](docker/nginx/conf.d/test.dyna.com.conf) | Config includes TLS protocols/ciphers and HTTP/2 | Implemented |
| phpMyAdmin behind HTTPS path | [docker-compose.yml](docker-compose.yml), NGINX config | `/pma/` reverse proxies to phpMyAdmin | Implemented |
| phpMyAdmin protected | [scripts/create-pma-htpasswd.sh](scripts/create-pma-htpasswd.sh), NGINX config | NGINX basic auth configured for `/pma/` | Implemented |
| phpMyAdmin internal MySQL access | [docker-compose.yml](docker-compose.yml) | phpMyAdmin only on internal network, `PMA_HOST=mysql` | Implemented |
| Varnish 7.x in front of PHP path | [docker-compose.yml](docker-compose.yml), [docker/varnish/default.vcl](docker/varnish/default.vcl) | Local smoke route showed `X-Varnish-Cache: HIT` on second request | Locally validated |
| Redis 8.x container | [docker-compose.yml](docker-compose.yml) | Uses `redis:8.0.1-alpine` | Implemented |
| Redis logical DBs for cache/page/session | [.env.example](.env.example), [scripts/install-magento.sh](scripts/install-magento.sh) | DB 0, 1, 2 configured in install flags | Implemented, Requires Magento keys |
| MySQL 8.0 container | [docker-compose.yml](docker-compose.yml) | Uses `mysql:8.0.37`; local container healthy | Locally validated |
| Elasticsearch 7.17 container | [docker-compose.yml](docker-compose.yml) | Uses `elasticsearch:7.17.23`; local container healthy | Locally validated |
| PHP 8.3 with PHP-FPM | [docker/php-fpm/Dockerfile](docker/php-fpm/Dockerfile) | Local PHP-FPM container healthy | Locally validated |
| Dedicated PHP-FPM pool | [docker/php-fpm/www.conf](docker/php-fpm/www.conf) | Pool is `[magento]`, listens on 9000, runs as `test-ssh:clp` | Implemented |
| PHP-FPM tuning documented | [README.md](README.md), [docker/php-fpm/www.conf](docker/php-fpm/www.conf) | `pm.max_children=4` etc. documented | Implemented |
| NGINX fastcgi to only PHP pool | NGINX config + PHP-FPM config | NGINX passes FastCGI to `php-fpm:9000` | Implemented |
| Magento via Composer | [scripts/install-magento.sh](scripts/install-magento.sh) | Magento 2.4.7-p4 downloaded and installed via Composer locally | Locally validated |
| Magento Sample Data | [scripts/install-magento.sh](scripts/install-magento.sh) | Sample data modules downloaded and setup completed locally | Locally validated |
| Magento base URL HTTPS | [scripts/install-magento.sh](scripts/install-magento.sh) | Install flags set secure/unsecure base URLs to `https://test.dyna.com/` | Requires Magento keys |
| Custom Magento admin URL | [.env.example](.env.example), install script | `MAGENTO_ADMIN_URI=secure-backoffice` | Requires Magento keys |
| Magento cron groups | [docker/cron/magento-cron-loop](docker/cron/magento-cron-loop) | Runs `default`, `index`, `consumers` groups | Implemented, Requires Magento keys |
| Magento file permissions | [docker/php-fpm/magento-permissions](docker/php-fpm/magento-permissions) | Applies ownership and permission model | Implemented |
| Real Magento `env.php` Redis fragments | [docs/env-redacted-fragment.md](docs/env-redacted-fragment.md) | Documented expected redacted fragments | Requires Magento keys |
| Varnish HIT/MISS on Magento category page | Varnish config | Real Magento `/gear/bags.html` returned MISS then HIT locally | Locally validated |
| HTTPS everywhere in Magento | NGINX config + install flags | Requires real Magento pages/browser check | Requires Magento keys |
| No mixed content | Browser devtools on real Magento pages | Not possible until Magento install | Requires Magento keys |
| CI build and scan bonus | [.github/workflows/ci.yml](.github/workflows/ci.yml) | Compose config/build and Trivy scan workflow present | Implemented |

## Local Validation Already Performed

Docker Desktop local stack was started successfully after image fixes.

Confirmed running/healthy services:

```text
mysql: healthy
redis: healthy
elasticsearch: healthy
nginx: healthy
php-fpm: healthy
varnish: healthy
phpmyadmin: running
cron: running
```

Smoke app validation from inside the NGINX container:

```bash
docker compose exec -T nginx curl -kI https://localhost/
docker compose exec -T nginx curl -kI https://localhost/gear/bags.html
docker compose exec -T nginx curl -kI https://localhost/gear/bags.html
```

Observed on the second category-style request:

```text
HTTP/2 200
X-Varnish-Cache: HIT
X-Magento-Cache-Debug: HIT
```

PHP-FPM user validation command:

```bash
docker compose exec php-fpm whoami
docker compose exec php-fpm id
```

Expected:

```text
test-ssh
```

and group `clp` in the `id` output.

## Important Caveat

The local smoke app is only for infrastructure testing without Adobe keys. It does not satisfy the Magento application requirements by itself.

For the final assignment submission, obtain real Adobe Commerce Marketplace keys and run:

```bash
./scripts/install-magento.sh
```

Then validate:

```bash
curl -I http://test.dyna.com/
curl -Ik https://test.dyna.com/
curl -Ik https://test.dyna.com/gear/bags.html
curl -Ik https://test.dyna.com/gear/bags.html
docker compose exec php-fpm whoami
docker compose exec php-fpm id
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 0 keys '*'
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 1 keys '*'
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 2 keys '*'
```

## Final Submission Checklist

Before sending the repo/demo:

- Add real AWS AMI ID, instance type, region, Elastic IP, and hosts-file line to [README.md](README.md).
- Run real Magento Composer install with Marketplace keys.
- Confirm Magento storefront loads with sample data.
- Confirm admin login works at the custom URL.
- Confirm phpMyAdmin loads at `/pma/` only after basic auth.
- Confirm second category request returns Varnish `HIT`.
- Confirm Redis keys exist in DBs 0, 1, and 2.
- Confirm `docker compose down && docker compose up -d` preserves data.
- Send admin/phpMyAdmin credentials out-of-band, not in Git.
