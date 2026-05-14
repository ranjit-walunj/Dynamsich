# QUICK REFERENCE GUIDE

## Essential Commands

### Setup & Deployment

```bash
# 1. SSH into EC2
ssh -i ~/your-key.pem admin@YOUR_ELASTIC_IP

# 2. Clone repository
cd /opt && git clone <repo-url> magento2-docker && cd magento2-docker

# 3. Setup host user
sudo useradd -u 1001 -g clp -m -s /bin/bash test-ssh
sudo usermod -aG docker test-ssh
id test-ssh  # Verify: uid=1001(test-ssh) gid=1001(clp)

# 4. Configure .env
cp .env.example .env
nano .env  # Edit with your values

# 5. Generate SSL certificate
mkdir -p nginx/certs
cd nginx/certs
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout test.dyna.com.key \
  -out test.dyna.com.crt \
  -subj "/CN=test.dyna.com" \
  -addext "subjectAltName=DNS:test.dyna.com"
cd ../..

# 6. Full automated deployment
chmod +x scripts/deploy.sh
./scripts/deploy.sh
```

### Service Management

```bash
# View all services
docker compose ps

# View logs
docker compose logs -f nginx        # NGINX logs
docker compose logs -f php-fpm      # PHP-FPM logs
docker compose logs -f mysql        # MySQL logs
docker compose logs -f elasticsearch # Elasticsearch logs
docker compose logs -f varnish      # Varnish logs
docker compose logs -f redis        # Redis logs

# Access container
docker compose exec php-fpm bash           # PHP-FPM shell
docker compose exec nginx sh              # NGINX shell
docker compose exec mysql bash            # MySQL shell

# Restart specific service
docker compose restart php-fpm
docker compose restart nginx
docker compose restart mysql

# Stop and start everything
docker compose down
docker compose up -d

# View resource usage
docker stats

# Check health
docker compose ps | grep -E "healthy|running"
```

### Database Access

```bash
# MySQL CLI
docker compose exec mysql mysql -u magento -p"$MYSQL_PASSWORD" magento

# Within MySQL:
SHOW TABLES;
SELECT COUNT(*) FROM catalog_product_entity;  # Should be ~1000
SELECT * FROM admin_user;  # Admin accounts

# Redis CLI
docker compose exec redis redis-cli -a "$REDIS_PASSWORD"

# Within Redis:
SELECT 0  # Cache DB
KEYS *
INFO memory

SELECT 1  # Full-page cache DB
KEYS *

SELECT 2  # Sessions DB
KEYS SESS:*
```

### Testing & Verification

```bash
# Test HTTPS endpoint
curl -k https://test.dyna.com/
# Expected: 200 OK, Magento HTML

# Test HTTP redirect
curl -I http://test.dyna.com/
# Expected: 301, Location: https://test.dyna.com/

# Test Varnish cache
curl -kI https://test.dyna.com/women.html
# First request: X-Cache: MISS
curl -kI https://test.dyna.com/women.html
# Second request: X-Cache: HIT

# Test SSL certificate
openssl s_client -connect localhost:443 -showcerts
# Look for CN=test.dyna.com, Verify return code = 0

# Test phpMyAdmin
curl -k https://test.dyna.com:8080/
# Expected: 401 Unauthorized (auth required)

# Check PHP-FPM status
curl http://localhost:9001/status
# Expected: JSON with pool, process info

# Check Elasticsearch
curl http://localhost:9200/_cluster/health
# Expected: {"status":"green"}

# Check Redis connectivity
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" ping
# Expected: PONG

# Check MySQL connectivity
docker compose exec mysql mysql -u root -p"$MYSQL_ROOT_PASSWORD" -e "SELECT 1;"
# Expected: 1
```

---

## Acceptance Tests

### Test 1: HTTP → HTTPS Redirect
```bash
curl -I http://test.dyna.com/
# ✓ HTTP/1.1 301 Moved Permanently
# ✓ Location: https://test.dyna.com/
```

### Test 2: HTTPS Homepage
```bash
curl -k https://test.dyna.com/
# ✓ Contains "Magento"
# ✓ Sample products visible
# Browser: No mixed content warnings
```

### Test 3: Varnish Cache HIT
```bash
curl -kI https://test.dyna.com/women.html
# First:  X-Cache: MISS
curl -kI https://test.dyna.com/women.html
# Second: X-Cache: HIT (and X-Cache-Hits: >0)
```

