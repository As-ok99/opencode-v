#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

DEPS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DEPS_DIR/env.sh"
source "$DEPS_DIR/logging.sh"

# check_env - fail-fast sanity checks before touching the system.
check_env() {
    log_info "Checking environment..."

    if [[ "$(uname -m)" != "$OT_TARGET_ARCH" ]]; then
        log_err "Unsupported architecture: $(uname -m). Only $OT_TARGET_ARCH is supported."
        return 1
    fi

    if [[ -z "${OT_PREFIX:-}" || ! -d "$OT_PREFIX" ]]; then
        log_err "OT_PREFIX is not set or not a directory: ${OT_PREFIX:-<unset>}"
        return 1
    fi

    if [[ "$(id -u)" -eq 0 ]]; then
        log_err "Do not run as root in Termux."
        return 1
    fi

    if ! command -v pkg >/dev/null 2>&1; then
        log_warn "'pkg' not found: dependency auto-install will be skipped (not a Termux environment?)"
    fi

    log_ok "Environment check passed."
}

# Map a required command to the Termux package that provides it.
pkg_for_command() {
    case "$1" in
        sha256sum|install|mktemp|dirname|basename) printf 'coreutils\n' ;;
        awk)                                        printf 'gawk\n' ;;
        file)                                       printf 'file\n' ;;
        *)                                          printf '%s\n' "$1" ;;
    esac
}

# Collect packages needed for missing commands (deduplicated).
collect_missing_pkgs() {
    local -n _out="$1"
    shift

    local cmd pkg
    for cmd in "$@"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            pkg="$(pkg_for_command "$cmd")"
            [[ " ${_out[*]} " == *" $pkg "* ]] || _out+=("$pkg")
        fi
    done
}

# install_deps - install missing Termux packages, including the glibc layer.
install_deps() {
    log_info "Checking and installing dependencies..."

    if ! command -v pkg >/dev/null 2>&1; then
        local missing=()
        collect_missing_pkgs missing clang curl tar jq sha256sum install awk file
        if [[ ${#missing[@]} -gt 0 ]]; then
            log_err "Missing packages: ${missing[*]} — install them manually."
            return 1
        fi
        log_ok "All dependencies are already installed."
        return 0
    fi

    # ------------------------------------------------------------------
    # Phase 1: glibc layer. glibc-repo must be installed AND the package
    # lists refreshed before `pkg install glibc` can resolve the package.
    # ------------------------------------------------------------------
    local need_glibc=false
    if [[ "${OT_VARIANT:-glibc}" == "glibc" && ! -f "$OT_PREFIX/glibc/lib/ld-linux-aarch64.so.1" ]]; then
        need_glibc=true
    fi

    if [[ "$need_glibc" == "true" ]]; then
        log_info "Installing glibc repo (glibc-repo)..."
        if ! pkg install -y glibc-repo; then
            log_err "Failed to install glibc-repo"
            return 1
        fi

        log_info "Refreshing package lists for the glibc repository..."
        pkg update -y || log_warn "pkg update failed; continuing with the existing package lists."

        log_info "Installing glibc..."
        if ! pkg install -y glibc; then
            log_err "Failed to install glibc"
            return 1
        fi
        log_ok "glibc layer installed."
    fi

    # ------------------------------------------------------------------
    # Phase 2: remaining build/runtime tools.
    # ------------------------------------------------------------------
    local missing_pkgs=()
    collect_missing_pkgs missing_pkgs clang curl tar jq sha256sum install awk file patchelf

    if [[ ${#missing_pkgs[@]} -eq 0 ]]; then
        log_ok "All dependencies are already installed."
        return 0
    fi

    log_info "Installing missing packages: ${missing_pkgs[*]}"
    pkg update -y || log_warn "pkg update failed; continuing with the existing package lists."

    local p
    for p in "${missing_pkgs[@]}"; do
        log_info "pkg install -y $p"
        if ! pkg install -y "$p"; then
            log_err "Failed to install package: $p"
            return 1
        fi
    done

    log_ok "All dependencies are installed."
}
