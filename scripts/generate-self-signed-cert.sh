#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CERT_DIR="${ROOT_DIR}/docker/nginx/certs"
DOMAIN="${MAGENTO_DOMAIN:-test.dyna.com}"

if [ -f "${ROOT_DIR}/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env"
  set +a
  DOMAIN="${MAGENTO_DOMAIN:-test.dyna.com}"
fi

mkdir -p "${CERT_DIR}"

openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 825 \
  -keyout "${CERT_DIR}/${DOMAIN}.key" \
  -out "${CERT_DIR}/${DOMAIN}.crt" \
  -subj "/CN=${DOMAIN}" \
  -addext "subjectAltName=DNS:${DOMAIN}"

chmod 640 "${CERT_DIR}/${DOMAIN}.key"
chmod 644 "${CERT_DIR}/${DOMAIN}.crt"

if [ "${DOMAIN}" != "test.dyna.com" ]; then
  cp "${CERT_DIR}/${DOMAIN}.key" "${CERT_DIR}/test.dyna.com.key"
  cp "${CERT_DIR}/${DOMAIN}.crt" "${CERT_DIR}/test.dyna.com.crt"
fi

echo "Generated self-signed certificate for ${DOMAIN}"

