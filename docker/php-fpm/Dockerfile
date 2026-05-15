FROM composer:2.7.9 AS composer-bin

FROM php:8.3.8-fpm-bookworm AS runtime

ARG HOST_UID=1001
ARG HOST_GID=1001
ARG APP_USER=test-ssh
ARG APP_GROUP=clp

ENV COMPOSER_HOME=/tmp/composer \
    MAGENTO_ROOT=/var/www/magento \
    PHP_MEMORY_LIMIT=768M

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       bash \
       curl \
       default-mysql-client \
       gettext-base \
       git \
       gosu \
       libfcgi-bin \
       libfreetype6-dev \
       libicu-dev \
       libjpeg62-turbo-dev \
       libpng-dev \
       libwebp-dev \
       libxml2-dev \
       libxslt1-dev \
       libzip-dev \
       procps \
       unzip \
       zlib1g-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j"$(nproc)" \
       bcmath \
       gd \
       intl \
       opcache \
       pdo_mysql \
       soap \
       sockets \
       xsl \
       zip \
    && pecl install redis-6.0.2 \
    && docker-php-ext-enable redis \
    && groupadd -g "${HOST_GID}" "${APP_GROUP}" \
    && useradd -u "${HOST_UID}" -g "${HOST_GID}" -m -s /bin/bash "${APP_USER}" \
    && mkdir -p "${MAGENTO_ROOT}" /usr/local/etc/php-fpm.d /var/log/php-fpm /tmp/composer \
    && chown -R "${APP_USER}:${APP_GROUP}" "${MAGENTO_ROOT}" /var/log/php-fpm /tmp/composer \
    && rm -f /usr/local/etc/php-fpm.d/docker.conf /usr/local/etc/php-fpm.d/www.conf /usr/local/etc/php-fpm.d/www.conf.default /usr/local/etc/php-fpm.d/zz-docker.conf \
    && rm -rf /var/lib/apt/lists/*

COPY --from=composer-bin /usr/bin/composer /usr/local/bin/composer
COPY docker/php-fpm/php.ini /usr/local/etc/php/conf.d/zz-magento.ini
COPY docker/php-fpm/www.conf /usr/local/etc/php-fpm.d/zz-magento.conf
COPY docker/php-fpm/php-fpm-healthcheck /usr/local/bin/php-fpm-healthcheck
COPY docker/php-fpm/magento-entrypoint /usr/local/bin/magento-entrypoint
COPY docker/php-fpm/magento-permissions /usr/local/bin/magento-permissions

RUN chmod +x /usr/local/bin/php-fpm-healthcheck /usr/local/bin/magento-entrypoint /usr/local/bin/magento-permissions \
    && chown "${APP_USER}:${APP_GROUP}" /usr/local/etc/php/conf.d/zz-magento.ini /usr/local/etc/php-fpm.d/zz-magento.conf

WORKDIR /var/www/magento
USER test-ssh
ENTRYPOINT ["magento-entrypoint"]
CMD ["php-fpm", "-F"]
