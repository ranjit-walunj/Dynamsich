#!/bin/bash
################################################################################
# Database & Data Backup/Restore Script
# 
# Usage: 
#   ./scripts/backup.sh                    # Full backup
#   ./scripts/backup.sh --mysql-only       # Database only
#   ./scripts/backup.sh --media-only       # Media files only
#   ./scripts/restore.sh <backup-file>     # Restore from backup
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKUP_DIR="${PROJECT_ROOT}/backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ${NC} $@"
}

log_success() {
    echo -e "${GREEN}✓${NC} $@"
}

log_warn() {
    echo -e "${YELLOW}⚠${NC} $@"
}

log_error() {
    echo -e "${RED}✗${NC} $@"
}

# Create backup directory
mkdir -p "$BACKUP_DIR"
chmod 755 "$BACKUP_DIR"

# =============================================================================
# BACKUP FUNCTIONS
# =============================================================================

backup_mysql() {
    log_info "Backing up MySQL database..."
    
    local backup_file="${BACKUP_DIR}/mysql_${TIMESTAMP}.sql.gz"
    
    docker compose exec -T mysql mysqldump \
        -u "${MYSQL_USER}" \
        -p"${MYSQL_PASSWORD}" \
        "${MYSQL_DATABASE}" | gzip > "${backup_file}"
    
    chmod 600 "${backup_file}"
    
    local size=$(du -h "${backup_file}" | cut -f1)
    log_success "MySQL backup: ${backup_file} (${size})"
}

backup_media() {
    log_info "Backing up media files..."
    
    local backup_file="${BACKUP_DIR}/media_${TIMESTAMP}.tar.gz"
    local media_dir="${PROJECT_ROOT}/data/magento/media"
    
    if [[ -d "$media_dir" && $(find "$media_dir" -type f 2>/dev/null | wc -l) -gt 0 ]]; then
        tar -czf "${backup_file}" -C "$(dirname "$media_dir")" "$(basename "$media_dir")"
        chmod 600 "${backup_file}"
        
        local size=$(du -h "${backup_file}" | cut -f1)
        log_success "Media backup: ${backup_file} (${size})"
    else
        log_warn "No media files to backup"
    fi
}

backup_magento_code() {
    log_info "Backing up Magento code..."
    
    local backup_file="${BACKUP_DIR}/magento_${TIMESTAMP}.tar.gz"
    local code_dir="${PROJECT_ROOT}/magento"
    
    if [[ -d "$code_dir" && $(find "$code_dir" -type f 2>/dev/null | wc -l) -gt 0 ]]; then
        tar -czf "${backup_file}" -C "$(dirname "$code_dir")" "$(basename "$code_dir")"
        chmod 600 "${backup_file}"
        
        local size=$(du -h "${backup_file}" | cut -f1)
        log_success "Magento code backup: ${backup_file} (${size})"
    else
        log_warn "No Magento code to backup"
    fi
}

backup_elasticsearch() {
    log_info "Backing up Elasticsearch indices..."
    
    local backup_file="${BACKUP_DIR}/elasticsearch_${TIMESTAMP}.json.gz"
    
    curl -s http://localhost:9200/_aliases | gzip > "${backup_file}"
    chmod 600 "${backup_file}"
    
    local size=$(du -h "${backup_file}" | cut -f1)
    log_success "Elasticsearch indices backup: ${backup_file} (${size})"
}

backup_redis() {
    log_info "Backing up Redis data..."
    
    local backup_file="${BACKUP_DIR}/redis_${TIMESTAMP}.rdb"
    
    docker compose exec -T redis redis-cli -a "${REDIS_PASSWORD}" BGSAVE > /dev/null
    sleep 2
    
    docker cp magento_redis:/data/dump.rdb "${backup_file}"
    chmod 600 "${backup_file}"
    
    local size=$(du -h "${backup_file}" | cut -f1)
    log_success "Redis backup: ${backup_file} (${size})"
}

# =============================================================================
# RESTORE FUNCTIONS
# =============================================================================

