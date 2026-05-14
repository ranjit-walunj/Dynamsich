# Multi-stage Dockerfile for PHP-FPM + Magento 2
# Stage 1: Base PHP-FPM image with extensions
# Stage 2: Add Magento application code

ARG PHP_VERSION=8.3

# =============================================================================
# STAGE 1: Base PHP-FPM with all required extensions
# =============================================================================
FROM php:${PHP_VERSION}-fpm-debian12 AS base

LABEL maintainer="DevOps Team"
LABEL description="Production-grade PHP-FPM for Magento 2"

# Build arguments
ARG UID=1001
ARG GID=1001

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    curl \
    git \
    wget \
    zip \
    unzip \
    libfreetype6-dev \
    libjpeg-dev \
    libpng-dev \
    libxpm-dev \
    libxslt-dev \
    libicu-dev \
    libmcrypt-dev \
    libzip-dev \
    libbz2-dev \
    libgmp-dev \
    libssl-dev \
    libreadline-dev \
    libsodium-dev \
    postgresql-client \
    mariadb-client \
    redis-tools \
    imagemagick \
    libmagickwand-dev \
    graphicsmagick \
    ghostscript \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install PHP extensions
RUN docker-php-ext-configure gd \
    --with-freetype=/usr/include/ \
    --with-jpeg=/usr/include/ \
    && docker-php-ext-install -j$(nproc) \
    bcmath \
    bz2 \
    gd \
    gmp \
    intl \
    opcache \
    pdo \
    pdo_mysql \
    soap \
    xsl \
    zip \
    sockets \
    && docker-php-ext-enable opcache

# Install pecl extensions
RUN pecl install \
    redis \
    imagick \
    && docker-php-ext-enable redis imagick

# Install Composer (globally)
RUN curl -sS https://getcomposer.org/installer | php -- \
    --install-dir=/usr/local/bin \
    --filename=composer \
    && composer self-update --stable

# Configure PHP settings for production
COPY php.ini /usr/local/etc/php/conf.d/99-custom.ini
COPY www.conf /usr/local/etc/php-fpm.d/www.conf

# Create non-root user (test-ssh with group clp)
RUN groupdel clp || true
RUN groupadd -g ${GID} clp
RUN useradd -u ${UID} -g ${GID} -m -s /bin/bash test-ssh

# Create Magento application directory
RUN mkdir -p /var/www/magento && \
    chown -R test-ssh:clp /var/www/magento

# Install health check script
COPY php-fpm-healthcheck /usr/local/bin/php-fpm-healthcheck
RUN chmod +x /usr/local/bin/php-fpm-healthcheck

# Set working directory
WORKDIR /var/www/magento

# Expose PHP-FPM port and health check port
EXPOSE 9000 9001

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=30s \
    CMD php-fpm-healthcheck || exit 1

# Run as non-root user test-ssh:clp
USER test-ssh:clp

# Default command
CMD ["php-fpm"]

# =============================================================================
# STAGE 2: Development image with Xdebug (optional)
# =============================================================================
FROM base AS development

RUN pecl install xdebug && \
    docker-php-ext-enable xdebug

COPY xdebug.ini /usr/local/etc/php/conf.d/xdebug.ini

# =============================================================================
# STAGE 3: Production image (default)
# =============================================================================
FROM base AS production

# Optimize opcache for production
RUN echo "opcache.enable=1" >> /usr/local/etc/php/conf.d/99-custom.ini && \
    echo "opcache.enable_cli=1" >> /usr/local/etc/php/conf.d/99-custom.ini && \
    echo "opcache.memory_consumption=256" >> /usr/local/etc/php/conf.d/99-custom.ini && \
    echo "opcache.interned_strings_buffer=16" >> /usr/local/etc/php/conf.d/99-custom.ini && \
    echo "opcache.max_accelerated_files=20000" >> /usr/local/etc/php/conf.d/99-custom.ini && \
    echo "opcache.revalidate_freq=2" >> /usr/local/etc/php/conf.d/99-custom.ini

USER www-data:www-data

# Set to production stage by default
