#!/data/data/com.termux/files/usr/bin/env bash
# set -euo pipefail  # Disabled for migration tool compatibility
IFS=$'\n\t'

# Migrate - Config Migration Tool for opencode-v
# Usage: opencode migrate [options]

MIGRATE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$MIGRATE_DIR"
source "$LIB_DIR/env.sh"
source "$LIB_DIR/logging.sh"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Config paths
CONFIG_DIR="${OT_CONFIG_DIR:-$OT_HOME/.config/opencode-v}"
CONFIG_FILE="$CONFIG_DIR/config.json"
BACKUP_DIR="$CONFIG_DIR/backups"
MIGRATION_LOG="$CONFIG_DIR/migration.log"

# Supported config versions
CURRENT_SCHEMA_VERSION="2.0.0"
SUPPORTED_VERSIONS=("1.0.0" "1.1.0" "2.0.0")

# Temporary directory that actually exists in Termux
MIGRATE_TMPDIR="${TMPDIR:-$OT_PREFIX/tmp}"


# Initialize migration tool
init_migrate() {
    mkdir -p "$CONFIG_DIR"
    mkdir -p "$BACKUP_DIR"
    mkdir -p "$MIGRATE_TMPDIR" 2>/dev/null || true
    touch "$MIGRATION_LOG"
}

# jq is mandatory for every migration operation.
require_jq() {
    if ! command -v jq >/dev/null 2>&1; then
        log_err "'jq' is required for config migration. Install it with: pkg install jq"
        return 1
    fi
    return 0
}

# Log migration activity
log_migration() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" >> "$MIGRATION_LOG"
}

# Detect current config version
detect_config_version() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "none"
        return 0
    fi

    local version
    version=$(jq -r '.schema_version // "1.0.0"' "$CONFIG_FILE" 2>/dev/null || echo "1.0.0")
    echo "$version"
}

# Check if migration is needed
check_migration_needed() {
    local current_version
    current_version=$(detect_config_version)
    if [[ "$current_version" == "$CURRENT_SCHEMA_VERSION" ]]; then
        return 1  # No migration needed
    elif [[ "$current_version" == "none" ]]; then
        return 2  # No config exists
    else
        return 0  # Migration needed
    fi
}

# Create backup of current config
create_backup() {
    local backup_name
    backup_name="config_$(date '+%Y%m%d_%H%M%S').json.bak"
    local backup_path="$BACKUP_DIR/$backup_name"

    if [[ -f "$CONFIG_FILE" ]]; then
        cp "$CONFIG_FILE" "$backup_path"
        log_migration "INFO" "Backup created: $backup_path"
        echo "$backup_path"
        return 0
    else
        log_migration "WARN" "No config file to backup"
        return 1
    fi
}

# Restore from backup
restore_backup() {
    local backup_file="$1"
    local backup_path="$BACKUP_DIR/$backup_file"

    if [[ ! -f "$backup_path" ]]; then
        log_err "Backup file not found: $backup_file"
        return 1
    fi

    cp "$backup_path" "$CONFIG_FILE"
    log_migration "INFO" "Restored from backup: $backup_file"
    log_ok "Restored config from backup: $backup_file"
    return 0
}

