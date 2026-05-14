#!/bin/bash
################################################################################
# Magento 2 Docker Stack - Automated Deployment Script
# 
# Usage: ./scripts/deploy.sh
# 
# This script automates the complete deployment of the Magento 2 stack
# on a single AWS EC2 instance, including:
#   - Environment validation
#   - SSL certificate generation
#   - Docker image building
#   - Service orchestration
#   - Magento initialization
#   - Health check verification
################################################################################

set -e

# =============================================================================
# CONFIGURATION & COLOR CODES
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LOG_FILE="${PROJECT_ROOT}/deploy.log"
ENV_FILE="${PROJECT_ROOT}/.env"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

log() {
    local level=$1
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

log_info() {
    echo -e "${BLUE}ℹ${NC} $@" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}✓${NC} $@" | tee -a "$LOG_FILE"
}

log_warn() {
    echo -e "${YELLOW}⚠${NC} $@" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}✗${NC} $@" | tee -a "$LOG_FILE"
}

# Error handler
error_exit() {
    log_error "$1"
    exit 1
}

# Progress indicator
progress_bar() {
    local current=$1
    local total=$2
    local width=50
    local percentage=$((current * 100 / total))
    local filled=$((width * percentage / 100))
    printf "\r["
    printf "%${filled}s" | tr ' ' '='
    printf "%$((width - filled))s" | tr ' ' '-'
    printf "] ${percentage}%%"
}

# =============================================================================
# PRE-DEPLOYMENT CHECKS
# =============================================================================

check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if running as root (not recommended)
    if [[ $EUID -eq 0 ]]; then
        log_warn "This script should not be run as root"
    fi

    # Check Docker
    if ! command -v docker &> /dev/null; then
        error_exit "Docker is not installed. Please install Docker Engine."
    fi
    log_success "Docker installed: $(docker --version)"

    # Check Docker Compose v2
    if ! docker compose version &> /dev/null; then
        error_exit "Docker Compose v2 is not installed."
    fi
    log_success "Docker Compose installed: $(docker compose version)"

    # Check Docker daemon
    if ! docker ps &> /dev/null; then
        error_exit "Docker daemon is not running. Please start Docker."
    fi
    log_success "Docker daemon is running"

    # Check required files
    if [[ ! -f "${PROJECT_ROOT}/docker-compose.yml" ]]; then
        error_exit "docker-compose.yml not found in ${PROJECT_ROOT}"
    fi

    if [[ ! -f "${ENV_FILE}" ]]; then
        log_warn ".env file not found. Copying from .env.example..."
        if [[ ! -f "${PROJECT_ROOT}/.env.example" ]]; then
            error_exit ".env.example not found"
        fi
        cp "${PROJECT_ROOT}/.env.example" "${ENV_FILE}"
        log_warn "Please edit ${ENV_FILE} with your values before proceeding"
        read -p "Continue? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi

    # Source environment
    source "${ENV_FILE}"

    # Check disk space
    local available_space=$(df -BG "${PROJECT_ROOT}" | awk 'NR==2 {print $4}' | sed 's/G//')
    if [[ $available_space -lt 5 ]]; then
        log_warn "Low disk space: ${available_space}GB available (5GB recommended)"
    fi

    log_success "All prerequisites checked"
}

# =============================================================================
# SSL CERTIFICATE GENERATION
# =============================================================================

generate_ssl_certificate() {
    log_info "Generating SSL certificate..."

    local cert_dir="${PROJECT_ROOT}/nginx/certs"
    local cert_file="${cert_dir}/${MAGENTO_DOMAIN}.crt"
    local key_file="${cert_dir}/${MAGENTO_DOMAIN}.key"

    # Create certificate directory
    mkdir -p "$cert_dir"

    # Check if certificate already exists
    if [[ -f "$cert_file" && -f "$key_file" ]]; then
        log_warn "SSL certificate already exists"
        read -p "Regenerate? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_success "Using existing certificate"
            return 0
        fi
    fi

    # Generate self-signed certificate with SAN
    openssl req -x509 -nodes -days ${SSL_CERT_DAYS} \
        -newkey rsa:${SSL_CERT_BITS} \
        -keyout "$key_file" \
        -out "$cert_file" \
        -subj "/C=US/ST=State/L=City/O=Organization/CN=${MAGENTO_DOMAIN}" \
        -addext "subjectAltName=${SSL_CERT_SAN}" \
        2>> "$LOG_FILE" || error_exit "Failed to generate SSL certificate"

    chmod 644 "$cert_file"
    chmod 600 "$key_file"

    log_success "SSL certificate generated: $cert_file"
}

# =============================================================================
# DOCKER IMAGE BUILD
# =============================================================================

build_docker_images() {
    log_info "Building custom Docker images..."

    cd "$PROJECT_ROOT" || error_exit "Failed to change to project directory"

    # Build images
    docker compose build --no-cache 2>&1 | tee -a "$LOG_FILE" || error_exit "Failed to build Docker images"

    log_success "Docker images built successfully"
}

# =============================================================================
# DATA DIRECTORY SETUP
# =============================================================================

