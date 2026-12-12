#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/env.sh
source "$SCRIPT_DIR/lib/env.sh"
# shellcheck source=lib/logging.sh
source "$SCRIPT_DIR/lib/logging.sh"
# shellcheck source=lib/deps.sh
source "$SCRIPT_DIR/lib/deps.sh"
# shellcheck source=lib/download.sh
source "$SCRIPT_DIR/lib/download.sh"
# shellcheck source=lib/compile.sh
source "$SCRIPT_DIR/lib/compile.sh"
# shellcheck source=lib/completions.sh
source "$SCRIPT_DIR/lib/completions.sh"

trap 'download_cleanup' EXIT

main() {
    local force=false
    if [[ "${1:-}" == "--force" ]]; then
        force=true
    fi

    print_banner
    log_info "Checking updates for $OT_CMD_NAME..."
    check_env

    if ! init_version; then
        log_err "Cannot determine the latest opencode release (network + VERSION fallback failed)."
        exit 1
    fi

    local current_version=""
    current_version="$(installed_version || true)"

    log_info "Installed version: ${current_version:-not installed}"
    log_info "Available version: $OT_VERSION (variant: ${OT_VARIANT:-glibc})"

    if [[ "$force" != "true" && "$current_version" == "$OT_VERSION" && -x "$OT_BIN_FILE" ]]; then
        log_ok "$OT_CMD_NAME is already up-to-date (v$current_version)."
        log_info "Use './update.sh --force' to re-download and refresh scripts."
        exit 0
    fi

    log_info "Updating $OT_CMD_NAME to v$OT_VERSION..."
    download_bin

    # Rebuild the bootstrapper so it always matches the current layout.
    if [[ -f "$SCRIPT_DIR/src/helper.c" ]] && command -v clang >/dev/null 2>&1; then
        compile_helper
    else
        log_warn "clang or src/helper.c not available; keeping the existing bootstrapper."
    fi

    # Refresh completions (they live outside the install dir).
    generate_completions all

    log_ok "$OT_CMD_NAME updated successfully to v$OT_VERSION!"
}

main "$@"
