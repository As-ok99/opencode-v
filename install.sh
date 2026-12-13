#!/data/data/com.termux/files/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

# `curl .../install.sh | bash` runs this script from STDIN: BASH_SOURCE[0] is
# UNSET there (and $0 is just "bash"), so it must never be referenced unguarded
# under `set -u`. Resolve the script dir only when a real file backs us.
SELF_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [[ -n "$SELF_PATH" && -f "$SELF_PATH" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "$SELF_PATH")" && pwd)"
fi
LIB_DIR="$SCRIPT_DIR/lib"

# ---------------------------------------------------------------------------
# Bootstrap mode: `curl .../install.sh | bash` has no lib/ next to it.
# In that case clone the repository to a temp dir and run the real installer.
# ---------------------------------------------------------------------------
if [[ ! -f "$LIB_DIR/env.sh" ]]; then
    SELF_REPO_URL="https://github.com/As-ok99/opencode-v.git"
    echo "[opencode] Bootstrap mode: fetching installer sources from $SELF_REPO_URL"

    if ! command -v git >/dev/null 2>&1; then
        echo "[opencode] [ERROR] git is required for the one-liner install: pkg install git" >&2
        exit 1
    fi

    boot_dir="$(mktemp -d)"
    status=0
    if ! git clone --depth 1 "$SELF_REPO_URL" "$boot_dir/opencode-v"; then
        echo "[opencode] [ERROR] failed to clone $SELF_REPO_URL" >&2
        rm -rf "$boot_dir"
        exit 1
    fi
    bash "$boot_dir/opencode-v/install.sh" "$@" || status=$?
    rm -rf "$boot_dir"
    exit "$status"
fi

# shellcheck source=lib/env.sh
source "$LIB_DIR/env.sh"
# shellcheck source=lib/logging.sh
source "$LIB_DIR/logging.sh"
# shellcheck source=lib/deps.sh
source "$LIB_DIR/deps.sh"
# shellcheck source=lib/download.sh
source "$LIB_DIR/download.sh"
# shellcheck source=lib/compile.sh
source "$LIB_DIR/compile.sh"
# shellcheck source=lib/completions.sh
source "$LIB_DIR/completions.sh"
# shellcheck source=lib/migrate.sh
source "$LIB_DIR/migrate.sh"

on_error() {
    local line="$1"
    log_err "Installation failed at line $line"
    exit 1
}

trap 'on_error $LINENO' ERR
trap 'download_cleanup' EXIT

# Install the manual page (if the source file is available).
install_manpage() {
    local man_file=""
    local path
    for path in \
        "$SCRIPT_DIR/man/$OT_PROJECT_NAME.1" \
        "$SCRIPT_DIR/lib/man/$OT_PROJECT_NAME.1" \
        "$(dirname "$SCRIPT_DIR")/man/$OT_PROJECT_NAME.1"; do
        if [[ -f "$path" ]]; then
            man_file="$path"
            break
        fi
    done

    if [[ -n "$man_file" ]]; then
        install -d "$(dirname "$OT_MAN_FILE")"
        install -m 644 "$man_file" "$OT_MAN_FILE"
        return 0
    fi

    log_warn "Manual page source not found, skipping"
    return 1
}

main() {
    if ! init_version; then
        log_err "Cannot determine which opencode release to install."
        log_err "Check your network, or pin it: OT_VERSION=2.5.1 ./install.sh"
        exit 1
    fi

    print_banner
    log_info "Starting installation for $OT_PROJECT_NAME (opencode v$OT_VERSION, variant: ${OT_VARIANT:-glibc})..."

    log_info "[1/7] Checking environment..."
    check_env
    log_ok "[1/7] Environment check passed."

    log_info "[2/7] Installing dependencies..."
    install_deps
    log_ok "[2/7] Dependencies installed."

    log_info "[3/7] Downloading binary..."
    download_bin
    log_ok "[3/7] Binary downloaded, verified and extracted."

    log_info "[4/7] Compiling native bootstrapper..."
    compile_helper
    log_ok "[4/7] Native bootstrapper compiled."

    log_info "[5/7] Generating shell completions..."
    generate_completions all
    log_ok "[5/7] Shell completions generated."

    log_info "[6/7] Installing manual page..."
    if install_manpage; then
        log_ok "[6/7] Manual page installed to $OT_MAN_FILE."
    else
        log_warn "[6/7] Manual page not installed (source missing)."
    fi

    log_info "[7/7] Running config migration..."
    if run_migration false false; then
        log_ok "[7/7] Config migration completed."
    else
        log_warn "[7/7] Config migration skipped (non-fatal)."
    fi

    log_ok "$OT_PROJECT_NAME v$OT_VERSION installed successfully! Run '$OT_CMD_NAME' to use it."
}

main "$@"