setup_data_directories() {
    log_info "Setting up data directories..."

    local data_dirs=(
        "${PROJECT_ROOT}/data/mysql"
        "${PROJECT_ROOT}/data/magento/media"
        "${PROJECT_ROOT}/data/magento/static"
        "${PROJECT_ROOT}/data/magento/var"
        "${PROJECT_ROOT}/data/elasticsearch"
        "${PROJECT_ROOT}/data/redis"
        "${PROJECT_ROOT}/magento"
    )

    for dir in "${data_dirs[@]}"; do
        mkdir -p "$dir"
        chmod 775 "$dir"
    done

    log_success "Data directories created"
}

# =============================================================================
# SERVICE STARTUP
# =============================================================================

start_services() {
    log_info "Starting Docker services..."

    cd "$PROJECT_ROOT" || error_exit "Failed to change to project directory"

    # Start infrastructure services first
    log_info "Starting database services..."
    docker compose up -d mysql redis elasticsearch 2>&1 | tee -a "$LOG_FILE"

    # Wait for services to be healthy
    log_info "Waiting for services to initialize (45 seconds)..."
    local max_attempts=45
    local attempt=0

    while [[ $attempt -lt $max_attempts ]]; do
        local mysql_health=$(docker compose ps mysql 2>/dev/null | grep -c healthy || echo 0)
        local redis_health=$(docker compose ps redis 2>/dev/null | grep -c healthy || echo 0)
        local es_health=$(docker compose ps elasticsearch 2>/dev/null | grep -c healthy || echo 0)

        if [[ $mysql_health -gt 0 && $redis_health -gt 0 && $es_health -gt 0 ]]; then
            log_success "All database services are healthy"
            break
        fi

        progress_bar $((attempt + 1)) $max_attempts
        sleep 1
        ((attempt++))
    done

    if [[ $attempt -eq $max_attempts ]]; then
        log_error "Database services failed to become healthy"
        docker compose logs mysql redis elasticsearch | tee -a "$LOG_FILE"
        error_exit "Failed to start services"
    fi

    # Start application services
    log_info "Starting application services..."
    docker compose up -d php-fpm nginx varnish phpmyadmin cron 2>&1 | tee -a "$LOG_FILE"

    # Wait for app services
    sleep 10
    docker compose ps

    log_success "All services started"
}

# =============================================================================
# MAGENTO INSTALLATION
# =============================================================================

