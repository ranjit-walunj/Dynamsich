# PROJECT STRUCTURE & FILE GUIDE

## Overview

This document provides a complete guide to all files and directories in the Magento 2 Docker Stack project.

---

## Directory Structure

```
/Users/ranjitwalunj/Ranjit-DevOps/Dynamsich/
├── README.md                              # Main documentation (5000+ lines)
├── DEPLOYMENT_CHECKLIST.md                # Step-by-step deployment checklist
├── .env.example                           # Environment template (copy to .env)
├── .env                                   # Local secrets (GITIGNORED)
├── .gitignore                             # Git exclusions
├── .dockerignore                          # Docker build exclusions
├── docker-compose.yml                     # Docker Compose service definitions
│
├── scripts/
│   ├── deploy.sh                          # Automated full-stack deployment
│   ├── backup.sh                          # Database & data backup utility
│   ├── healthcheck.sh                     # Service health validation
│   └── restore.sh                         # Backup restoration utility
│
├── nginx/
│   ├── Dockerfile                         # Multi-stage NGINX build
│   ├── nginx.conf                         # Main NGINX configuration
│   ├── certs/
│   │   ├── test.dyna.com.crt             # Self-signed certificate
│   │   └── test.dyna.com.key             # Private key (600 perms)
│   └── conf.d/
│       ├── magento.conf                   # Magento app configuration
│       ├── ssl.conf                       # SSL/TLS & HTTPS redirect
│       └── phpmyadmin.conf                # phpMyAdmin reverse proxy
│
├── php-fpm/
│   ├── Dockerfile                         # Multi-stage PHP-FPM build
│   ├── php.ini                            # PHP configuration (tuned for 1GB)
│   ├── www.conf                           # PHP-FPM pool configuration
│   ├── php-fpm-healthcheck                # Health check script
│   └── xdebug.ini                         # Xdebug config (for dev)
│
├── mysql/
│   ├── Dockerfile                         # MySQL 8.0 image
│   ├── my.cnf                             # MySQL configuration (tuned)
│   └── init.sql                           # Database initialization script
│
├── varnish/
│   ├── Dockerfile                         # Varnish 7.x build
│   └── default.vcl                        # Varnish cache policy
│
├── redis/
│   ├── Dockerfile                         # Redis 8.x build
│   └── redis.conf                         # Redis configuration
│
├── cron/
│   └── crontab                            # Magento scheduled jobs
│
├── data/                                  # Persistent data volumes
│   ├── mysql/                             # Database files
│   ├── elasticsearch/                     # Search indices
│   ├── redis/                             # Session/cache store
│   └── magento/
│       ├── media/                         # User uploads (volumes)
│       ├── static/                        # Compiled static files
│       └── var/                           # Logs, cache, reports
│
├── magento/                               # Application code (Magento 2)
│   ├── app/                               # Magento app code
│   ├── bin/                               # CLI tools
│   ├── pub/                               # Public files (static, media)
│   ├── var/                               # Runtime data
│   ├── vendor/                            # Composer dependencies
│   └── ...                                # Additional M2 directories
│
└── backups/                               # Automated backup storage
    ├── mysql_YYYYMMDD_HHMMSS.sql.gz      # Database dumps
    ├── media_YYYYMMDD_HHMMSS.tar.gz      # Media file backups
    ├── elasticsearch_YYYYMMDD_HHMMSS.gz  # Search indices
    ├── redis_YYYYMMDD_HHMMSS.rdb         # Session/cache backups
    └── manifest_YYYYMMDD_HHMMSS.txt      # Backup metadata
```

---

## File Descriptions

### Core Configuration

| File | Purpose | Key Points |
|------|---------|-----------|
| `docker-compose.yml` | Service orchestration | 8 services, named volumes, health checks |
| `.env.example` | Configuration template | Copy to `.env` before deployment |
| `.env` | Local secrets (GITIGNORED) | Never commit; use OpenSSL for passwords |
| `.gitignore` | Git exclusions | Excludes `.env`, certificates, data/ |
| `.dockerignore` | Docker build exclusions | Excludes .git, __pycache__, node_modules |

### Documentation

