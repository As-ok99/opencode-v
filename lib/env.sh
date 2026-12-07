#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# lib/env.sh - Single Source of Truth
[[ -n "${OT_ENV_LOADED:-}" ]] && return 0
export OT_ENV_LOADED=1

export OT_PROJECT_NAME="opencode-v"
export OT_CMD_NAME="opencode"

# Environment base paths (no hardcoded user paths)
export OT_PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
export OT_HOME="${HOME:-/data/data/com.termux/files/home}"

export OT_BIN_DIR="$OT_PREFIX/lib/$OT_PROJECT_NAME/bin"
export OT_LIB_DIR="$OT_PREFIX/lib/$OT_PROJECT_NAME/lib"
export OT_DATA_DIR="$OT_PREFIX/share/$OT_PROJECT_NAME"
export OT_CONFIG_DIR="$OT_HOME/.config/$OT_PROJECT_NAME"

export OT_GH_REPO="anomalyco/opencode"
export OT_TARGET_ARCH="aarch64"

# Version will be set by fetch_latest_version() or from VERSION file
export OT_VERSION="${OT_VERSION:-}"
export OT_BIN_URL=""
export OT_SUMS_URL=""

# Fetch latest version from GitHub API
fetch_latest_version() {
    local api_url="https://api.github.com/repos/$OT_GH_REPO/releases/latest"
    local version=""

    if command -v curl >/dev/null 2>&1; then
        version=$(curl -sSL "$api_url" | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//')
    elif command -v wget >/dev/null 2>&1; then
        version=$(wget -qO- "$api_url" | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//')
    fi

    if [[ -n "$version" && "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        export OT_VERSION="$version"
        export OT_BIN_URL="https://github.com/$OT_GH_REPO/releases/download/v$version/opencode-linux-arm64.tar.gz"
        export OT_SUMS_URL="https://github.com/$OT_GH_REPO/releases/download/v$version/SHA256SUMS"
        return 0
    fi

    return 1
}

# Initialize version (try GitHub API first, fallback to VERSION file)
init_version() {
    if [[ -z "$OT_VERSION" ]]; then
        if ! fetch_latest_version; then
            # Fallback to VERSION file
            local script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
            if [[ -f "$script_dir/../VERSION" ]]; then
                export OT_VERSION="$(cat "$script_dir/../VERSION")"
            fi
        fi
    fi

    # Set URLs based on version
    if [[ -n "$OT_VERSION" ]]; then
        export OT_BIN_URL="https://github.com/$OT_GH_REPO/releases/download/v$OT_VERSION/opencode-linux-arm64.tar.gz"
        export OT_SUMS_URL="https://github.com/$OT_GH_REPO/releases/download/v$OT_VERSION/SHA256SUMS"
    fi
}

# Auto-initialize version when sourced
init_version