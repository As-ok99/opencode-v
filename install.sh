#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/env.sh"
source "$SCRIPT_DIR/lib/logging.sh"
source "$SCRIPT_DIR/lib/deps.sh"
source "$SCRIPT_DIR/lib/download.sh"
source "$SCRIPT_DIR/lib/compile.sh"

on_error() {
    local line="$1"
    log_err "Installation failed at line $line"
    exit 1
}
trap 'on_error $LINENO' ERR

main() {
    print_banner
    log_info "Starting installation for $OT_PROJECT_NAME (v$OT_VERSION)..."

    log_info "[1/4] Checking environment..."
    check_env
    log_ok "[1/4] Environment check passed."

    log_info "[2/4] Installing dependencies..."
    install_deps
    log_ok "[2/4] Dependencies installed."

    log_info "[3/4] Downloading binary..."
    download_bin
    log_ok "[3/4] Binary downloaded and extracted."

    log_info "[4/4] Compiling native bootstrapper..."
    compile_helper
    log_ok "[4/4] Native bootstrapper compiled."

    log_ok "$OT_PROJECT_NAME installed successfully! Run '$OT_CMD_NAME' to use it."
}

main "$@"
