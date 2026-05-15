#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

if [ ! -f .env ]; then
  echo "Copy .env.example to .env and fill in secrets first." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

required_vars="MAGENTO_PUBLIC_KEY MAGENTO_PRIVATE_KEY MYSQL_DATABASE MYSQL_USER MYSQL_PASSWORD REDIS_PASSWORD MAGENTO_ADMIN_USER MAGENTO_ADMIN_PASSWORD MAGENTO_ADMIN_EMAIL"
for var in ${required_vars}; do
  if [ -z "${!var:-}" ] || [[ "${!var}" == replace_with_* ]] || [[ "${!var}" == change_me* ]]; then
    echo "${var} must be set to a real value in .env" >&2
    exit 1
  fi
done

docker compose exec -T -u root php-fpm bash -lc 'mkdir -p /var/www/magento /var/www/magento/var /var/www/magento/pub/media /var/www/magento/pub/static /var/www/magento/generated && chown -R test-ssh:clp /var/www/magento'

if ! docker compose exec -T php-fpm test -x bin/magento; then
  docker compose exec -T -u root php-fpm bash -lc '
    set -euo pipefail
    find /var/www/magento -mindepth 1 \
      \( -path /var/www/magento/var -o -path /var/www/magento/generated -o -path /var/www/magento/pub \) -prune \
      -o -exec rm -rf {} +
    mkdir -p /var/www/magento/pub
    find /var/www/magento/pub -mindepth 1 \
      \( -path /var/www/magento/pub/media -o -path /var/www/magento/pub/static \) -prune \
      -o -exec rm -rf {} +
    for path in /var/www/magento/var /var/www/magento/generated /var/www/magento/pub/media /var/www/magento/pub/static; do
      mkdir -p "$path"
      find "$path" -mindepth 1 -exec rm -rf {} +
    done
    rm -rf /tmp/magento-project
  '
  docker compose exec -T -u root php-fpm bash -lc 'chown -R test-ssh:clp /var/www/magento'
  docker compose exec -T php-fpm bash -lc "composer config --global http-basic.repo.magento.com '${MAGENTO_PUBLIC_KEY}' '${MAGENTO_PRIVATE_KEY}'"
  docker compose exec -T php-fpm bash -lc "composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition='${MAGENTO_VERSION:-2.4.7-p4}' /tmp/magento-project"
  docker compose exec -T php-fpm bash -lc "cp -a /tmp/magento-project/. /var/www/magento/"
  docker compose exec -T -u root php-fpm bash -lc 'chown -R test-ssh:clp /var/www/magento'
  docker compose exec -T php-fpm bash -lc "php bin/magento sampledata:deploy"
fi

if ! docker compose exec -T php-fpm test -f app/etc/env.php; then
  install_flags=(
    "--base-url=https://${MAGENTO_DOMAIN}/"
    "--base-url-secure=https://${MAGENTO_DOMAIN}/"
    "--use-secure=1"
    "--use-secure-admin=1"
    "--use-rewrites=1"
    "--backend-frontname=${MAGENTO_ADMIN_URI}"
    "--db-host=mysql"
    "--db-name=${MYSQL_DATABASE}"
    "--db-user=${MYSQL_USER}"
    "--db-password=${MYSQL_PASSWORD}"
    "--admin-firstname=${MAGENTO_ADMIN_FIRSTNAME:-Ranjit}"
    "--admin-lastname=${MAGENTO_ADMIN_LASTNAME:-Walunj}"
    "--admin-email=${MAGENTO_ADMIN_EMAIL}"
    "--admin-user=${MAGENTO_ADMIN_USER}"
    "--admin-password=${MAGENTO_ADMIN_PASSWORD}"
    "--language=en_US"
    "--currency=USD"
    "--timezone=UTC"
    "--search-engine=elasticsearch7"
    "--elasticsearch-host=elasticsearch"
    "--elasticsearch-port=9200"
    "--cache-backend=redis"
    "--cache-backend-redis-server=redis"
    "--cache-backend-redis-db=${REDIS_CACHE_DB:-0}"
    "--cache-backend-redis-password=${REDIS_PASSWORD}"
    "--page-cache=redis"
    "--page-cache-redis-server=redis"
    "--page-cache-redis-db=${REDIS_PAGE_CACHE_DB:-1}"
    "--page-cache-redis-password=${REDIS_PASSWORD}"
    "--session-save=redis"
    "--session-save-redis-host=redis"
    "--session-save-redis-log-level=3"
    "--session-save-redis-db=${REDIS_SESSION_DB:-2}"
    "--session-save-redis-password=${REDIS_PASSWORD}"
    "--http-cache-hosts=varnish:80"
    "--cleanup-database"
  )

  if [ -n "${MAGENTO_CRYPT_KEY:-}" ]; then
    install_flags+=("--key=${MAGENTO_CRYPT_KEY}")
  fi

  printf '%q ' "${install_flags[@]}" > /tmp/magento-install-flags
  docker cp /tmp/magento-install-flags "$(docker compose ps -q php-fpm)":/tmp/magento-install-flags
  docker compose exec -T php-fpm bash -lc 'php bin/magento setup:install $(cat /tmp/magento-install-flags)'
else
  echo "Magento is already installed; skipping setup:install."
fi

docker compose exec -T php-fpm bash -lc 'php bin/magento config:set system/full_page_cache/caching_application 2'
docker compose exec -T php-fpm bash -lc 'php bin/magento setup:di:compile'
docker compose exec -T php-fpm bash -lc 'php bin/magento setup:static-content:deploy -f en_US'
docker compose exec -T php-fpm bash -lc 'php bin/magento indexer:reindex'
docker compose exec -T php-fpm bash -lc 'php bin/magento cache:flush'
docker compose exec -T -u root php-fpm magento-permissions

echo "Magento install complete: https://${MAGENTO_DOMAIN}/"
echo "Admin URL: https://${MAGENTO_DOMAIN}/${MAGENTO_ADMIN_URI}/"