### Test 4: Admin Login
```bash
# Navigate to: https://test.dyna.com/admin-custom/
# Login with admin credentials
# ✓ Admin dashboard loads
# ✓ Products visible
# ✓ No "Access Denied"
```

### Test 5: phpMyAdmin Auth
```bash
curl -k https://test.dyna.com:8080/
# ✓ HTTP 401 Unauthorized
curl -k -u admin:PASSWORD https://test.dyna.com:8080/
# ✓ HTTP 200 OK, phpMyAdmin interface loads
```

### Test 6: Container User
```bash
docker compose exec php-fpm whoami
# ✓ test-ssh

docker compose exec php-fpm id
# ✓ uid=1001(test-ssh) gid=1001(clp) groups=1001(clp)

docker compose exec nginx whoami
# ✓ test-ssh
```

### Test 7: Data Persistence
```bash
# Count products before
docker compose exec -T mysql mysql -umagento -p"$PASSWORD" -e \
  "SELECT COUNT(*) FROM catalog_product_entity;" | tail -1

# Shutdown and restart
docker compose down
docker compose up -d

# Count products after
docker compose exec -T mysql mysql -umagento -p"$PASSWORD" -e \
  "SELECT COUNT(*) FROM catalog_product_entity;" | tail -1
# ✓ Same count (data preserved!)
```

### Test 8: Redis Databases
```bash
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" SELECT 0
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" KEYS "*cache*"
# ✓ Cache keys present

docker compose exec redis redis-cli -a "$REDIS_PASSWORD" SELECT 1
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" KEYS "*fpc*"
# ✓ Full-page cache keys present

docker compose exec redis redis-cli -a "$REDIS_PASSWORD" SELECT 2
docker compose exec redis redis-cli -a "$REDIS_PASSWORD" KEYS "SESS:*"
# ✓ Session keys present
```

---

## Emergency Procedures

### Service Crashed - Quick Recovery

```bash
# If MySQL crashed
docker compose restart mysql
sleep 10
docker compose ps mysql  # Wait for "healthy"

# If PHP-FPM crashed
docker compose restart php-fpm

# If NGINX crashed
docker compose restart nginx

# If everything broken
docker compose down
docker compose up -d
```

### Database Locked - Reset

```bash
# If MySQL won't start due to lock
docker compose rm -f mysql
docker volume rm magento2-docker_mysql_data  # ⚠️ Deletes data!
docker compose up -d mysql
```

### Out of Disk Space

```bash
# Check disk usage
df -h

# Clean up Docker
docker system prune -a --volumes

# Clean up old logs
find data/ -name "*.log" -mtime +30 -delete
```

### Out of Memory

```bash
# Check memory
free -h

# Kill any rogue processes
docker compose ps  # Identify memory hog
docker compose restart [service]

# Check if swap is configured
swapon --show
# If empty, configure swap:
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

---

## Configuration Cheat Sheet

### SSL Certificate Details

```bash
# View certificate
openssl x509 -in nginx/certs/test.dyna.com.crt -text -noout

# Key sections to verify:
# Subject: CN = test.dyna.com
# Subject Alternative Name: DNS:test.dyna.com
# Validity: Not Before/After dates
# Issuer: Should be Self-signed
```

### NGINX Configuration

```nginx
# Default listening ports
80   → HTTP (redirects to HTTPS)
443  → HTTPS (main app)
8080 → phpMyAdmin

# Key vhosts
/etc/nginx/conf.d/magento.conf     → App routing
/etc/nginx/conf.d/ssl.conf          → TLS/HTTPS
/etc/nginx/conf.d/phpmyadmin.conf   → Admin DB
```

### PHP-FPM Configuration

```ini
# Process management tuning
pm = dynamic
pm.max_children = 10        # Absolute max
pm.start_servers = 4        # Initial workers
pm.min_spare_servers = 2    # Keep min alive
pm.max_spare_servers = 6    # Maximum idle

# Memory per process
memory_limit = 256M

# Pools
[www]  → Main Magento pool (port 9000)
```

### MySQL Configuration

```ini
# Buffer pool (main performance tuning)
innodb_buffer_pool_size = 256M

# Per-connection
max_connections = 50
sort_buffer_size = 256K

