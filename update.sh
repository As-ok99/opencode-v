#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/env.sh"
source "$SCRIPT_DIR/lib/logging.sh"
source "$SCRIPT_DIR/lib/download.sh"

main() {
    print_banner
    log_info "Checking updates for $OT_CMD_NAME..."

    local installed_version=""
    if [[ -f "$SCRIPT_DIR/VERSION" ]]; then
        installed_version="$(cat "$SCRIPT_DIR/VERSION")"
    fi

    log_info "Installed version: $installed_version"
    log_info "Available version: $OT_VERSION"

    if [[ "$installed_version" == "$OT_VERSION" && -f "$OT_BIN_DIR/opencode" ]]; then
        log_ok "$OT_CMD_NAME is already up-to-date (v$installed_version)."
        exit 0
    fi

    log_info "Updating $OT_CMD_NAME to v$OT_VERSION..."
    download_bin
    log_ok "$OT_CMD_NAME updated successfully to v$OT_VERSION!"
}

main "$@"