| File | Purpose | Size |
|------|---------|------|
| `README.md` | Complete setup guide | 5000+ lines |
| `DEPLOYMENT_CHECKLIST.md` | Step-by-step validation | 500+ checkpoints |
| `PROJECT_STRUCTURE.md` | This file | Reference guide |

### Deployment Automation

| Script | Function | Usage |
|--------|----------|-------|
| `scripts/deploy.sh` | Full-stack deployment | `./scripts/deploy.sh` |
| `scripts/backup.sh` | Database backup utility | `./scripts/backup.sh` |
| `scripts/restore.sh` | Backup restoration | `./scripts/restore.sh <file>` |
| `scripts/healthcheck.sh` | Service health check | `./scripts/healthcheck.sh` |

---

## Service-Specific Files

### NGINX (Reverse Proxy & Web Server)

```
nginx/
├── Dockerfile
│   ├── FROM nginx:alpine (base)
│   ├── Multi-stage for production
│   ├── Non-root user (UID 1001)
│   └── Health check enabled
├── nginx.conf
│   ├── Worker processes: 2
│   ├── Worker connections: 1024
│   ├── Gzip compression enabled
│   └── Rate limiting configured
└── conf.d/
    ├── magento.conf (main app block)
    │   ├── PHP-FPM integration
    │   ├── Static file caching
    │   └── Rewrite rules
    ├── ssl.conf (HTTPS/TLS)
    │   ├── TLS 1.2 - 1.3
    │   ├── Modern ciphers
    │   ├── HSTS enabled
    │   ├── Security headers
    │   └── HTTP→HTTPS redirect (301)
    └── phpmyadmin.conf (DB admin)
        ├── HTTP Basic Auth
        ├── IP allow-listing
        └── Reverse proxy
```

### PHP-FPM (Application Runtime)

```
php-fpm/
├── Dockerfile (multi-stage)
│   ├── Stage 1: Base PHP 8.3 with extensions
│   │   ├── PDO, MySQL, Redis
│   │   ├── GD, Intl, Soap, Xsl, Zip
│   │   ├── Composer installed globally
│   │   └── Health check script
│   ├── Stage 2: Xdebug (for development)
│   └── Stage 3: Production (final target)
├── php.ini (PHP configuration)
│   ├── Memory: 256M (fits 1GB constraint)
│   ├── Upload: 100M max
│   ├── Opcache: Enabled & tuned
│   └── Session: Redis backend
├── www.conf (PHP-FPM pool)
│   ├── Process management: dynamic
│   ├── Max children: 10 (1GB constraint)
│   ├── Performance socket: 9001
│   └── Logging: stdout/stderr
└── php-fpm-healthcheck (health script)
    └── Curl PHP status endpoint
```

### MySQL (Database)

```
mysql/
├── Dockerfile
│   ├── FROM mysql:8.0-debian
│   ├── Custom my.cnf
│   └── Initialization script
├── my.cnf (MySQL tuning)
│   ├── InnoDB buffer pool: 256M
│   ├── Log buffer: 8M
│   ├── Max connections: 50
│   ├── Slow query log: 2s
│   ├── Binary logging enabled
│   └── Performance schema tuned
└── init.sql (initialization)
    └── Database & user setup
```

### Varnish (HTTP Cache)

```
varnish/
├── Dockerfile
│   ├── FROM varnish:7-alpine
│   ├── Cache size: 128M
│   └── Health check
└── default.vcl (cache policy)
    ├── 301 PURGE method
    ├── Static files: 24h TTL
    ├── HTML pages: 1h TTL
    ├── Grace mode: 24h (stale serving)
    ├── Cache key: URL + host + device type
    └── X-Cache headers
```

### Supporting Services

```
redis/
├── Dockerfile (Redis 8.x)
└── redis.conf (optional custom config)

cron/
├── crontab (Magento scheduled jobs)
│   ├── bin/magento cron:run (every minute)
│   ├── Log cleanup (daily)
│   └── Report cleanup (daily)
└── (runs in Alpine container)
```

---

## Environment Variables (.env)

### Required Variables

