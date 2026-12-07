#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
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
export OT_BIN_URL="https://github.com/anomalyco/opencode/releases/download/v$OT_VERSION/opencode-linux-arm64.tar.gz"
export OT_SUMS_URL="https://github.com/anomalyco/opencode/releases/download/v$OT_VERSION/SHA256SUMS"
export OT_TARGET_ARCH="aarch64"
