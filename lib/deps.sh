#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

DEPS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DEPS_DIR/env.sh"
source "$DEPS_DIR/logging.sh"

check_env() {
    log_info "Checking environment..."
    if [[ "$(uname -m)" != "$OT_TARGET_ARCH" ]]; then
        log_err "Unsupported architecture: $(uname -m). Only $OT_TARGET_ARCH is supported."
        exit 1
    fi

    if [[ -z "${OT_PREFIX:-}" || ! -d "$OT_PREFIX" ]]; then
        log_err "OT_PREFIX is not set or not a directory."
        exit 1
    fi

    if [[ "$(id -u)" -eq 0 ]]; then
        log_err "Do not run as root in Termux."
        exit 1
    fi
    log_ok "Environment check passed."
}

install_deps() {
    log_info "Checking and installing dependencies..."

    local missing_pkgs=()

    for cmd in clang curl tar; do
        if ! command -v "$cmd" &>/dev/null; then
            missing_pkgs+=("$cmd")
        fi
    done

    if [[ ! -d "$OT_PREFIX/glibc" ]]; then
        missing_pkgs+=("glibc-repo" "glibc")
    fi

    if [[ ${#missing_pkgs[@]} -gt 0 ]]; then
        log_info "Installing missing packages: ${missing_pkgs[*]}"
        pkg update -y || true
        for p in "${missing_pkgs[@]}"; do
            pkg install -y "$p"
        done
    fi

    log_ok "All dependencies are installed."
}