```bash
# AWS
AWS_REGION=us-east-1
ELASTIC_IP=your_ip_here

# Domain
MAGENTO_DOMAIN=test.dyna.com

# Admin
MAGENTO_ADMIN_USER=admin
MAGENTO_ADMIN_PASSWORD=random_secure_password
MAGENTO_ADMIN_EMAIL=admin@test.dyna.com

# Database
MYSQL_ROOT_PASSWORD=random_secure_password
MYSQL_DATABASE=magento
MYSQL_USER=magento
MYSQL_PASSWORD=random_secure_password

# Elasticsearch
ELASTICSEARCH_JAVA_OPTS=-Xms256m -Xmx256m

# Redis
REDIS_PASSWORD=random_secure_password

# Container User (must match host)
CONTAINER_UID=1001
CONTAINER_GID=1001
```

---

## Key Architectural Decisions

### Multi-Stage Docker Builds

**Purpose:** Lean production images

```dockerfile
# Stage 1: Dependencies (discarded)
FROM php:8.3-fpm AS base
RUN apt-get install ... 
RUN pecl install ...

# Stage 2: Production (final)
FROM base AS production
# Final image includes only Stage 2
```

**Result:** ~400MB vs. ~1GB if all dependencies included

### Non-Root Users

**Purpose:** Security isolation

```dockerfile
ARG UID=1001
ARG GID=1001
RUN useradd -u ${UID} -g ${GID} www-data
USER www-data:www-data
```

**Result:** If container compromised, attacker has limited host access

### Named Volumes

**Purpose:** Persistent data between container restarts

```yaml
volumes:
  mysql_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /opt/magento2-docker/data/mysql
```

**Result:** Data survives `docker compose down && docker compose up`

### Health Checks

**Purpose:** Service readiness validation

```yaml
healthcheck:
  test: ["CMD", "mysqladmin", "ping"]
  interval: 30s
  timeout: 10s
  retries: 3
```

**Result:** Orchestration waits for service ready; logs "healthy"

### Internal Docker Network

**Purpose:** Service isolation

```yaml
networks:
  magento-network:
    driver: bridge
```

**Result:** Services communicate via DNS (mysql:3306), only NGINX public

---

## Performance Tuning Summary

| Component | Setting | Value | Rationale |
|-----------|---------|-------|-----------|
| PHP-FPM | max_children | 10 | Fits 1GB memory budget |
| PHP | memory_limit | 256M | Process safety limit |
| MySQL | innodb_buffer_pool | 256M | Cache working set |
| Elasticsearch | Xmx heap | 256M | GC pause reduction |
| Redis | maxmemory | 128M | Session/cache store |
| Varnish | cache size | 128M | HTTP object cache |

**Total**: ~1.1GB (within 1GB with swap)

---

## Security Controls

| Layer | Control | Implementation |
|-------|---------|-----------------|
| **Infrastructure** | Security Group | Only 80/443/22/8080 exposed |
| **Network** | Docker Bridge | Internal services isolated |
| **Container** | Non-Root User | UID 1001 (www-data) |
| **Application** | TLS/HTTPS | Self-signed cert, HTTP→HTTPS redirect |
| **Database** | Auth Required | MySQL password-protected |
| **Admin UI** | Basic Auth + IP | HTTP Basic Auth on port 8080, IP allow-listing |
| **Secrets** | Environment | .env file (GITIGNORED), OpenSSL-generated passwords |

---

## Troubleshooting Reference

| Issue | Root Cause | Solution |
|-------|-----------|----------|
| Containers won't start | Health check fails | `docker compose logs <service>` |
| Memory limit hit | OOM killer | Reduce PHP-FPM max_children |
| Elasticsearch won't start | Heap too large | `vm.max_map_count` sysctl setting |
| Cache not working | Varnish bypass | Check `curl -I` for X-Cache header |
| HTTPS warning | Self-signed cert | Expected; accept cert in browser |

---

## Submission Checklist

```
Pre-Submission (24h before interview):
☐ All 8 containers running and healthy
☐ HTTPS endpoint responding
☐ phpMyAdmin accessible with auth
☐ No error messages in recent logs
☐ README complete and tested
☐ Repository pushed with clean history
☐ Repository URL sent to recruiter
☐ Public IP sent to recruiter
☐ Instance still running and accessible
```

---

**Last Updated:** May 13, 2026  
**Version:** 1.0  
**Status:** Ready for Deployment
