# DEPLOYMENT_CHECKLIST.md

## Senior DevOps Assessment: Magento 2 on AWS — Dockerised Stack

**Submission Deadline:** 7 calendar days  
**Target Date:** May 20, 2026  
**Interview Preparation:** 24 hours before interview

---

## PRE-DEPLOYMENT VALIDATION

### Local Machine Setup
- [ ] Git installed and configured
- [ ] Docker Desktop installed (version 4.x+)
- [ ] Docker Compose v2 verified (`docker compose version`)
- [ ] SSH client available
- [ ] Text editor for `.env` configuration
- [ ] /etc/hosts file accessible (sudo privileges)

### AWS Account Preparation
- [ ] AWS Free Tier account active
- [ ] IAM permissions verified
- [ ] Billing alerts configured
- [ ] VPC setup (default or custom)
- [ ] Security group management access
- [ ] EC2 key pair created and stored securely

### Repository & Code
- [ ] GitHub/GitLab account created
- [ ] Repository initialized with README
- [ ] .gitignore configured
- [ ] All source files reviewed
- [ ] Docker image sizes optimized

---

## PHASE 1: AWS INFRASTRUCTURE (Day 1-2)

### EC2 Instance Launch
- [ ] Instance type: t2.micro or t3.micro (Free Tier eligible)
- [ ] AMI: Debian 12 (Bookworm) or 11 (Bullseye)
- [ ] Storage: 30 GB EBS (gp3 recommended)
- [ ] Public IP: Elastic IP assigned
- [ ] VPC: Default or custom
- [ ] Subnet: Public subnet selected
- [ ] Instance name: Meaningful tag applied

### Security Group Configuration
- [ ] Rule: HTTP (80) from 0.0.0.0/0 ✓ Documented: HTTP→HTTPS redirect
- [ ] Rule: HTTPS (443) from 0.0.0.0/0 ✓ Documented: TLS termination
- [ ] Rule: SSH (22) from YOUR_IP/32 ✓ Documented: Admin access only
- [ ] Rule: phpMyAdmin (8080) from YOUR_IP/32 ✓ Documented: DB admin only
- [ ] Outbound: All traffic to 0.0.0.0/0 ✓ Required for package downloads
- [ ] Inbound rules reviewed for least-privilege
- [ ] Outbound rules restricted if possible

### Elastic IP & DNS
- [ ] Elastic IP allocated
- [ ] Elastic IP associated with instance
- [ ] Local /etc/hosts file updated: `ELASTIC_IP test.dyna.com`
- [ ] DNS resolution verified: `ping test.dyna.com`
- [ ] Public IP documented for submission

---

## PHASE 2: HOST SYSTEM SETUP (Day 2-3)

### SSH Access
- [ ] SSH connection successful: `ssh -i ~/key.pem admin@ELASTIC_IP`
- [ ] Key file permissions: 600
- [ ] Key file stored securely

### System Update
- [ ] `sudo apt update && sudo apt upgrade -y` completed
- [ ] Debian version verified: `cat /etc/os-release`

### Docker Installation
- [ ] Docker Engine installed via get-docker.sh
- [ ] `docker --version` confirmed
- [ ] `docker compose version` confirmed (v2+)
- [ ] Docker daemon running: `docker ps`
- [ ] User added to docker group: `sudo usermod -aG docker $USER`

### Application User
- [ ] User `test-ssh` created: `sudo useradd -m test-ssh`
- [ ] User added to docker group: `sudo usermod -aG docker test-ssh`
- [ ] UID/GID verified: `id test-ssh` (should be 1001/1001)
- [ ] User can run docker without sudo: `docker ps`

### Repository Setup
- [ ] Repository cloned: `cd /opt && git clone <repo> magento2-docker`
- [ ] Ownership set: `sudo chown -R test-ssh:test-ssh magento2-docker`
- [ ] .env created from .env.example
- [ ] .env file permissions: 600 (secrets)
- [ ] SSH private key NOT in repository

### SSL Certificate Generation
- [ ] Certificate directory created: `mkdir -p nginx/certs`
- [ ] Self-signed cert generated with OpenSSL
- [ ] Certificate CN: test.dyna.com
- [ ] Certificate SAN: DNS:test.dyna.com
- [ ] Certificate validity: 365 days
- [ ] Certificate files readable/writable
- [ ] Key file permissions: 600

---

## PHASE 3: DOCKER BUILD & CONFIGURATION (Day 3-4)

### Docker Image Build
- [ ] All Dockerfiles reviewed for:
  - [ ] Multi-stage builds (where applicable)
  - [ ] Image layering optimized
  - [ ] FROM statements pinned by digest/version
  - [ ] Non-root users in images
  - [ ] Health checks defined
