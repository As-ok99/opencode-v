#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

DL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DL_DIR/env.sh"
source "$DL_DIR/logging.sh"

# Global temp dir so every entry point can clean up on failure.
DOWNLOAD_TMP_DIR=""

# Idempotent cleanup (safe to call more than once / from EXIT trap).
download_cleanup() {
    if [[ -n "${DOWNLOAD_TMP_DIR:-}" && -d "$DOWNLOAD_TMP_DIR" ]]; then
        rm -rf -- "$DOWNLOAD_TMP_DIR"
    fi
    DOWNLOAD_TMP_DIR=""
    return 0
}

# Write the Serve-Guardian wrapper. Paths are resolved at runtime, never hardcoded.
install_serve_wrapper() {
    cat > "$OT_BIN_DIR/serve" << 'SERVEEOF'
#!/data/data/com.termux/files/usr/bin/env bash
# Serve-Guardian: wrapper for `opencode serve`
# - resolves install prefix at runtime (no hardcoded user paths)
# - disables the file watcher (inotify is unreliable on Android)
# - sanitizes Termux-injected loader variables before exec
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="$(cd "$SCRIPT_DIR/../../.." && pwd)"
BIN="$SCRIPT_DIR/opencode"

unset LD_PRELOAD LD_LIBRARY_PATH LD_AUDIT LD_DEBUG LD_DEBUG_OUTPUT \
      LD_BIND_NOW LD_PROFILE LD_ASSUME_KERNEL GLIBC_TUNABLES

export OPENCODE_DISABLE_FILEWATCHER=1
export SSL_CERT_FILE="$PREFIX/etc/tls/cert.pem"
export TERM="${TERM:-xterm-256color}"
export COLORTERM="${COLORTERM:-truecolor}"

if [[ ! -x "$BIN" ]]; then
    echo "serve: opencode binary not found at $BIN" >&2
    exit 127
fi

# Prefer a working dynamic linker when one is installed.
for candidate in \
    "$PREFIX/lib/ld-musl-aarch64.so.1" \
    "$PREFIX/glibc/lib/ld-linux-aarch64.so.1"; do
    if [[ -x "$candidate" ]]; then
        libdir="$(dirname "$candidate")"
        exec "$candidate" --library-path "$SCRIPT_DIR:$libdir" "$BIN" serve "$@"
    fi
done

# Fallback: static binary / no explicit loader.
exec "$BIN" serve "$@"
SERVEEOF
    chmod 755 "$OT_BIN_DIR/serve"
}

# Patch the payload so the kernel can exec it directly on Android:
# - PT_INTERP (/lib/ld-linux-aarch64.so.1) does not exist without root; repoint
#   it at the Termux loader.
# - RPATH lets that loader find the glibc libs without LD_LIBRARY_PATH games.
# Must run AFTER checksum verification (R-20): we only patch verified bytes.
# Direct exec keeps /proc/self/exe pointing at the real binary, which opencode
# needs when it re-spawns itself (its background server). Invoking the loader
# from our side would leave /proc/self/exe = loader and break that.
patch_binary() {
    local loader
    local rpath
    if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
        loader="$OT_PREFIX/lib/ld-musl-aarch64.so.1"
        rpath="$OT_PREFIX/lib"
    else
        loader="$OT_PREFIX/glibc/lib/ld-linux-aarch64.so.1"
        rpath="$OT_PREFIX/glibc/lib"
    fi

    if ! command -v patchelf >/dev/null 2>&1; then
        log_err "patchelf is required to make the binary directly executable."
        log_err "Install it with: pkg install patchelf"
        return 1
    fi

    if [[ ! -x "$loader" ]]; then
        log_err "Dynamic linker not found: $loader"
        log_err "Install the glibc layer: pkg install glibc-repo glibc"
        return 1
    fi

    log_info "Patching PT_INTERP/RPATH -> $loader"
    if ! patchelf --set-interpreter "$loader" --set-rpath "$rpath" "$OT_BIN_FILE"; then
        log_err "patchelf failed on $OT_BIN_FILE"
        return 1
    fi
    return 0
}

