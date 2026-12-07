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
source "$LIB_DIR/migrate.sh"

on_error() {
    local line="$1"
    log_err "Installation failed at line $line"
    exit 1
}
trap 'on_error $LINENO' ERR

main() {
    print_banner
    log_info "Starting installation for $OT_PROJECT_NAME (v$OT_VERSION)..."

    log_info "[1/7] Checking environment..."
    check_env
    log_ok "[1/7] Environment check passed."

    log_info "[2/7] Installing dependencies..."
    install_deps
    log_ok "[2/7] Dependencies installed."

    log_info "[3/7] Downloading binary..."
    download_bin
    log_ok "[3/7] Binary downloaded and extracted."

    log_info "[4/7] Compiling native bootstrapper..."
    compile_helper
    log_ok "[4/7] Native bootstrapper compiled."

    log_info "[5/7] Generating shell completions..."
    generate_completions all
    log_ok "[5/7] Shell completions generated."

    log_info "[6/7] Installing manual page..."
    install_manpage
    log_ok "[6/7] Manual page installed."

    log_info "[7/7] Running config migration..."
    run_migration false false
    log_ok "[7/7] Config migration completed."

    log_ok "$OT_PROJECT_NAME installed successfully! Run '$OT_CMD_NAME' to use it."
}

# Install manual page
install_manpage() {
    local man_dir="$OT_PREFIX/share/man/man1"
    # Try multiple locations for the man page
    local man_file=""
    for path in \
        "$SCRIPT_DIR/man/opencode-v.1" \
        "$SCRIPT_DIR/lib/man/opencode-v.1" \
        "$(dirname "$SCRIPT_DIR")/man/opencode-v.1"; do
        if [[ -f "$path" ]]; then
            man_file="$path"
            break
        fi
    done

    if [[ -n "$man_file" && -f "$man_file" ]]; then
        mkdir -p "$man_dir"
        cp "$man_file" "$man_dir/opencode-v.1"
        log_ok "Manual page installed to $man_dir/opencode-v.1"
    else
        log_warn "Manual page source not found, skipping"
    fi
}

main "$@"
