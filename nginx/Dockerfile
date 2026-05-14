# Multi-stage Dockerfile for NGINX
# Optimized for Magento 2 with TLS termination

FROM nginx:alpine AS base

LABEL maintainer="DevOps Team"
LABEL description="Production-grade NGINX for Magento 2"

ARG UID=1001
ARG GID=1001

# Install additional tools
RUN apk add --no-cache \
    curl \
    openssl \
    ca-certificates \
    bash

# Create non-root user test-ssh with group clp
RUN addgroup -g ${GID} -S clp 2>/dev/null || true && \
    adduser -u ${UID} -S test-ssh -G clp 2>/dev/null || true

# Remove default configuration
RUN rm -rf /etc/nginx/conf.d/default.conf

# Create required directories
RUN mkdir -p /var/cache/nginx && \
    chown -R test-ssh:clp /var/cache/nginx && \
    mkdir -p /var/run/nginx && \
    chown -R test-ssh:clp /var/run/nginx

# Health check endpoint
RUN echo "server { listen 127.0.0.1:8888; location /health { return 200 'healthy\n'; } }" > /etc/nginx/conf.d/health.conf

# Copy NGINX configurations
COPY conf.d/ /etc/nginx/conf.d/
COPY nginx.conf /etc/nginx/nginx.conf

# Copy certificates (if they exist)
COPY certs/ /etc/nginx/certs/ 2>/dev/null || true

# Set permissions
RUN find /etc/nginx -type d -exec chmod 755 {} \; && \
    find /etc/nginx -type f -exec chmod 644 {} \; && \
    chmod 600 /etc/nginx/certs/*.key 2>/dev/null || true

# Expose ports
EXPOSE 80 443 8080 8888

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=10s \
    CMD curl -f http://localhost:8888/health || exit 1

# Run as non-root
USER test-ssh:clp

# Default command
CMD ["nginx", "-g", "daemon off;"]

# =============================================================================
# Production image
# =============================================================================
FROM base AS production

# Optimize worker processes
RUN sed -i 's/worker_processes auto;/worker_processes 2;/g' /etc/nginx/nginx.conf

USER test-ssh:clp