install_magento() {
    log_info "Installing Magento 2..."

    cd "$PROJECT_ROOT" || error_exit "Failed to change to project directory"

    # Create Magento directory if needed
    mkdir -p magento

    # Check if Magento is already installed
    if [[ -f "magento/app/etc/env.php" ]]; then
        log_warn "Magento appears to be already installed"
        read -p "Reinstall? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_success "Skipping Magento installation"
            return 0
        fi
        rm -rf magento/*
    fi

    # Execute Magento installation
    log_info "Running Magento setup:install..."
    docker compose exec -u www-data php-fpm bash << 'MAGENTO_SETUP'
cd /var/www/magento

# Create Magento directory structure
mkdir -p app/{etc,code} \
         pub/{media,static} \
         var/{cache,log,tmp}

# Install Magento
composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition . 2>&1 | head -50

# Run setup:install
bin/magento setup:install \
  --base-url=https://test.dyna.com/ \
  --db-host=mysql \
  --db-name=${MYSQL_DATABASE} \
  --db-user=${MYSQL_USER} \
  --db-password=${MYSQL_PASSWORD} \
  --admin-firstname=${MAGENTO_ADMIN_FIRSTNAME} \
  --admin-lastname=${MAGENTO_ADMIN_LASTNAME} \
  --admin-email=${MAGENTO_ADMIN_EMAIL} \
  --admin-user=${MAGENTO_ADMIN_USER} \
  --admin-password=${MAGENTO_ADMIN_PASSWORD} \
  --language=${MAGENTO_LANGUAGE} \
  --currency=${MAGENTO_CURRENCY} \
  --timezone=${MAGENTO_TIMEZONE} \
  --use-rewrites=1 \
  --search-engine=elasticsearch7 \
  --elasticsearch-host=elasticsearch \
  --elasticsearch-port=9200 \
  --db-init-statements="SET NAMES utf8mb4"

MAGENTO_SETUP

    if [[ $? -ne 0 ]]; then
        log_error "Magento installation failed"
        docker compose logs php-fpm | tail -50 | tee -a "$LOG_FILE"
        error_exit "Failed to install Magento"
    fi

    log_success "Magento installation completed"
}

# =============================================================================
# MAGENTO CONFIGURATION
# =============================================================================

configure_magento() {
    log_info "Configuring Magento 2..."

    docker compose exec -u www-data php-fpm bash << 'MAGENTO_CONFIG'
cd /var/www/magento

# Install sample data
bin/magento sampledata:deploy 2>&1 | tail -10

# Upgrade database
bin/magento setup:upgrade 2>&1 | tail -10

# Compile dependency injection
bin/magento setup:di:compile 2>&1 | tail -10

# Deploy static content
bin/magento setup:static-content:deploy -f en_US 2>&1 | tail -10

# Set permissions
chmod -R 755 pub/static
chmod -R 755 pub/media
chown -R www-data:www-data .

# Create symlinks
ln -sf pub/static/version.txt pub/static/deployed_version.txt 2>/dev/null || true

# Enable production mode
bin/magento deploy:mode:set production 2>&1 | tail -5

# Generate URL rewrite
bin/magento indexer:reindex 2>&1 | tail -5

echo "Configuration completed"

MAGENTO_CONFIG

    if [[ $? -ne 0 ]]; then
        log_error "Magento configuration failed"
        docker compose logs php-fpm | tail -50 | tee -a "$LOG_FILE"
        error_exit "Failed to configure Magento"
    fi

    log_success "Magento configuration completed"
}

# =============================================================================
# HEALTH CHECKS
# =============================================================================

health_checks() {
    log_info "Running health checks..."

    cd "$PROJECT_ROOT" || error_exit "Failed to change to project directory"

    local all_healthy=true

    # Check all containers
    log_info "Checking container status..."
    docker compose ps | tee -a "$LOG_FILE"

    # Check HTTPS endpoint
    log_info "Testing HTTPS endpoint..."
    if curl -k -s -o /dev/null -w "%{http_code}" https://localhost/ | grep -q "^3"; then
        log_success "HTTPS endpoint responding with redirect"
    else
        log_warn "HTTPS endpoint not responding as expected"
        all_healthy=false
    fi

    # Check MySQL
    log_info "Testing MySQL connection..."
    if docker compose exec -T mysql mysql -u "${MYSQL_USER}" -p"${MYSQL_PASSWORD}" -e "SELECT 1;" &>/dev/null; then
        log_success "MySQL connection successful"
    else
        log_error "MySQL connection failed"
        all_healthy=false
    fi

    # Check Redis
    log_info "Testing Redis connection..."
    if docker compose exec -T redis redis-cli -a "${REDIS_PASSWORD}" ping &>/dev/null; then
        log_success "Redis connection successful"
    else
        log_error "Redis connection failed"
        all_healthy=false
    fi

    # Check Elasticsearch
    log_info "Testing Elasticsearch..."
    if curl -s http://localhost:9200/_cluster/health | grep -q "\"status\""; then
        log_success "Elasticsearch responding"
    else
        log_error "Elasticsearch not responding"
        all_healthy=false
    fi

    # Check Varnish cache
    log_info "Testing Varnish cache..."
    if docker compose exec -T varnish varnishstat -1 | grep -q "MAIN"; then
        log_success "Varnish cache running"
    else
        log_warn "Varnish cache check inconclusive"
    fi

    if $all_healthy; then
        log_success "All health checks passed"
    else
        log_warn "Some health checks failed - see above for details"
    fi
}

# =============================================================================
# SUMMARY & INSTRUCTIONS
# =============================================================================

print_summary() {
    log_info "Deployment Summary"
    echo ""
    echo "=========================================="
    echo "🎉 Magento 2 Stack Deployment Complete!"
    echo "=========================================="
    echo ""
    echo "Access URLs:"
    echo "  - Magento Frontend: https://test.dyna.com"
    echo "  - Magento Admin: https://test.dyna.com/${MAGENTO_ADMIN_PATH}/"
    echo "  - phpMyAdmin: https://test.dyna.com:8080"
    echo ""
    echo "Credentials:"
    echo "  - Admin User: ${MAGENTO_ADMIN_USER}"
    echo "  - Admin Email: ${MAGENTO_ADMIN_EMAIL}"
    echo "  - Database: ${MYSQL_DATABASE}"
    echo "  - DB User: ${MYSQL_USER}"
    echo ""
    echo "Docker Commands:"
    echo "  - View logs: docker compose logs -f [service]"
    echo "  - SSH into container: docker compose exec [service] bash"
    echo "  - Stop stack: docker compose down"
    echo "  - Remove all data: docker compose down -v"
    echo ""
    echo "Documentation:"
    echo "  - Full README: ${PROJECT_ROOT}/README.md"
    echo "  - Environment file: ${ENV_FILE}"
    echo "  - Deployment log: ${LOG_FILE}"
    echo ""
    echo "Next Steps:"
    echo "  1. Update /etc/hosts on your local machine:"
    echo "     \$ELASTIC_IP test.dyna.com"
    echo "  2. Visit https://test.dyna.com in your browser"
    echo "  3. Accept the self-signed certificate warning"
    echo "  4. Verify all services are working"
    echo ""
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
    log_info "=========================================="
    log_info "Magento 2 Docker Stack Deployment"
    log_info "=========================================="
    log_info "Start time: $(date)"
    log_info "Project root: ${PROJECT_ROOT}"
    echo ""

    # Execute deployment steps
    check_prerequisites
    setup_data_directories
    generate_ssl_certificate
    build_docker_images
    start_services
    install_magento
    configure_magento
    sleep 10  # Allow services to stabilize
    health_checks
    print_summary

    log_info "=========================================="
    log_success "Deployment completed successfully!"
    log_info "End time: $(date)"
    log_info "=========================================="
}

# Run main function
main "$@"
