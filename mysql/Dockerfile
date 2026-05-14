# Dockerfile for MySQL 8.0
FROM mysql:8.0-debian

LABEL maintainer="DevOps Team"
LABEL description="MySQL database for Magento 2"

# Copy MySQL configuration
COPY my.cnf /etc/mysql/conf.d/99-custom.cnf

# Initialize script
COPY init.sql /docker-entrypoint-initdb.d/01-init.sql

# Expose port
EXPOSE 3306

# Health check is handled by docker-compose
