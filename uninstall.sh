#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/env.sh"
source "$SCRIPT_DIR/lib/logging.sh"

main() {
    print_banner
    log_warn "Starting uninstallation for $OT_PROJECT_NAME..."

    # Delete binary in $OT_PREFIX/bin
    if [[ -f "$OT_PREFIX/bin/$OT_CMD_NAME" ]]; then
        log_info "Removing executable $OT_PREFIX/bin/$OT_CMD_NAME..."
        rm -f "$OT_PREFIX/bin/$OT_CMD_NAME"
    fi

    # Delete installation directories
    if [[ -d "$OT_BIN_DIR" ]]; then
        log_info "Removing $OT_BIN_DIR..."
        rm -rf "$OT_BIN_DIR"
    fi

    if [[ -d "$OT_LIB_DIR" ]]; then
        log_info "Removing $OT_LIB_DIR..."
        rm -rf "$OT_LIB_DIR"
    fi

    if [[ -d "$OT_DATA_DIR" ]]; then
        log_info "Removing $OT_DATA_DIR..."
        rm -rf "$OT_DATA_DIR"
    fi

    # Remove parent lib dir if empty
    local parent_lib="$OT_PREFIX/lib/$OT_PROJECT_NAME"
    if [[ -d "$parent_lib" ]]; then
        rmdir "$parent_lib" 2>/dev/null || true
    fi

    # Remove config dir (prompt or non-interactive)
    if [[ -d "$OT_CONFIG_DIR" ]]; then
        if [[ -t 0 ]]; then
            echo -n "Do you want to remove configuration directory ($OT_CONFIG_DIR)? [y/N]: "
            read -r answer
            if [[ "$answer" =~ ^[Yy]$ ]]; then
                rm -rf "$OT_CONFIG_DIR"
                log_ok "Removed configuration directory."
            else
                log_info "Keeping configuration directory."
            fi
        else
            log_info "Non-interactive session: keeping configuration directory ($OT_CONFIG_DIR)."
        fi
    fi

    log_ok "$OT_PROJECT_NAME uninstalled cleanly."
}

main "$@"
