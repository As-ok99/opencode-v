#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/env.sh
source "$SCRIPT_DIR/lib/env.sh"
# shellcheck source=lib/logging.sh
source "$SCRIPT_DIR/lib/logging.sh"

# Remove a single file, reporting it.
remove_file() {
    local path="$1"
    if [[ -e "$path" || -L "$path" ]]; then
        log_info "Removing $path..."
        rm -f -- "$path"
    fi
}

# Remove a directory tree, reporting it.
remove_dir() {
    local path="$1"
    if [[ -d "$path" ]]; then
        log_info "Removing $path..."
        rm -rf -- "$path"
    fi
}

main() {
    print_banner
    log_warn "Starting uninstallation for $OT_PROJECT_NAME..."

    remove_file "$OT_HELPER_BIN"
    remove_file "$OT_BASH_COMP_FILE"
    remove_file "$OT_ZSH_COMP_FILE"
    remove_file "$OT_FISH_COMP_FILE"
    remove_file "$OT_MAN_FILE"

    remove_dir "$OT_DATA_DIR"
    remove_dir "$OT_BASE_DIR"

    # Drop now-empty parents only if they are empty.
    rmdir "$OT_PREFIX/lib/$OT_PROJECT_NAME" 2>/dev/null || true
    rmdir "$(dirname "$OT_BASH_COMP_FILE")" 2>/dev/null || true
    rmdir "$(dirname "$OT_ZSH_COMP_FILE")" 2>/dev/null || true
    rmdir "$(dirname "$OT_FISH_COMP_FILE")" 2>/dev/null || true
    rmdir "$(dirname "$OT_MAN_FILE")" 2>/dev/null || true

    # Config dir is user data: only remove when explicitly confirmed.
    if [[ -d "$OT_CONFIG_DIR" ]]; then
        if [[ -t 0 ]]; then
            echo -n "Do you want to remove configuration directory ($OT_CONFIG_DIR)? [y/N]: "
            read -r answer
            if [[ "$answer" =~ ^[Yy]$ ]]; then
                rm -rf -- "$OT_CONFIG_DIR"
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
