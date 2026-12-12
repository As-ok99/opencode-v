#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

COMPILE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$COMPILE_DIR/env.sh"
source "$COMPILE_DIR/logging.sh"

compile_helper() {
    log_info "Compiling helper bootstrapper..."

    # Pass variant to compiler as numeric define (0=glibc, 1=musl)
    local variant_define=0
    if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
        variant_define=1
    fi

    mkdir -p "$(dirname "$OT_HELPER_BIN")"

    clang -O2 -Wall -Wextra -Werror \
        -DOT_VARIANT_MUSL=$variant_define \
        -DOT_BIN_DIR="\"$OT_BIN_DIR\"" \
        -DOT_LIB_DIR="\"$OT_LIB_DIR\"" \
        -DCMD_NAME="\"$OT_CMD_NAME\"" \
        -DOT_PREFIX="\"$OT_PREFIX\"" \
        "$COMPILE_DIR/../src/helper.c" -o "$OT_HELPER_BIN"

    chmod 755 "$OT_HELPER_BIN"
    log_ok "Helper compiled and installed to $OT_HELPER_BIN (variant: ${OT_VARIANT:-glibc})"
}