# Copy the runtime scripts that `opencode doctor` / `opencode migrate` need.
install_runtime_scripts() {
    mkdir -p "$OT_BASE_DIR" "$OT_LIB_DIR"

    install -m 644 "$DL_DIR/colors.sh" "$OT_LIB_DIR/colors.sh"
    install -m 644 "$DL_DIR/env.sh" "$OT_LIB_DIR/env.sh"
    install -m 644 "$DL_DIR/logging.sh" "$OT_LIB_DIR/logging.sh"
    install -m 755 "$DL_DIR/doctor.sh" "$OT_BASE_DIR/doctor.sh"
    install -m 755 "$DL_DIR/migrate.sh" "$OT_LIB_DIR/migrate.sh"
}

download_bin() {
    if ! init_version; then
        log_err "Unable to resolve an opencode version (GitHub API and VERSION file both failed)."
        log_err "Set OT_VERSION explicitly, e.g. OT_VERSION=2.5.1 ./install.sh"
        return 1
    fi

    # The upstream musl build is dynamically linked against /lib/ld-musl-aarch64.so.1.
    # Termux ships bionic, not musl: fail hard instead of installing a dead binary.
    if [[ "${OT_VARIANT}" == "musl" && ! -x "$OT_PREFIX/lib/ld-musl-aarch64.so.1" ]]; then
        log_err "musl variant selected, but no musl loader at $OT_PREFIX/lib/ld-musl-aarch64.so.1"
        log_err "The upstream musl build is dynamically linked (PT_INTERP=/lib/ld-musl-aarch64.so.1)."
        log_err "Provide a musl loader there, or use the default glibc variant: ./install.sh"
        return 1
    fi

    DOWNLOAD_TMP_DIR="$(mktemp -d)"
    trap download_cleanup RETURN

    local archive_file="$DOWNLOAD_TMP_DIR/archive.tar.gz"
    local sums_file="$DOWNLOAD_TMP_DIR/SHA256SUMS"

    log_info "Resolved version: v$OT_VERSION (variant: ${OT_VARIANT:-glibc})"
    log_info "Fetching archive from $OT_BIN_URL"
    if ! curl -fSL --retry 2 --max-time 300 "$OT_BIN_URL" -o "$archive_file"; then
        log_err "Download failed: $OT_BIN_URL"
        return 1
    fi

    log_info "Fetching checksums from $OT_SUMS_URL"
    if ! curl -fSL --retry 2 --max-time 60 "$OT_SUMS_URL" -o "$sums_file"; then
        log_err "Checksum file unavailable: $OT_SUMS_URL"
        log_err "Refusing to continue without verification (fail-hard)."
        return 1
    fi

    log_info "Verifying SHA256 checksum..."
    local expected_hash
    expected_hash="$(grep -F " $OT_ASSET_NAME" "$sums_file" | awk '{print $1}' || true)"

    if [[ -z "$expected_hash" ]]; then
        log_err "$OT_ASSET_NAME not listed in $OT_SUMS_URL"
        return 1
    fi

    local actual_hash
    actual_hash="$(sha256sum "$archive_file" | awk '{print $1}')"

    if [[ "$expected_hash" != "$actual_hash" ]]; then
        log_err "Checksum mismatch for $OT_ASSET_NAME"
        log_err "Expected: $expected_hash"
        log_err "Actual:   $actual_hash"
        return 1
    fi

    log_ok "Checksum verified: $actual_hash"

    mkdir -p "$OT_BIN_DIR"

    log_info "Extracting archive to $OT_BIN_DIR..."
    tar -xzf "$archive_file" -C "$OT_BIN_DIR"

    if [[ ! -f "$OT_BIN_FILE" ]]; then
        log_err "Archive did not contain the expected binary (opencode)."
        return 1
    fi
    chmod 755 "$OT_BIN_FILE"

    if ! patch_binary; then
        return 1
    fi

    install_serve_wrapper
    install_runtime_scripts

    # Record the upstream version that is actually installed.
    printf '%s\n' "$OT_VERSION" > "$OT_INSTALLED_VERSION_FILE"

    log_ok "Binary, Serve-Guardian wrapper and runtime scripts installed."
    return 0
}