# Logging
slow_query_log = 1
long_query_time = 2
```

### Elasticsearch Configuration

```bash
# Heap size
ELASTICSEARCH_JAVA_OPTS=-Xms256m -Xmx256m
#                        ↑        ↑
#                    Initial   Maximum

# Max map count
vm.max_map_count = 262144
```

### Redis Configuration

```bash
# In docker-compose.yml
command: redis-server --maxmemory 128mb --maxmemory-policy allkeys-lru

# Logical DBs
database 0 → Cache
database 1 → Full-page cache
database 2 → Sessions
```

---

## File Location Reference

| File | Purpose | Edit For |
|------|---------|----------|
| `.env` | All secrets & config | DB passwords, admin user, etc |
| `docker-compose.yml` | Service definitions | Adding services, ports, volumes |
| `nginx/conf.d/magenta.conf` | App routing | Changing rewrite rules |
| `nginx/conf.d/ssl.conf` | HTTPS config | TLS settings, security headers |
| `php-fpm/www.conf` | PHP pool tuning | Process management parameters |
| `php-fpm/php.ini` | PHP settings | Memory limits, extensions |
| `mysql/my.cnf` | MySQL tuning | Buffer pool, connections |
| `varnish/default.vcl` | Cache policy | TTLs, cache patterns |
| `scripts/deploy.sh` | Deployment automation | Deployment flow |

---

## Troubleshooting Decision Tree

### Symptom: Site Doesn't Load

```
1. Can you ping EC2?
   NO → Check security group, firewall
   YES ↓

2. Can you reach port 80/443?
   NO → NGINX not listening. docker compose logs nginx
   YES ↓

3. HTTPS working?
   NO → Certificate issue. Check: openssl s_client -connect localhost:443
   YES ↓

4. Getting error page?
   YES ↓ Check NGINX logs: docker compose logs nginx
   NO ↓

5. Getting blank page?
   YES ↓ PHP crashed. Check: docker compose logs php-fpm
   NO → Cache issue? Clear: docker compose restart varnish
```

### Symptom: Slow Performance

```
1. Check cache hits
   curl -kI https://test.dyna.com/women.html
   X-Cache: MISS? → Page uncacheable. Check why.
   X-Cache: HIT?  → Cache working. Check resource usage.

2. Check resource usage
   docker stats
   Anything at 100%? → That's the bottleneck
   PHP using 1GB? → Too many processes. Lower pm.max_children

3. Check query times
   docker compose logs mysql | grep "Query_time"
   >1.0 seconds? → Slow query. Missing index?
   
4. Check Elasticsearch
   curl http://localhost:9200/_cluster/health
   status: red/yellow? → Cluster unhealthy. Restart.
```

### Symptom: Database Won't Connect

```
1. Is MySQL running?
   docker compose ps mysql
   Status should be "healthy"
   
2. Can you connect locally?
   docker compose exec mysql mysql -u root -p
   mysql> ping
   Should output: pong
   
3. Check credentials
   .env file has correct MYSQL_USER and MYSQL_PASSWORD?
   
4. Check network
   docker network ls
   mysql in magento-network? Should be attached.
```

---

## Performance Metrics to Watch

```bash
# Memory (should stay <900MB total)
docker stats --no-stream | awk 'NR>1 {print $3}'

# CPU (should be <50% at idle)
docker stats --no-stream | awk 'NR>1 {print $4}'

# Disk (should have >5GB free)
df -h | grep data

# MySQL queries per second
docker compose exec mysql mysql -e "SHOW STATUS LIKE 'Questions';"

# Varnish hit ratio
docker compose exec varnish varnishstat -1 | grep -E "HITS|MISSES"

# Elasticsearch health
curl -s http://localhost:9200/_cluster/health | jq '.status'
```

---

## Security Checklist

- [ ] `.env` file is GITIGNORED
- [ ] No passwords in any `*.conf` or `*.yml` files
- [ ] SSH key has `600` permissions
- [ ] Security Group blocks all except 80/443/22
- [ ] phpMyAdmin requires HTTP basic auth
- [ ] All containers run as test-ssh:clp (non-root)
- [ ] TLS certificate CN and SAN match test.dyna.com
- [ ] HTTPS enforced (HTTP redirects to HTTPS)
- [ ] Security headers present (HSTS, X-Frame-Options, etc)
- [ ] MySQL root password is strong
- [ ] Redis password is set

---

**Last Updated**: May 13, 2026  
**Version**: 1.0 Final
