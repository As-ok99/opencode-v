#!/data/data/com.termux/files/usr/bin/env bash
# set -euo pipefail  # Disabled: sourced by every script (doctor/migrate must not inherit -e)
IFS=$'\n\t'

# lib/env.sh - Single Source of Truth (OT_* namespace)
[[ -n "${OT_ENV_LOADED:-}" ]] && return 0
export OT_ENV_LOADED=1

# ---------------------------------------------------------------------------
# Identity
# ---------------------------------------------------------------------------
export OT_PROJECT_NAME="opencode-v"
export OT_CMD_NAME="opencode"

# ---------------------------------------------------------------------------
# Environment base paths (no hardcoded user paths)
# ---------------------------------------------------------------------------
export OT_PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
export OT_HOME="${HOME:-/data/data/com.termux/files/home}"

export OT_BASE_DIR="$OT_PREFIX/lib/$OT_PROJECT_NAME"
export OT_BIN_DIR="$OT_BASE_DIR/bin"
export OT_LIB_DIR="$OT_BASE_DIR/lib"
export OT_DATA_DIR="$OT_PREFIX/share/$OT_PROJECT_NAME"
export OT_CONFIG_DIR="$OT_HOME/.config/$OT_PROJECT_NAME"

export OT_BIN_FILE="$OT_BIN_DIR/opencode"
export OT_HELPER_BIN="$OT_PREFIX/bin/$OT_CMD_NAME"
export OT_INSTALLED_VERSION_FILE="$OT_BASE_DIR/VERSION"
export OT_DOCTOR_SCRIPT="$OT_BASE_DIR/doctor.sh"
export OT_MIGRATE_SCRIPT="$OT_LIB_DIR/migrate.sh"

# Shell completion / manpage destinations
export OT_BASH_COMP_FILE="$OT_PREFIX/share/bash-completion/completions/$OT_CMD_NAME"
export OT_ZSH_COMP_FILE="$OT_PREFIX/share/zsh/site-functions/_$OT_CMD_NAME"
export OT_FISH_COMP_FILE="$OT_PREFIX/share/fish/vendor_completions.d/$OT_CMD_NAME.fish"
export OT_MAN_FILE="$OT_PREFIX/share/man/man1/$OT_PROJECT_NAME.1"

# ---------------------------------------------------------------------------
# Upstream source
# ---------------------------------------------------------------------------
export OT_GH_REPO="anomalyco/opencode"
export OT_TARGET_ARCH="aarch64"

# Variant: glibc (default for Termux) or musl
# Musl is not available in Termux package repository, so glibc is default.
export OT_VARIANT="${OT_VARIANT:-glibc}"

# Version is never hardcoded: resolved from GitHub API, then VERSION file.
export OT_VERSION="${OT_VERSION:-}"

# ---------------------------------------------------------------------------
# Version resolution
# ---------------------------------------------------------------------------
# Locate the fallback VERSION file (repo checkout, then installed copy).
find_version_file() {
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

    local path
    for path in \
        "$script_dir/../VERSION" \
        "$script_dir/../../VERSION" \
        "$OT_INSTALLED_VERSION_FILE"; do
        if [[ -f "$path" ]]; then
            printf '%s\n' "$path"
            return 0
        fi
    done
    return 1
}

# Fetch latest upstream version from GitHub API.
# Never fails silently: returns non-zero so callers can fall back and log.
fetch_latest_version() {
    local api_url="https://api.github.com/repos/$OT_GH_REPO/releases/latest"
    local version=""

    if command -v curl >/dev/null 2>&1; then
        version=$(curl -fsSL --max-time 15 "$api_url" 2>/dev/null \
            | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || true)
    elif command -v wget >/dev/null 2>&1; then
        version=$(wget -qO- --timeout=15 "$api_url" 2>/dev/null \
            | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || true)
    fi

    if [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        OT_VERSION="$version"
        export OT_VERSION
        return 0
    fi
    return 1
}

# Resolve OT_VERSION -> OT_BIN_URL / OT_SUMS_URL.
# Idempotent; safe to call more than once. No network access if OT_VERSION set.
init_version() {
    if [[ -z "${OT_VERSION:-}" ]]; then
        if ! fetch_latest_version; then
            local version_file=""
            if version_file="$(find_version_file)"; then
                OT_VERSION="$(tr -d '[:space:]' < "$version_file")"
                export OT_VERSION
            fi
        fi
    fi

    if [[ -z "${OT_VERSION:-}" ]]; then
        return 1
    fi

    set_urls_for_variant
    return 0
}

# Build download URLs from resolved version + variant.
set_urls_for_variant() {
    local variant="${OT_VARIANT:-glibc}"

    case "$variant" in
        musl)
            export OT_BIN_URL="https://github.com/$OT_GH_REPO/releases/download/v$OT_VERSION/opencode-linux-arm64-musl.tar.gz"
            export OT_VARIANT="musl"
            ;;
        glibc|*)
            export OT_BIN_URL="https://github.com/$OT_GH_REPO/releases/download/v$OT_VERSION/opencode-linux-arm64.tar.gz"
            export OT_VARIANT="glibc"
            ;;
    esac

    export OT_SUMS_URL="https://github.com/$OT_GH_REPO/releases/download/v$OT_VERSION/SHA256SUMS"
    export OT_ASSET_NAME="${OT_BIN_URL##*/}"
}

# Read the version that is actually installed (empty when not installed).
installed_version() {
    if [[ -f "$OT_INSTALLED_VERSION_FILE" ]]; then
        tr -d '[:space:]' < "$OT_INSTALLED_VERSION_FILE"
        return 0
    fi
    if [[ -x "$OT_BIN_FILE" ]]; then
        "$OT_BIN_FILE" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
        return 0
    fi
    return 1
}

# Auto-detect the best variant for the current system.
detect_best_variant() {
    # 1. Installed binary wins: inspect its interpreter.
    if [[ -f "$OT_BIN_FILE" ]] && command -v file >/dev/null 2>&1; then
        if file "$OT_BIN_FILE" 2>/dev/null | grep -q "ld-musl-aarch64.so.1"; then
            printf 'musl\n'
            return 0
        elif file "$OT_BIN_FILE" 2>/dev/null | grep -q "ld-linux-aarch64.so.1"; then
            printf 'glibc\n'
            return 0
        fi
    fi

    # 2. musl present and actually usable.
    if [[ -f "$OT_PREFIX/lib/ld-musl-aarch64.so.1" ]] \
        && "$OT_PREFIX/lib/ld-musl-aarch64.so.1" --version >/dev/null 2>&1; then
        printf 'musl\n'
        return 0
    fi

    # 3. glibc layer installed (Termux default for this project).
    if [[ -f "$OT_PREFIX/glibc/lib/ld-linux-aarch64.so.1" ]]; then
        printf 'glibc\n'
        return 0
    fi

    printf 'glibc\n'
}

# Resolve OT_VARIANT=auto lazily (cheap, offline).
if [[ "${OT_VARIANT}" == "auto" ]]; then
    OT_VARIANT="$(detect_best_variant)"
    export OT_VARIANT
fi
