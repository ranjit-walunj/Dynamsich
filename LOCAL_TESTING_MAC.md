# Local Testing on macOS

Use this guide to smoke-test the Magento Docker stack on your Mac before deploying it to AWS.

## Requirements

- macOS with Docker Desktop installed and running.
- At least 6 GB memory allocated to Docker Desktop.
- At least 20 GB free disk space.
- Magento Marketplace public/private keys for Composer.

Magento plus MySQL, Elasticsearch, Redis, Varnish, NGINX, and phpMyAdmin is heavy. A Mac can run it for testing, but it will be slower than a normal production-sized server.

## 1. Open the Project

```bash
cd /Users/ranjitwalunj/Ranjit-DevOps/magento2-aws-docker
```

## 2. Configure Local DNS

Add `test.dyna.com` to your Mac hosts file:

```bash
sudo sh -c 'echo "127.0.0.1 test.dyna.com" >> /etc/hosts'
```

If the domain already exists in `/etc/hosts`, remove old entries first so the public IP does not win:

```bash
sudo sed -i '' '/test\.dyna\.com/d' /etc/hosts
sudo sh -c 'echo "127.0.0.1 test.dyna.com" >> /etc/hosts'
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder
```

Check it:

```bash
ping -c 1 test.dyna.com
```

Expected result: it resolves to `127.0.0.1`.

## 3. Create Local Environment File

```bash
cp .env.example .env
```

Edit `.env`:

```bash
vi .env
```

Set real values for these fields:

```text
MAGENTO_PUBLIC_KEY=your_magento_marketplace_public_key
MAGENTO_PRIVATE_KEY=your_magento_marketplace_private_key

MYSQL_PASSWORD=use_a_real_password
MYSQL_ROOT_PASSWORD=use_a_real_root_password
REDIS_PASSWORD=use_a_real_redis_password

MAGENTO_ADMIN_USER=ranjit_admin
MAGENTO_ADMIN_PASSWORD=UseARealStrongPassword123!
MAGENTO_ADMIN_EMAIL=your_email@example.com
MAGENTO_ADMIN_URI=securebackoffice

PMA_BLOWFISH_SECRET=use_a_long_random_32_plus_character_secret
PMA_BASIC_AUTH_USER=pmaadmin
PMA_BASIC_AUTH_PASSWORD=use_a_real_pma_basic_auth_password
```

For local Mac testing, keep:

```text
MAGENTO_DOMAIN=test.dyna.com
HOST_UID=1001
HOST_GID=1001
APP_USER=test-ssh
APP_GROUP=clp
```

## 4. Generate TLS Certificate and phpMyAdmin Password File

```bash
make cert
make htpasswd
```

The browser will show a warning because the certificate is self-signed. That is expected for this assessment.

## 5. Build the Images

```bash
make build
```

If Docker Desktop is not running, start it first.

The cron image extends the local PHP-FPM image, so PHP-FPM must be built first. `make build` handles that order.

## 6. Start the Stack

```bash
docker compose up -d
```

Check containers:

```bash
docker compose ps
```

Useful logs:

```bash
docker compose logs -f php-fpm
docker compose logs -f mysql
docker compose logs -f elasticsearch
```

## 7. Install Magento

Run:

```bash
./scripts/install-magento.sh
```

This step takes time. It downloads Magento via Composer, installs sample data, compiles DI, deploys static content, reindexes, flushes cache, and fixes permissions.

### Without Magento Marketplace Keys

The real Magento install cannot be completed without Adobe Commerce Marketplace Composer keys. For local infrastructure testing only, use the smoke app:

```bash
./scripts/install-local-smoke-app.sh
```

This does not install Magento. It only creates a tiny PHP app inside the Magento volume so you can test Docker networking, NGINX TLS, PHP-FPM, Varnish, static routing, and phpMyAdmin before you get the real keys.

Smoke-test it:

```bash
curl -Ik https://test.dyna.com/
curl -Ik https://test.dyna.com/gear/bags.html
curl -Ik https://test.dyna.com/gear/bags.html
```

The second category-style request should show:

```text
X-Varnish-Cache: HIT
```

## 8. Open the Site

Storefront:

```text
https://test.dyna.com/
```

Admin:

```text
https://test.dyna.com/securebackoffice/
```

phpMyAdmin:

```text
https://test.dyna.com/pma/
```

phpMyAdmin first asks for NGINX basic auth from `.env`, then the MySQL login.

## 9. Run Local Acceptance Checks

HTTP redirects to HTTPS:

```bash
curl -I http://test.dyna.com/
```

Expected:

```text
HTTP/1.1 301 Moved Permanently
Location: https://test.dyna.com/
```

HTTPS responds:

```bash
curl -Ik https://test.dyna.com/
```

Check Varnish cache on a category page:

```bash
curl -Ik https://test.dyna.com/gear/bags.html
curl -Ik https://test.dyna.com/gear/bags.html
```

Expected on the second request:

```text
X-Varnish-Cache: HIT
X-Magento-Cache-Debug: HIT
```

Check app user:

```bash
docker compose exec php-fpm whoami
docker compose exec php-fpm id
```

Expected:

```text
test-ssh
```

and group `clp` in the `id` output.

Check Redis DBs:

```bash
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 0 keys '*'
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 1 keys '*'
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" -n 2 keys '*'
```

If your shell does not have `REDIS_PASSWORD`, load it first:

```bash
set -a
source .env
set +a
```

## 10. Test Persistence

Stop and start without deleting volumes:

```bash
docker compose down
docker compose up -d
```

The Magento database, media, generated files, Redis data, and Elasticsearch data should remain.

Do not run `docker compose down -v` unless you want to erase local data.

## Common Fixes

If port 80 or 443 is already used:

```bash
sudo lsof -i :80
sudo lsof -i :443
```

Stop the conflicting local service, or temporarily change the Compose ports.

If Elasticsearch fails:

```bash
docker compose logs elasticsearch
```

Increase Docker Desktop memory to at least 6 GB.

If Magento install fails because of credentials:

```bash
docker compose exec php-fpm composer config --global --list --auth
```

Confirm your Magento Marketplace keys are correct.

If you need a clean retry:

```bash
docker compose down -v
make cert
make htpasswd
make build
docker compose up -d
./scripts/install-magento.sh
```

This deletes all local Magento, database, Redis, and Elasticsearch data.
