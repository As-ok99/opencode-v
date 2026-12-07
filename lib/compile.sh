#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

COMPILE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$COMPILE_DIR/env.sh"
source "$COMPILE_DIR/logging.sh"

compile_helper() {
    log_info "Compiling helper bootstrapper..."

    clang -O2 -Wall -Wextra -Werror \
        -DOT_BIN_DIR="\"$OT_BIN_DIR\"" \
        -DOT_LIB_DIR="\"$OT_LIB_DIR\"" \
        -DCMD_NAME="\"$OT_CMD_NAME\"" \
        -DOT_PREFIX="\"$OT_PREFIX\"" \
        "$COMPILE_DIR/../src/helper.c" -o "$OT_PREFIX/bin/$OT_CMD_NAME"

    chmod +x "$OT_PREFIX/bin/$OT_CMD_NAME"
    log_ok "Helper compiled and installed to $OT_PREFIX/bin/$OT_CMD_NAME"
}