- [ ] PHP-FPM image builds successfully
- [ ] NGINX image builds successfully
- [ ] Varnish image builds successfully
- [ ] Image sizes reviewed and optimized
- [ ] Build logs reviewed for warnings

### Data Directories
- [ ] `/data/mysql` created and writable
- [ ] `/data/elasticsearch` created and writable
- [ ] `/data/redis` created and writable
- [ ] `/data/magento/media` created and writable
- [ ] `/data/magento/static` created and writable
- [ ] `/magento` (code directory) created

### Configuration Files
- [ ] `.env` populated with all required values
- [ ] `docker-compose.yml` syntax validated: `docker compose config`
- [ ] PHP configuration (php.ini) reviewed
- [ ] PHP-FPM pool config (www.conf) reviewed
- [ ] MySQL configuration (my.cnf) reviewed
- [ ] NGINX configuration (*.conf) syntax validated
- [ ] Varnish VCL (default.vcl) syntax validated

### Resource Limits
- [ ] PHP-FPM: mem_limit = 256M ✓ Fits 1GB constraint
- [ ] MySQL: innodb_buffer_pool = 256M ✓ Fits 1GB constraint
- [ ] Elasticsearch: Xms256m -Xmx256m ✓ Fits 1GB constraint
- [ ] Redis: maxmemory = 128M ✓ Fits 1GB constraint
- [ ] Total estimated: ~900MB under 1GB limit

---

## PHASE 4: SERVICES STARTUP (Day 4-5)

### Infrastructure Services
- [ ] MySQL started: `docker compose up -d mysql`
- [ ] MySQL health check passes: `docker compose ps` (healthy)
- [ ] Redis started: `docker compose up -d redis`
- [ ] Redis health check passes (healthy)
- [ ] Elasticsearch started: `docker compose up -d elasticsearch`
- [ ] Elasticsearch health check passes (healthy)
- [ ] Wait 45 seconds for stability

### Service Connectivity
- [ ] MySQL accessible: `docker compose exec mysql mysql -uroot -p...`
- [ ] Redis accessible: `docker compose exec redis redis-cli ping`
- [ ] Elasticsearch accessible: `curl http://localhost:9200`

### Application Services
- [ ] PHP-FPM started: `docker compose up -d php-fpm`
- [ ] NGINX started: `docker compose up -d nginx`
- [ ] Varnish started: `docker compose up -d varnish`
- [ ] phpMyAdmin started: `docker compose up -d phpmyadmin`
- [ ] Cron started: `docker compose up -d cron`
- [ ] All containers healthy: `docker compose ps` (all showing healthy/running)

### Port Verification
- [ ] Port 80 (HTTP) listening
- [ ] Port 443 (HTTPS) listening
- [ ] Port 8080 (phpMyAdmin) listening
- [ ] Port 9000 (PHP-FPM) internal only
- [ ] Port 6081 (Varnish) internal only
- [ ] Port 3306 (MySQL) internal only
- [ ] Port 9200 (Elasticsearch) internal only

---

## PHASE 5: MAGENTO INSTALLATION (Day 5)

### Magento Installation
- [ ] Magento directory structure created
- [ ] `bin/magento setup:install` executed successfully
- [ ] Database tables created: `show tables;` in MySQL
- [ ] Admin user created with proper credentials
- [ ] Base URL set: https://test.dyna.com
- [ ] Elasticsearch configured and connected
- [ ] Redis configured for cache & sessions

### Sample Data Installation
- [ ] `bin/magento sampledata:deploy` completed
- [ ] Products visible in database
- [ ] Categories created
- [ ] Sample data images present

### Magento Compilation & Deployment
- [ ] `bin/magento setup:upgrade` completed
- [ ] `bin/magento setup:di:compile` completed (no errors)
- [ ] `bin/magento setup:static-content:deploy` completed
- [ ] Static files deployed to pub/static/
- [ ] File permissions correct: 755 directories, 644 files
- [ ] Ownership correct: www-data:www-data

### Mode Configuration
- [ ] Production mode enabled: `bin/magento deploy:mode:set production`
- [ ] Indexers reindexed: `bin/magento indexer:reindex`

---

## PHASE 6: FUNCTIONALITY TESTING (Day 5-6)

### HTTPS/TLS
- [ ] HTTPS endpoint accessible: `https://test.dyna.com` (browser accepts self-signed cert)
- [ ] TLS version: 1.2 or 1.3 confirmed
- [ ] Security headers present:
  - [ ] Strict-Transport-Security
  - [ ] X-Frame-Options: SAMEORIGIN
  - [ ] X-Content-Type-Options: nosniff
  - [ ] X-XSS-Protection