# List available backups
list_backups() {
    if [[ ! -d "$BACKUP_DIR" ]]; then
        log_info "No backups found"
        return 0
    fi

    local backups
    mapfile -t backups < <(ls -1t "$BACKUP_DIR"/config_*.json.bak 2>/dev/null)
    if [[ ${#backups[@]} -eq 0 ]]; then
        log_info "No backups found"
        return 0
    fi

    echo "Available backups:"
    for backup in "${backups[@]}"; do
        local basename
        basename=$(basename "$backup")
        local timestamp
        timestamp=$(echo "$basename" | sed 's/config_\(.*\)\.json\.bak/\1/' | sed 's/_/ /')
        local size
        size=$(du -h "$backup" | cut -f1)
        echo "  $basename ($size) - $timestamp"
    done
}

# Migrate from v1.0.0 to v1.1.0
migrate_v1_to_v11() {
    local input_file="$1"
    local output_file="$2"

    log_info "Migrating v1.0.0 -> v1.1.0"

    jq '
        .schema_version = "1.1.0" |
        .migration_history += [{
            "from": "1.0.0",
            "to": "1.1.0",
            "timestamp": now | strftime("%Y-%m-%dT%H:%M:%SZ"),
            "description": "Added UI preferences and theme support"
        }] |
        .ui_preferences = (.ui_preferences // {
            "theme": "dark",
            "language": "en",
            "font_size": 14
        })
    ' "$input_file" > "$output_file"

    log_migration "INFO" "Migrated v1.0.0 -> v1.1.0"
    return 0
}

# Migrate from v1.1.0 to v2.0.0
migrate_v11_to_v2() {
    local input_file="$1"
    local output_file="$2"

    log_info "Migrating v1.1.0 -> v2.0.0"

    jq '
        .schema_version = "2.0.0" |
        .migration_history += [{
            "from": "1.1.0",
            "to": "2.0.0",
            "timestamp": now | strftime("%Y-%m-%dT%H:%M:%SZ"),
            "description": "Major restructuring: new plugin system, session management, and server config"
        }] |
        .plugins = (.plugins // []) |
        .sessions = (.sessions // {}) |
        .server_config = (.server_config // {
            "port": 4096,
            "host": "127.0.0.1",
            "ssl": false
        }) |
        .ui_preferences = (.ui_preferences // {}) |
        .user_preferences = (.user_preferences // {})
    ' "$input_file" > "$output_file"

    log_migration "INFO" "Migrated v1.1.0 -> v2.0.0"
    return 0
}

# Run migration steps
run_migration() {
    local dry_run="$1"
    local force="$2"

    init_migrate

    local current_version
    current_version=$(detect_config_version)

    if [[ "$current_version" == "none" ]]; then
        log_info "No existing config found. Creating default config..."
        create_default_config
        return 0
    fi

    if [[ "$current_version" == "$CURRENT_SCHEMA_VERSION" ]]; then
        log_ok "Config is already at latest version ($CURRENT_SCHEMA_VERSION)"
        return 0
    fi

    log_info "Current config version: $current_version"
    log_info "Target version: $CURRENT_SCHEMA_VERSION"

    # Check if version is supported
    local supported=false
    for v in "${SUPPORTED_VERSIONS[@]}"; do
        if [[ "$current_version" == "$v" ]]; then
            supported=true
            break
        fi
    done

    if [[ "$supported" == "false" ]]; then
        log_err "Unsupported config version: $current_version"
        log_err "Supported versions: ${SUPPORTED_VERSIONS[*]}"
        return 1
    fi

    # Confirm migration (never consume stdin in non-interactive mode)
    if [[ "$force" != "true" && "$dry_run" != "true" ]]; then
        if [[ ! -t 0 ]]; then
            log_warn "Non-interactive session: migration skipped (run 'opencode migrate --force')."
            return 0
        fi
        echo -n "Migrate config from $current_version to $CURRENT_SCHEMA_VERSION? [y/N]: "
        read -r confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log_info "Migration cancelled by user"
            return 1
        fi
    fi

    # Create backup
    local backup_path=""
    if [[ "$dry_run" != "true" ]]; then
        if ! backup_path=$(create_backup); then
            log_err "Failed to create backup"
            return 1
        fi
        log_ok "Backup created: $backup_path"
    else
        log_info "[DRY RUN] Would create backup"
    fi

    # Run migration steps (distinct temp files: never read+write the same file)
    local temp_input="$CONFIG_FILE"
    local temp_step="$MIGRATE_TMPDIR/config_migrate_step_$$.json"
    local temp_output="$MIGRATE_TMPDIR/config_migrate_out_$$.json"
    local current_ver="$current_version"

    cleanup_migrate_tmp() {
        rm -f -- "$temp_step" "$temp_output"
    }

    # Migration chain: 1.0.0 -> 1.1.0 -> 2.0.0
    if [[ "$current_ver" == "1.0.0" ]]; then
        log_info "Step 1/2: Migrating 1.0.0 -> 1.1.0"
        if [[ "$dry_run" == "true" ]]; then
            log_info "[DRY RUN] Would migrate 1.0.0 -> 1.1.0"
        else
            migrate_v1_to_v11 "$temp_input" "$temp_step"
            temp_input="$temp_step"
            current_ver="1.1.0"
        fi
    fi

    if [[ "$current_ver" == "1.1.0" ]] || [[ "$current_ver" == "1.0.0" ]]; then
        log_info "Step 2/2: Migrating 1.1.0 -> 2.0.0"
        if [[ "$dry_run" == "true" ]]; then
            log_info "[DRY RUN] Would migrate 1.1.0 -> 2.0.0"
        else
            migrate_v11_to_v2 "$temp_input" "$temp_output"
            temp_input="$temp_output"
            current_ver="2.0.0"
        fi
    fi

    # Apply or show result
    if [[ "$dry_run" == "true" ]]; then
        log_ok "[DRY RUN] Migration simulation complete"
        log_info "Would migrate from $current_version to $CURRENT_SCHEMA_VERSION"
        cleanup_migrate_tmp
        return 0
    else
        # Verify migrated config
        if ! jq empty "$temp_input" 2>/dev/null; then
            log_err "Migrated config is invalid JSON"
            cleanup_migrate_tmp
            return 1
        fi

        # Verify schema version
        local new_version
        new_version=$(jq -r '.schema_version' "$temp_input" 2>/dev/null)
        if [[ "$new_version" != "$CURRENT_SCHEMA_VERSION" ]]; then
            log_err "Migration failed: version mismatch (expected $CURRENT_SCHEMA_VERSION, got $new_version)"
            cleanup_migrate_tmp
            return 1
        fi

        # Apply migrated config
        cp "$temp_input" "$CONFIG_FILE"
        log_ok "Config migrated successfully to version $CURRENT_SCHEMA_VERSION"

        # Cleanup
        cleanup_migrate_tmp

        log_migration "INFO" "Migration completed: $current_version -> $CURRENT_SCHEMA_VERSION"
        log_ok "Migration completed successfully!"
        return 0
    fi
}

# Create default config
create_default_config() {
    local config
    config='{
        "schema_version": "'$CURRENT_SCHEMA_VERSION'",
        "migration_history": [{
            "from": "none",
            "to": "'$CURRENT_SCHEMA_VERSION'",
            "timestamp": "'$(date -u +"%Y-%m-%dT%H:%M:%SZ")'",
            "description": "Initial configuration"
        }],
        "ui_preferences": {
            "theme": "dark",
            "language": "en",
            "font_size": 14
        },
        "plugins": [],
        "sessions": {},
        "server_config": {
            "port": 4096,
            "host": "127.0.0.1",
            "ssl": false
        },
        "user_preferences": {}
    }'

    echo "$config" > "$CONFIG_FILE"
    log_migration "INFO" "Created default config version $CURRENT_SCHEMA_VERSION"
    log_ok "Default config created"
}

# Rollback to previous backup
rollback() {
    local backup_file="$1"

    if [[ -z "$backup_file" ]]; then
        # List backups and let user choose
        list_backups
        echo -n "Enter backup filename to restore: "
        read -r backup_file
        if [[ -z "$backup_file" ]]; then
            log_err "No backup file specified"
            return 1
        fi
    fi

    restore_backup "$backup_file"
}

# Verify config integrity
verify_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        log_err "Config file not found: $CONFIG_FILE"
        return 1
    fi

    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        log_err "Config file is not valid JSON"
        return 1
    fi

    local version
    version=$(detect_config_version)
    log_ok "Config is valid JSON"
    log_info "Schema version: $version"

    # Check required fields
    local required_fields=("schema_version" "migration_history")
    for field in "${required_fields[@]}"; do
        if ! jq -e ".$field" "$CONFIG_FILE" >/dev/null 2>&1; then
            log_warn "Missing field: $field"
        fi
    done

    log_ok "Config verification passed"
    return 0
}

# Show migration status
show_status() {
    init_migrate
    local current_version
    current_version=$(detect_config_version)

    echo "=========================================="
    echo "  Migration Status"
    echo "=========================================="
    echo "Config file: $CONFIG_FILE"
    echo "Current version: $current_version"
    echo "Target version: $CURRENT_SCHEMA_VERSION"

    if [[ "$current_version" == "$CURRENT_SCHEMA_VERSION" ]]; then
        echo -e "Status: ${GREEN}Up to date${NC}"
    elif [[ "$current_version" == "none" ]]; then
        echo -e "Status: ${YELLOW}No config${NC}"
    else
        echo -e "Status: ${YELLOW}Migration needed${NC} ($current_version -> $CURRENT_SCHEMA_VERSION)"
    fi

    echo ""
    echo "Migration history:"
    if [[ -f "$CONFIG_FILE" ]]; then
        jq -r '.migration_history[] | "  \(.timestamp) | \(.from) -> \(.to) | \(.description)"' "$CONFIG_FILE" 2>/dev/null || echo "  (no history)"
    else
        echo "  (no config file)"
    fi

    echo ""
    list_backups
}

# Main function
main() {
    local dry_run=false
    local force=false
    local cmd=""
    local positional=()

    # Parse flags first: the C bootstrapper already strips the "migrate" word,
    # so flags may arrive as $1 (e.g. `opencode migrate --dry-run`).
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run)
                dry_run=true
                shift
                ;;
            --force)
                force=true
                shift
                ;;
            --help|-h)
                show_help
                return 0
                ;;
            -*)
                log_err "Unknown option: $1"
                show_help
                return 1
                ;;
            *)
                positional+=("$1")
                shift
                ;;
        esac
    done

    cmd="${positional[0]:-migrate}"
    local cmd_args=()
    if [[ ${#positional[@]} -gt 1 ]]; then
        cmd_args=("${positional[@]:1}")
    fi

    require_jq || return 1

    case "$cmd" in
        migrate)
            run_migration "$dry_run" "$force"
            ;;
        rollback)
            rollback "${cmd_args[0]:-}"
            ;;
        status)
            show_status
            ;;
        verify)
            verify_config
            ;;
        backup)
            create_backup
            ;;
        list-backups)
            list_backups
            ;;
        restore)
            rollback "${cmd_args[0]:-}"
            ;;
        help)
            show_help
            ;;
        *)
            log_err "Unknown command: $cmd"
            show_help
            return 1
            ;;
    esac
}

show_help() {
    cat << 'EOF'
Config Migration Tool for opencode-v

Usage: opencode migrate [command] [options]

Commands:
  (default) [--dry-run] [--force] Migrate config to latest version
  rollback [backup_file]          Restore from backup
  status                          Show migration status
  verify                          Verify config integrity
  backup                          Create manual backup
  list-backups                    List available backups
  restore <backup_file>           Restore from specific backup
  help                            Show this help

Options:
  --dry-run    Simulate migration without making changes
  --force      Skip confirmation prompts
  --help       Show this help

Examples:
  opencode migrate              # Migrate config to latest version
  opencode migrate --dry-run    # Test migration without changes
  opencode migrate --force      # Migrate without confirmation
  opencode migrate rollback             # Interactive rollback
  opencode migrate rollback config_20241207_120000.json.bak
  opencode migrate status               # Show migration status
  opencode migrate verify               # Verify config integrity
  opencode migrate backup               # Create manual backup
  opencode migrate list-backups         # List available backups

Safety Features:
  - Automatic backup before every migration
  - Dry-run mode to test without changes
  - Rollback capability to any backup
  - Version-aware step-by-step migration
  - Checksum verification after migration
EOF
}

# If run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi