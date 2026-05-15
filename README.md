# Magento 2 on AWS - Dockerised Stack

Production-style Magento 2 Open Source stack for the Senior DevOps Engineer technical assessment. The target runtime is one AWS Free Tier Debian EC2 instance with Docker Compose.

## Architecture

```mermaid
flowchart LR
    reviewer[Reviewer Browser] -->|80 redirect / 443 TLS| nginx[nginx: TLS, HTTP/2, reverse proxy]
    nginx -->|cacheable requests| varnish[Varnish 7.x]
    varnish -->|backend HTTP :8080| nginx
    nginx -->|FastCGI :9000| php[PHP-FPM Magento]
    php --> mysql[(MySQL 8.0)]
    php --> redis[(Redis 8 DB 0/1/2)]
    php --> es[(Elasticsearch 7.17)]
    cron[Cron sidecar] --> php
    nginx -->|/pma/ basic auth| pma[phpMyAdmin]
    pma --> mysql
```

Only `nginx` publishes host ports. All other services are on the internal Docker network.

## AWS Target

Record the actual values after provisioning:

| Item | Value |
| --- | --- |
| Region | `ap-south-1` or chosen Free Tier region |
| AMI | Debian 12 Bookworm AMI ID: `fill after launch` |
| Instance | `t2.micro` or `t3.micro`, Free Tier eligible |
| EBS | `gp3`, 20-30 GB |
| Elastic IP | `fill after allocation` |

Security group:

| Port | Source | Reason |
| --- | --- | --- |
| 22/tcp | Your IP only | Key-based SSH administration |
| 80/tcp | 0.0.0.0/0 | HTTP to HTTPS redirect acceptance test |
| 443/tcp | 0.0.0.0/0 | Magento, admin, and phpMyAdmin over HTTPS |

Reviewer hosts-file entry:

```text
<ELASTIC_IP> test.dyna.com
```

## Quick Start

On the Debian EC2 host:

```bash
sudo ./scripts/bootstrap-host.sh
```

Log out and back in as `test-ssh`, clone the repo, then:

```bash
cp .env.example .env
vi .env
make install
```

`make install` is the single bootstrap workflow. It generates the self-signed certificate, creates phpMyAdmin basic auth, builds the PHP-FPM image first and then dependent images, starts containers, installs Magento via Composer, deploys sample data, runs compile/static deploy/reindex, and fixes permissions.

## Required Secrets

Do not commit `.env`. Fill in at least:

- `MAGENTO_PUBLIC_KEY` and `MAGENTO_PRIVATE_KEY` from Adobe Commerce Marketplace.
- MySQL, Redis, Magento admin, and phpMyAdmin basic-auth passwords.
- `PMA_BLOWFISH_SECRET` with a long random value.

Admin credentials and phpMyAdmin credentials must be sent to the reviewer out-of-band.

## Access

- Storefront: `https://test.dyna.com/`
- Admin: `https://test.dyna.com/${MAGENTO_ADMIN_URI}/`
- phpMyAdmin: `https://test.dyna.com/pma/`, protected by NGINX basic auth before phpMyAdmin loads.

Self-signed certificate command used by `scripts/generate-self-signed-cert.sh`:

```bash
openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 825 \
  -keyout docker/nginx/certs/test.dyna.com.key \
  -out docker/nginx/certs/test.dyna.com.crt \
  -subj "/CN=test.dyna.com" \
  -addext "subjectAltName=DNS:test.dyna.com"
```

## Container Design

- `php-fpm`: custom PHP 8.3 image, Composer copied from a pinned Composer image, Magento PHP extensions installed, FPM pool named `magento`.
- `cron`: separate sidecar built from the PHP image, runs Magento `default`, `index`, and `consumers` cron groups once per minute.
- `nginx`: custom NGINX image, runs as `test-ssh`, terminates TLS, redirects HTTP to HTTPS, protects `/pma/`, and exposes an internal HTTP listener for Varnish backend traffic.
- `varnish`: custom Varnish 7.5 image with committed Magento-oriented VCL.
- `mysql`, `redis`, `elasticsearch`, `phpmyadmin`: pinned upstream images with named volumes and internal networking.

No application secrets are baked into images.

## Resource Tuning

This is intentionally small for `t2.micro`/`t3.micro`:

- Host swap: `2G`, created by `bootstrap-host.sh`.
- Elasticsearch heap: `192m` via `ES_JAVA_OPTS`.
- MySQL buffer pool: `128M`, max connections `40`, performance schema off.
- PHP-FPM: dynamic pool, default `pm.max_children=4`, `start_servers=1`, `min_spare=1`, `max_spare=2`.
- Varnish storage: `malloc,96m`.
- Redis maxmemory: `96mb`, `allkeys-lru`.

This is not high-throughput sizing; it is a constrained demo profile that preserves enough memory for all required services.

## Persistence

Named volumes persist:

- `mysql_data`
- `elasticsearch_data`
- `redis_data`
- `magento_app`
- `magento_media`
- `magento_static`
- `magento_var`
- `magento_generated`

Validation:

```bash
docker compose down
docker compose up -d
```

The database, media, generated assets, and Redis-backed sessions remain because volumes are not removed. Do not use `docker compose down -v` unless tearing down the demo.

## Ownership and Permissions

The host bootstrap creates `test-ssh:clp`. Docker builds use the same `HOST_UID` and `HOST_GID`, so ownership maps cleanly between host and containers.

Permission model:

- Files: `640`
- Directories: `750`
- Writable paths: `var/`, `pub/static`, `pub/media`, `generated/`, `app/etc`

Run after rebuilds or restores:

```bash
make permissions
```

The PHP image also runs a best-effort permission check on startup.

## Magento Configuration Notes

Magento is installed via Composer:

```bash
composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition="${MAGENTO_VERSION}" .
php bin/magento sampledata:deploy
```

Redis logical DBs:

- DB `0`: default cache
- DB `1`: full-page cache metadata
- DB `2`: sessions

Redacted `app/etc/env.php` fragments are in [docs/env-redacted-fragment.md](docs/env-redacted-fragment.md).

## Acceptance Commands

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

Expected:

- HTTP returns `301` to `https://test.dyna.com/`.
- Second category request shows `X-Varnish-Cache: HIT` and `X-Magento-Cache-Debug: HIT`.
- `whoami` returns `test-ssh`; `id` includes group `clp`.

## Known Limitations

- A single Free Tier instance is a constrained demo, not a production HA topology.
- The committed VCL is Magento-oriented and interview-defensible, but on a live build you can regenerate VCL from Magento Admin and replace `docker/varnish/default.vcl`.
- TLS uses a self-signed certificate as required; reviewers must trust it or use `curl -k`.
- If `MAGENTO_ADMIN_URI` is changed from `securebackoffice`, update the Varnish pass rule for that path.

## Submission & Timeline
- You have 7 calendar days from receipt of this brief to submit.
- Send the repository URL and the public IP / hostname of your EC2 instance to the recruiter at least 24 hours before your scheduled interview.
- Send admin and phpMyAdmin credentials over the secure channel provided by the recruiter — never commit them to the repo.
- Tear-down: keep the EC2 instance running until 48 hours after the interview, then destroy all AWS resources to avoid charges.
