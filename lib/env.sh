#!/data/data/com.termux/files/usr/bin/env bash
# set -euo pipefail  # Disabled for doctor.sh compatibility
IFS=$'\n\t'

# lib/env.sh - Single Source of Truth
[[ -n "${OT_ENV_LOADED:-}" ]] && return 0
export OT_ENV_LOADED=1

export OT_PROJECT_NAME="opencode-v"
export OT_CMD_NAME="opencode"
export OT_VERSION="2.4.5"

# Environment base paths (no hardcoded user paths)
export OT_PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
export OT_HOME="${HOME:-/data/data/com.termux/files/home}"

export OT_BIN_DIR="$OT_PREFIX/lib/$OT_PROJECT_NAME/bin"
export OT_LIB_DIR="$OT_PREFIX/lib/$OT_PROJECT_NAME/lib"
export OT_DATA_DIR="$OT_PREFIX/share/$OT_PROJECT_NAME"
export OT_CONFIG_DIR="$OT_HOME/.config/$OT_PROJECT_NAME"

export OT_GH_REPO="anomalyco/opencode"
export OT_TARGET_ARCH="aarch64"

# Variant: glibc (default for Termux) or musl
# Musl is not available in Termux package repository, so glibc is default
export OT_VARIANT="${OT_VARIANT:-glibc}"

# Auto-initialize version when sourced
init_version() {
    if [[ -z "$OT_VERSION" ]]; then
        if ! fetch_latest_version; then
            # Fallback to VERSION file - check multiple locations
            local script_dir
            script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
            local version_file=""

            # Check multiple possible locations for VERSION file
            for path in \
                "$script_dir/../VERSION" \
                "$script_dir/../../VERSION" \
                "${OT_PREFIX:-/data/data/com.termux/files/usr}/lib/opencode-v/VERSION" \
                "${OT_PREFIX:-/data/data/com.termux/files/usr}/share/opencode-v/VERSION"; do
                if [[ -f "$path" ]]; then
                    version_file="$path"
                    break
                fi
            done

            if [[ -n "$version_file" ]]; then
                OT_VERSION="$(cat "$version_file")"
                export OT_VERSION
            fi
        fi
    fi

    # Set URLs based on version and variant
    if [[ -n "$OT_VERSION" ]]; then
        set_urls_for_variant
    fi
}

# Set URLs based on variant (glibc or musl)
set_urls_for_variant() {
    local variant="${OT_VARIANT:-glibc}"

    case "$variant" in
        musl)
            export OT_BIN_URL="https://github.com/anomalyco/opencode/releases/download/v$OT_VERSION/opencode-linux-arm64-musl.tar.gz"
            export OT_VARIANT="musl"
            ;;
        glibc|*)
            export OT_BIN_URL="https://github.com/anomalyco/opencode/releases/download/v$OT_VERSION/opencode-linux-arm64.tar.gz"
            export OT_VARIANT="glibc"
            ;;
    esac

    export OT_SUMS_URL="https://github.com/anomalyco/opencode/releases/download/v$OT_VERSION/SHA256SUMS"
}

# Auto-detect best variant for current system
detect_best_variant() {
    # Check if binary is already installed and check its interpreter
    local bin_path="$OT_PREFIX/bin/opencode"
    if [[ -f "$bin_path" ]]; then
        if file "$bin_path" 2>/dev/null | grep -q "ld-musl-aarch64.so.1"; then
            echo "musl"
            return 0
        elif file "$bin_path" 2>/dev/null | grep -q "ld-linux-aarch64.so.1"; then
            echo "glibc"
            return 0
        fi
    fi

    # Check if musl is actually available and working
    if [[ -f "$PREFIX/lib/ld-musl-aarch64.so.1" ]] || [[ -f "$PREFIX/lib/libc.musl-aarch64.so.1" ]]; then
        # Verify musl dynamic linker actually works
        if "$PREFIX/lib/ld-musl-aarch64.so.1" --version >/dev/null 2>&1; then
            echo "musl"
            return 0
        fi
    fi

    # Check if glibc is explicitly installed
    if [[ -d "$PREFIX/glibc" ]] && [[ -f "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" ]]; then
        echo "glibc"
        return 0
    fi

    # Default to glibc (more commonly available in Termux)
    echo "glibc"
}

# Initialize version (try GitHub API first, fallback to VERSION file)
init_version() {
    if [[ -z "$OT_VERSION" ]]; then
        if ! fetch_latest_version; then
            # Fallback to VERSION file - check multiple locations
            local script_dir
            script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
            local version_file=""

            # Check multiple possible locations for VERSION file
            for path in \
                "$script_dir/../VERSION" \
                "$script_dir/../../VERSION" \
                "${OT_PREFIX:-/data/data/com.termux/files/usr}/lib/opencode-v/VERSION" \
                "${OT_PREFIX:-/data/data/com.termux/files/usr}/share/opencode-v/VERSION"; do
                if [[ -f "$path" ]]; then
                    version_file="$path"
                    break
                fi
            done

            if [[ -n "$version_file" ]]; then
                OT_VERSION="$(cat "$version_file")"
                export OT_VERSION
            fi
        fi
    fi

    # Auto-detect variant if not explicitly set
    if [[ -z "${OT_VARIANT:-}" || "${OT_VARIANT}" == "auto" ]]; then
        OT_VARIANT="$(detect_best_variant)"
        export OT_VARIANT
    fi

    # Set URLs based on version and variant
    if [[ -n "$OT_VERSION" ]]; then
        set_urls_for_variant
    fi
}

# Fetch latest version from GitHub API
fetch_latest_version() {
    local api_url="https://api.github.com/repos/$OT_GH_REPO/releases/latest"
    local version=""

    if command -v curl >/dev/null 2>&1; then
        # Use a timeout and handle rate limiting gracefully
        version=$(curl -sSL --max-time 10 "$api_url" 2>/dev/null | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || echo "")
    elif command -v wget >/dev/null 2>&1; then
        version=$(wget -qO- --timeout=10 "$api_url" 2>/dev/null | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || echo "")
    fi

    if [[ -n "$version" && "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        export OT_VERSION="$version"
        return 0
    fi

    return 1
}

# Auto-initialize version when sourced
init_version