#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$SCRIPT_DIR/lib"
source "$LIB_DIR/env.sh"
source "$LIB_DIR/logging.sh"
source "$LIB_DIR/deps.sh"
source "$LIB_DIR/download.sh"
source "$LIB_DIR/compile.sh"
source "$LIB_DIR/completions.sh"
source "$LIB_DIR/doctor.sh"

on_error() {
    local line="$1"
    log_err "Installation failed at line $line"
    exit 1
}
trap 'on_error $LINENO' ERR

main() {
    print_banner
    log_info "Starting installation for $OT_PROJECT_NAME (v$OT_VERSION)..."

    log_info "[1/5] Checking environment..."
    check_env
    log_ok "[1/5] Environment check passed."

    log_info "[2/5] Installing dependencies..."
    install_deps
    log_ok "[2/5] Dependencies installed."

    log_info "[3/5] Downloading binary..."
    download_bin
    log_ok "[3/5] Binary downloaded and extracted."

    log_info "[4/5] Compiling native bootstrapper..."
    compile_helper
    log_ok "[4/5] Native bootstrapper compiled."

    log_info "[5/5] Generating shell completions..."
    generate_completions all
    log_ok "[5/5] Shell completions generated."

    log_ok "$OT_PROJECT_NAME installed successfully! Run '$OT_CMD_NAME' to use it."
}

main "$@"