### HTTP → HTTPS Redirect
- [ ] HTTP (80) request redirects to HTTPS (301)
- [ ] Redirect is permanent: 301 status code
- [ ] HSTS header enforces future HTTPS

### Magento Frontend
- [ ] Homepage loads: `https://test.dyna.com/`
- [ ] Products displayed (sample data visible)
- [ ] Product detail pages work
- [ ] Search functionality works (Elasticsearch)
- [ ] Cart functionality works
- [ ] Checkout process accessible
- [ ] Static files load (CSS, JS, images)
- [ ] No 404 errors in browser console

### Magento Admin
- [ ] Admin dashboard accessible: `https://test.dyna.com/admin/`
- [ ] Admin login successful with created credentials
- [ ] Products visible in admin
- [ ] Orders section accessible
- [ ] System > Configuration accessible
- [ ] No PHP errors in browser console

### phpMyAdmin
- [ ] Accessible at: `https://test.dyna.com:8080`
- [ ] HTTP Basic Auth prompt appears
- [ ] Login successful
- [ ] Database `magento` listed
- [ ] Database tables visible
- [ ] Tables have data (sample data)

---

## PHASE 7: SECURITY VALIDATION (Day 6)

### Container Security
- [ ] All containers run as non-root users
- [ ] User UID/GID: 1001:1001 (matches host user `test-ssh`)
- [ ] `docker ps` shows non-root users running containers
- [ ] No containers running as `root`

### Secrets Management
- [ ] `.env` file NOT in Git: checked .gitignore
- [ ] `.env` file permissions: 600 (owner read/write only)
- [ ] No hardcoded passwords in Dockerfiles
- [ ] No hardcoded passwords in configuration files
- [ ] MySQL passwords generated randomly: `openssl rand -base64 16`
- [ ] Redis passwords generated randomly

### Network Security
- [ ] Only NGINX exposed publicly (ports 80/443)
- [ ] MySQL not accessible externally (internal only)
- [ ] Redis not accessible externally (internal only)
- [ ] Elasticsearch not accessible externally (internal only)
- [ ] Docker bridge network isolated: `magento-network`
- [ ] Internal DNS resolution working: container names resolve

### TLS/SSL
- [ ] Self-signed certificate generated correctly
- [ ] Certificate Common Name: test.dyna.com
- [ ] Certificate Subject Alternative Names: DNS:test.dyna.com
- [ ] Modern ciphers enabled (TLS 1.2+)
- [ ] Weak protocols disabled (SSL 3.0, TLS 1.0, 1.1)
- [ ] HSTS enabled (Strict-Transport-Security)

### HTTP Security Headers
- [ ] X-Frame-Options: SAMEORIGIN (clickjacking protection)
- [ ] X-Content-Type-Options: nosniff (MIME sniffing protection)
- [ ] X-XSS-Protection: 1; mode=block (XSS protection)
- [ ] Referrer-Policy configured

---

## PHASE 8: PERFORMANCE VALIDATION (Day 6)

### Varnish Cache
- [ ] Cache statistics available: `varnishstat -1`
- [ ] Cache hit ratio monitored
- [ ] Target: >70% cache HITs for static content
- [ ] Cache TTL configured appropriately
- [ ] Grace mode enabled (stale content serving)

### Response Times
- [ ] First request: <3 seconds
- [ ] Cached request: <500ms
- [ ] Static files: <100ms
- [ ] API responses: <1 second

### Memory Usage
- [ ] Container memory check: `docker stats`
- [ ] Total usage: <900MB out of 1GB limit
- [ ] PHP-FPM: <300MB
- [ ] MySQL: <300MB
- [ ] Elasticsearch: <256MB
- [ ] No OOM (Out of Memory) errors

### CPU Usage
- [ ] CPU utilization stable
- [ ] No CPU throttling
- [ ] `docker stats` shows reasonable percentage

### Redis & Session Storage
- [ ] Sessions stored in Redis (DB 1)
- [ ] Cache stored in Redis (DB 0)
- [ ] Session persistence verified across requests
- [ ] `redis-cli INFO` shows memory usage

### Elasticsearch
- [ ] Cluster status: green
- [ ] Indices created: magento_products, magento_categories
- [ ] Search functionality working
- [ ] Heap memory usage: 256MB max

---

## PHASE 9: MONITORING & LOGS (Day 6)

### Log Review
- [ ] NGINX access logs: `/var/log/nginx/access.log` no 500 errors
- [ ] NGINX error logs: `/var/log/nginx/error.log` minimal warnings
- [ ] PHP-FPM logs: no PHP errors
- [ ] MySQL logs: no connection errors
- [ ] Varnish logs: cache activity visible

