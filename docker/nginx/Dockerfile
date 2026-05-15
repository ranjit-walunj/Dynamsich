FROM nginx:1.27.4-bookworm

ARG HOST_UID=1001
ARG HOST_GID=1001
ARG APP_USER=test-ssh
ARG APP_GROUP=clp

RUN apt-get update \
    && apt-get install -y --no-install-recommends apache2-utils curl libcap2-bin \
    && groupadd -g "${HOST_GID}" "${APP_GROUP}" \
    && useradd -u "${HOST_UID}" -g "${HOST_GID}" -m -s /usr/sbin/nologin "${APP_USER}" \
    && setcap 'cap_net_bind_service=+ep' /usr/sbin/nginx \
    && mkdir -p /var/cache/nginx /var/run/nginx /tmp/nginx \
    && chown -R "${APP_USER}:${APP_GROUP}" /var/cache/nginx /var/run/nginx /tmp/nginx /var/log/nginx /etc/nginx \
    && rm -rf /var/lib/apt/lists/*

COPY docker/nginx/nginx.conf /etc/nginx/nginx.conf

USER test-ssh
STOPSIGNAL SIGQUIT
CMD ["nginx", "-g", "daemon off;"]

