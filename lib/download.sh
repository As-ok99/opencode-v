#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

DL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DL_DIR/env.sh"
source "$DL_DIR/logging.sh"

# Initialize version (fetch from GitHub API or fallback to VERSION file)
init_version

# Global temp dir for cleanup trap
DOWNLOAD_TMP_DIR=""

download_bin() {
    log_info "Downloading $OT_CMD_NAME release..."

    DOWNLOAD_TMP_DIR="$(mktemp -d)"

    # Use a cleanup function with RETURN trap
    cleanup() {
        [[ -n "$DOWNLOAD_TMP_DIR" ]] && rm -rf "$DOWNLOAD_TMP_DIR"
        DOWNLOAD_TMP_DIR=""
    }
    trap cleanup RETURN

    local archive_file="$DOWNLOAD_TMP_DIR/archive.tar.gz"
    local sums_file="$DOWNLOAD_TMP_DIR/SHA256SUMS"

    log_info "Fetching archive from $OT_BIN_URL"
    curl -sSL "$OT_BIN_URL" -o "$archive_file"

    log_info "Fetching checksums from $OT_SUMS_URL"
    curl -sSL "$OT_SUMS_URL" -o "$sums_file"

    log_info "Verifying SHA256 checksum..."
    local expected_hash
    # Determine asset name based on variant
    local asset_name="opencode-linux-arm64.tar.gz"
    if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
        asset_name="opencode-linux-arm64-musl.tar.gz"
    fi
    local expected_hash
    expected_hash="$(grep "$asset_name" "$sums_file" | awk '{print $1}')"

    if [[ -z "$expected_hash" ]]; then
        log_err "Failed to find $asset_name in $OT_SUMS_URL"
        exit 1
    fi

    local actual_hash
    actual_hash="$(sha256sum "$archive_file" | awk '{print $1}')"

    if [[ "$expected_hash" != "$actual_hash" ]]; then
        log_err "Checksum mismatch!"
        log_err "Expected: $expected_hash"
        log_err "Actual:   $actual_hash"
        exit 1
    fi

    log_ok "Checksum verified: $actual_hash"

    mkdir -p "$OT_BIN_DIR"

    log_info "Extracting archive to $OT_BIN_DIR..."
    tar -xzf "$archive_file" -C "$OT_BIN_DIR"

    if [[ -f "$OT_BIN_DIR/opencode" ]]; then
        chmod +x "$OT_BIN_DIR/opencode"
    fi

    # ========================================================================
    # INSTALL SERVE-GUARDIAN WRAPPER (dynamically detects variant at runtime)
    # ========================================================================
    cat > "$OT_BIN_DIR/serve" << 'SERVEEOF'
#!/data/data/com.termux/files/usr/bin/env bash
# Serve-Guardian: Wrapper for opencode serve
# Disables file watcher to prevent inotify errors on Android
# Sanitizes environment for glibc/musl compatibility
# Dynamically detects variant at runtime

SCRIPT_DIR="/data/data/com.termux/files/usr/lib/opencode-v/bin"
PREFIX="/data/data/com.termux/files/usr"

# Detect variant at runtime
if [[ -f "$PREFIX/lib/ld-musl-aarch64.so.1" ]] || [[ -f "$PREFIX/lib/libc.musl-aarch64.so.1" ]]; then
    # Verify musl dynamic linker actually works
    if "$PREFIX/lib/ld-musl-aarch64.so.1" --version >/dev/null 2>&1; then
        LD_PATH="$PREFIX/lib/ld-musl-aarch64.so.1"
        LIB_PATH="$PREFIX/lib"
    else
        LD_PATH="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
        LIB_PATH="$PREFIX/glibc/lib"
    fi
else
    LD_PATH="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
    LIB_PATH="$PREFIX/glibc/lib"
fi

# Unset Termux-injected environment variables that break glibc/musl
unset LD_PRELOAD LD_LIBRARY_PATH LD_AUDIT LD_DEBUG LD_DEBUG_OUTPUT \
      LD_BIND_NOW LD_PROFILE LD_ASSUME_KERNEL GLIBC_TUNABLES

# Disable file watcher for Android/Termux stability
export OPENCODE_DISABLE_FILEWATCHER=1

# Execute via dynamic linker
exec "$LD_PATH" --library-path "$SCRIPT_DIR:$LIB_PATH" "$SCRIPT_DIR/opencode" serve "$@"
SERVEEOF
    chmod +x "$OT_BIN_DIR/serve"

    log_ok "Binary and Serve-Guardian wrapper successfully extracted."

    # Copy doctor.sh from lib/ (not root) to the parent directory (so helper.c can find it at OT_BIN_DIR/../doctor.sh)
    if [[ -f "$DL_DIR/doctor.sh" ]]; then
        cp "$DL_DIR/doctor.sh" "$OT_BIN_DIR/../doctor.sh"
        chmod +x "$OT_BIN_DIR/../doctor.sh"
    fi

    # Copy lib directory (env.sh, logging.sh) for doctor.sh
    local parent_dir="$OT_BIN_DIR/.."
    cp -a "$DL_DIR" "$parent_dir/lib"
    chmod +x "$parent_dir/lib/env.sh" "$parent_dir/lib/logging.sh"

    # Copy VERSION file
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -f "$script_dir/../VERSION" ]]; then
        cp "$script_dir/../VERSION" "$parent_dir/VERSION"
    fi

    log_ok "Doctor script and lib installed."

    # Copy migrate.sh to the parent directory (so helper.c can find it at OT_BIN_DIR/../migrate.sh)
    if [[ -f "$DL_DIR/migrate.sh" ]]; then
        cp "$DL_DIR/migrate.sh" "$OT_BIN_DIR/../migrate.sh"
        chmod +x "$OT_BIN_DIR/../migrate.sh"
    fi

    # Copy migrate.sh to lib directory (so helper.c can find it at OT_BIN_DIR/../lib/migrate.sh)
    if [[ -f "$DL_DIR/migrate.sh" ]]; then
        cp "$DL_DIR/migrate.sh" "$parent_dir/lib/migrate.sh"
        chmod +x "$parent_dir/lib/migrate.sh"
    fi

    log_ok "Migrate script installed."
}