### Container Logs
- [ ] `docker compose logs nginx` — no errors
- [ ] `docker compose logs php-fpm` — no errors
- [ ] `docker compose logs mysql` — startup successful
- [ ] `docker compose logs redis` — ready status
- [ ] `docker compose logs elasticsearch` — cluster ready

### Health Checks
- [ ] `docker compose ps` — all services showing health status
- [ ] MySQL health check: PASSED
- [ ] Redis health check: PASSED
- [ ] Elasticsearch health check: PASSED
- [ ] PHP-FPM health check: PASSED
- [ ] NGINX health check: PASSED

---

## PHASE 10: DOCUMENTATION & SUBMISSION (Day 7)

### README Completeness
- [ ] Overview section clear and comprehensive
- [ ] Target environment & stack documented
- [ ] Architecture diagram included
- [ ] Prerequisites section complete
- [ ] Setup instructions step-by-step
- [ ] Deployment checklist provided
- [ ] Performance tuning rationale explained
- [ ] Security implementation documented
- [ ] Troubleshooting section with common issues
- [ ] Quick start (TL;DR) provided

### Docker Design Justification
- [ ] Multi-stage builds explained
- [ ] Image layering optimization documented
- [ ] Non-root user implementation explained
- [ ] Health checks rationale provided
- [ ] Resource limits documented
- [ ] Image versions pinned with justification

### Reproducibility
- [ ] Fresh EC2 instance can deploy via README
- [ ] All steps tested and verified
- [ ] Deployment script (`deploy.sh`) works end-to-end
- [ ] No manual steps required (script automation)
- [ ] Environment template (`.env.example`) complete
- [ ] All configuration files included

### Security Documentation
- [ ] Security group rules justified
- [ ] Least-privilege principles explained
- [ ] Non-root user rationale documented
- [ ] TLS certificate explanation provided
- [ ] HTTP Basic Auth for phpMyAdmin justified
- [ ] IP allow-listing rationale explained
- [ ] Secrets management approach documented

### Performance Tuning Documentation
- [ ] 1GB RAM constraint acknowledged
- [ ] Elasticsearch heap tuning justified
- [ ] MySQL buffer pool tuning documented
- [ ] PHP-FPM process management explained
- [ ] Varnish cache policy rationalized
- [ ] Benchmarking methodology provided

### Evaluation Criteria Coverage
- [ ] Docker Design (25%): Multi-stage builds, non-root users, health checks
- [ ] Functionality (20%): End-to-end deployment, Magento working
- [ ] Security (15%): Least-privilege, locked SG, secrets management
- [ ] Performance (15%): Varnish HITs, Redis usage, tuning for micro
- [ ] Reproducibility (10%): Fresh host deployment via README

### Repository Quality
- [ ] Clean git history (no debug commits)
- [ ] Meaningful commit messages
- [ ] .gitignore properly configured
- [ ] No secrets in repository history
- [ ] README formatted with proper Markdown
- [ ] Code comments explaining non-obvious logic
- [ ] Directory structure organized and clear

---

## FINAL SUBMISSION (24 hours before interview)

### Pre-Submission Validation
- [ ] All containers still running and healthy
- [ ] HTTPS endpoint responsive
- [ ] No error messages in recent logs
- [ ] Memory/CPU usage stable

### Submission Package
- [ ] Repository URL: `https://github.com/USER/magento2-docker` (or GitLab)
- [ ] Public IP / Elastic IP: `XXX.XXX.XXX.XXX` (documented)
- [ ] Instance still running and publicly accessible
- [ ] README accessible and complete

### Recruiter Checklist
- [ ] Recruiter receives: Repository URL
- [ ] Recruiter receives: Public IP address
- [ ] Recruiter receives: Instance is running and accessible
- [ ] Recruiter receives: All services accessible (Magento, phpMyAdmin)

---

## POST-DEPLOYMENT (Ongoing)

### Maintenance
- [ ] Monitor cloud costs (Free Tier limit)
- [ ] Keep EC2 instance updated
- [ ] Backup database regularly (using `scripts/backup.sh`)
- [ ] Monitor logs for issues
- [ ] Performance baseline established

### Interview Preparation
- [ ] Know the architecture inside-out
- [ ] Be prepared to explain design decisions
- [ ] Understand trade-offs (1GB constraint impact)
- [ ] Have examples of tuning decisions
- [ ] Be ready to discuss troubleshooting scenarios

---

**Status:** ☐ Not Started | ☐ In Progress | ☐ Complete

**Last Updated:** May 13, 2026
