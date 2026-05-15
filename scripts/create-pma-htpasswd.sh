#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
fi

USER_NAME="${PMA_BASIC_AUTH_USER:-pmaadmin}"
PASSWORD="${PMA_BASIC_AUTH_PASSWORD:-}"

if [ -z "${PASSWORD}" ]; then
  echo "PMA_BASIC_AUTH_PASSWORD must be set in .env" >&2
  exit 1
fi

HASH="$(openssl passwd -apr1 "${PASSWORD}")"
printf '%s:%s\n' "${USER_NAME}" "${HASH}" > "${ROOT_DIR}/docker/nginx/htpasswd"
chmod 640 "${ROOT_DIR}/docker/nginx/htpasswd"

echo "Created phpMyAdmin basic-auth file for ${USER_NAME}"