restore_mysql() {
    local backup_file=$1
    
    log_warn "Restoring MySQL database from ${backup_file}..."
    read -p "This will overwrite existing data. Continue? (y/n) " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_warn "Restore cancelled"
        return 1
    fi
    
    if [[ $backup_file == *.gz ]]; then
        gunzip -c "${backup_file}" | docker compose exec -T mysql mysql \
            -u "${MYSQL_USER}" \
            -p"${MYSQL_PASSWORD}" \
            "${MYSQL_DATABASE}"
    else
        docker compose exec -T mysql mysql \
            -u "${MYSQL_USER}" \
            -p"${MYSQL_PASSWORD}" \
            "${MYSQL_DATABASE}" < "${backup_file}"
    fi
    
    log_success "MySQL restore completed"
}

restore_media() {
    local backup_file=$1
    local media_dir="${PROJECT_ROOT}/data/magento/media"
    
    log_warn "Restoring media files from ${backup_file}..."
    read -p "This will overwrite existing media. Continue? (y/n) " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_warn "Restore cancelled"
        return 1
    fi
    
    mkdir -p "$media_dir"
    tar -xzf "${backup_file}" -C "$(dirname "$media_dir")" --strip-components=1
    
    # Fix permissions
    find "$media_dir" -type d -exec chmod 755 {} \;
    find "$media_dir" -type f -exec chmod 644 {} \;
    
    log_success "Media restore completed"
}

restore_magento_code() {
    local backup_file=$1
    local code_dir="${PROJECT_ROOT}/magento"
    
    log_warn "Restoring Magento code from ${backup_file}..."
    read -p "This will overwrite existing code. Continue? (y/n) " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_warn "Restore cancelled"
        return 1
    fi
    
    mkdir -p "$code_dir"
    tar -xzf "${backup_file}" -C "$(dirname "$code_dir")" --strip-components=1
    
    log_success "Magento code restore completed"
}

restore_redis() {
    local backup_file=$1
    
    log_warn "Restoring Redis data from ${backup_file}..."
    read -p "This will overwrite existing session/cache data. Continue? (y/n) " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_warn "Restore cancelled"
        return 1
    fi
    
    docker compose exec -T redis redis-cli -a "${REDIS_PASSWORD}" FLUSHALL
    docker cp "${backup_file}" magento_redis:/data/dump.rdb
    docker compose exec -T redis redis-cli BGSAVE > /dev/null
    
    log_success "Redis restore completed"
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
    # Load environment
    if [[ ! -f "${PROJECT_ROOT}/.env" ]]; then
        log_error ".env file not found"
        exit 1
    fi
    source "${PROJECT_ROOT}/.env"
    
    # Check Docker is running
    if ! docker compose ps &>/dev/null; then
        log_error "Docker Compose is not running"
        exit 1
    fi
    
    local command=$1
    
    case "$command" in
        --mysql-only)
            log_info "Running MySQL-only backup..."
            backup_mysql
            ;;
        --media-only)
            log_info "Running media-only backup..."
            backup_media
            ;;
        --code-only)
            log_info "Running code-only backup..."
            backup_magento_code
            ;;
        --restore)
            local restore_file=$2
            if [[ -z "$restore_file" ]]; then
                log_error "Backup file not specified"
                exit 1
            fi
            log_info "Restoring from: $restore_file"
            restore_mysql "$restore_file"
            ;;
        *)
            # Full backup (default)
            log_info "Starting full backup..."
            backup_mysql
            backup_media
            backup_elasticsearch
            backup_redis
            
            # Create manifest
            local manifest="${BACKUP_DIR}/manifest_${TIMESTAMP}.txt"
            cat > "$manifest" << EOF
Full Backup Manifest
====================
Timestamp: ${TIMESTAMP}
Database: mysql_${TIMESTAMP}.sql.gz
Media: media_${TIMESTAMP}.tar.gz
Elasticsearch: elasticsearch_${TIMESTAMP}.json.gz
Redis: redis_${TIMESTAMP}.rdb

To restore a specific component:
  ./scripts/restore.sh <backup-file>

Backup directory: ${BACKUP_DIR}
EOF
            
            log_success "Full backup completed"
            log_info "Backup manifest: $manifest"
            ;;
    esac
}

main "$@"
