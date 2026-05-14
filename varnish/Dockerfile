# Dockerfile for Varnish 7.x
FROM varnish:7-alpine

LABEL maintainer="DevOps Team"
LABEL description="Varnish HTTP caching layer for Magento 2"

# Install additional tools
RUN apk add --no-cache curl

# Copy Varnish configuration
COPY default.vcl /etc/varnish/default.vcl

# Health check
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=10s \
    CMD varnishstat -1 | grep -q "MAIN" || exit 1

# Expose port
EXPOSE 6081

# Default command with cache size
CMD ["varnishd", "-f", "/etc/varnish/default.vcl", "-s", "malloc,128m", "-a", "0.0.0.0:6081"]
