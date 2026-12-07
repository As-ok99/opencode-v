#!/data/data/com.termux/files/usr/bin/env bash
# set -euo pipefail  # Disabled to allow doctor.sh to complete all checks
IFS=$'\n\t'

# Doctor - Health check for opencode-v
# Usage: opencode-v doctor

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# When run from OT_BIN_DIR/../doctor.sh, SCRIPT_DIR is /data/data/com.termux/files/usr/lib/opencode-v
# But lib/ is in the same directory as the script when in source, not when installed
# Check both locations
if [[ -f "$SCRIPT_DIR/lib/env.sh" ]]; then
    LIB_DIR="$SCRIPT_DIR/lib"
elif [[ -f "$SCRIPT_DIR/env.sh" ]]; then
    LIB_DIR="$SCRIPT_DIR"
else
    # Fallback: try to find lib directory relative to PREFIX
    LIB_DIR="${OT_PREFIX:-/data/data/com.termux/files/usr}/lib/opencode-v/lib"
fi
source "$LIB_DIR/env.sh"
source "$LIB_DIR/logging.sh"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Counters
CHECKS_PASSED=0
CHECKS_WARNED=0
CHECKS_FAILED=0

check_pass() {
    echo -e "${GREEN}✓${NC} $1"
    CHECKS_PASSED=$((CHECKS_PASSED + 1))
}

check_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    CHECKS_WARNED=$((CHECKS_WARNED + 1))
}

check_fail() {
    echo -e "${RED}✗${NC} $1"
    CHECKS_FAILED=$((CHECKS_FAILED + 1))
}

check_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

run_doctor() {
    print_banner
    log_info "Running opencode-v health check..."
    echo ""

    echo "=========================================="
    echo "  System Environment"
    echo "=========================================="

    # Check architecture
    if [[ "$(uname -m)" == "aarch64" ]]; then
        check_pass "Architecture: $(uname -m)"
    else
        check_fail "Architecture: $(uname -m) (expected aarch64)"
    fi

    # Check Termux
    if [[ -n "$PREFIX" && -d "$PREFIX" ]]; then
        check_pass "Termux PREFIX: $PREFIX"
    else
        check_fail "Termux PREFIX not set or invalid"
    fi

    # Check available libc variants based on installed variant
    local has_glibc=false
    local has_musl=false

    # Check glibc
    if [[ -d "$PREFIX/glibc" && -f "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" ]]; then
        has_glibc=true
        local glibc_version
        glibc_version=$("$PREFIX/glibc/lib/ld-linux-aarch64.so.1" --version 2>/dev/null | head -1 || echo "unknown")
        check_pass "glibc installed: $PREFIX/glibc"
        check_info "glibc version: $glibc_version"
    fi

    # Check musl (look in standard paths AND check binary for musl interpreter)
    local musl_ld=""
    if [[ -f "$PREFIX/lib/ld-musl-aarch64.so.1" ]]; then
        musl_ld="$PREFIX/lib/ld-musl-aarch64.so.1"
    elif [[ -f "$OT_BIN_DIR/../lib/ld-musl-aarch64.so.1" ]]; then
        musl_ld="$OT_BIN_DIR/../lib/ld-musl-aarch64.so.1"
    fi

    if [[ -n "$musl_ld" ]] && "$musl_ld" --version >/dev/null 2>&1; then
        has_musl=true
        check_pass "musl libc available and working"
        check_info "musl libc: available"
    else
        # For musl variant, the musl libc is statically linked into the binary
        # Check if we're running musl variant by testing the binary directly
        if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
            # For musl variant, the binary is statically linked with musl
            # Test by running --version directly (no dynamic linker needed)
            if "$OT_BIN_DIR/opencode" --version >/dev/null 2>&1; then
                has_musl=true
                check_pass "musl libc available (statically linked in binary)"
                check_info "musl libc: available (statically linked in binary)"
            else
                # This shouldn't happen if variant is musl, but handle gracefully
                check_warn "musl variant configured but binary doesn't use musl interpreter"
            fi
        else
            check_info "musl libc not found in standard paths (optional for glibc variant)"
        fi
    fi

    # At least one libc must be available
    if [[ "$has_glibc" == "false" && "$has_musl" == "false" ]]; then
        check_fail "No libc found (need glibc or musl)"
    else
        check_pass "At least one libc available (glibc: $has_glibc, musl: $has_musl)"
    fi

    # Check required binaries
    for cmd in clang curl tar; do
        if command -v "$cmd" >/dev/null 2>&1; then
            check_pass "Command '$cmd' available"
        else
            check_fail "Command '$cmd' not found"
        fi
    done

    echo ""
    echo "=========================================="
    echo "  Installation Paths"
    echo "=========================================="

    # Check main binary
    if [[ -f "$OT_PREFIX/bin/$OT_CMD_NAME" && -x "$OT_PREFIX/bin/$OT_CMD_NAME" ]]; then
        check_pass "Main bootstrapper: $OT_PREFIX/bin/$OT_CMD_NAME"
        local version
        version=$("$OT_PREFIX/bin/$OT_CMD_NAME" --version 2>/dev/null | head -1 || echo "unknown")
        check_info "Installed version: $version"
    else
        check_fail "Main bootstrapper missing or not executable: $OT_PREFIX/bin/$OT_CMD_NAME"
    fi

    # Check binary directory
    if [[ -d "$OT_BIN_DIR" ]]; then
        check_pass "Binary directory: $OT_BIN_DIR"

        # Check main opencode binary
        if [[ -f "$OT_BIN_DIR/opencode" && -x "$OT_BIN_DIR/opencode" ]]; then
            check_pass "opencode binary: $OT_BIN_DIR/opencode"

            # Use correct dynamic linker based on variant
            local ld_path="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
            local lib_path="$PREFIX/glibc/lib"
            if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
                ld_path="$PREFIX/lib/ld-musl-aarch64.so.1"
                lib_path="$PREFIX/lib"
            fi

            local bin_version="unknown"
            # For musl variant, the binary is statically linked with musl and can run directly
            # For glibc variant, use glibc dynamic linker
            if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
                local bin_version
                bin_version=$("$OT_BIN_DIR/opencode" --version 2>/dev/null | head -1 || echo "unknown")
            else
                local ld_path="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
                local lib_path="$PREFIX/glibc/lib"
                local bin_version
                bin_version=$("$ld_path" --library-path "$OT_BIN_DIR:$PREFIX/glibc/lib" "$OT_BIN_DIR/opencode" --version 2>/dev/null | head -1 || echo "unknown")
            fi
            check_info "Binary version: $bin_version (variant: ${OT_VARIANT:-glibc})"
        else
            check_fail "opencode binary missing or not executable"
        fi

        # Check serve wrapper
        if [[ -f "$OT_BIN_DIR/serve" && -x "$OT_BIN_DIR/serve" ]]; then
            check_pass "Serve-Guardian wrapper: $OT_BIN_DIR/serve"
        else
            check_warn "Serve-Guardian wrapper missing: $OT_BIN_DIR/serve"
        fi

        # Count files
        local file_count
        file_count=$(find "$OT_BIN_DIR" -type f | wc -l)
        check_info "Files in $OT_BIN_DIR: $file_count"
    else
        check_fail "Binary directory missing: $OT_BIN_DIR"
    fi

    # Check lib directory
    if [[ -d "$OT_LIB_DIR" ]]; then
        check_pass "Lib directory: $OT_LIB_DIR"
    else
        check_info "Lib directory not present (optional): $OT_LIB_DIR"
    fi

    echo ""
    echo "=========================================="
    echo "  Shell Completions"
    echo "=========================================="

    local completion_dir="$OT_PREFIX/share/bash-completion/completions"
    if [[ -f "$completion_dir/opencode" ]]; then
        check_pass "Bash completion: $completion_dir/opencode"
    else
        check_warn "Bash completion missing: $completion_dir/opencode"
    fi

    if [[ -f "$completion_dir/_opencode" ]]; then
        check_pass "Zsh completion: $completion_dir/_opencode"
    else
        check_warn "Zsh completion missing: $completion_dir/_opencode"
    fi

    if [[ -f "$completion_dir/opencode.fish" ]]; then
        check_pass "Fish completion: $completion_dir/opencode.fish"
    else
        check_warn "Fish completion missing: $completion_dir/opencode.fish"
    fi

    echo ""
    echo "=========================================="
    echo "  Version Consistency"
    echo "=========================================="

    # Check VERSION file
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    local version_file=""
    # Check multiple possible locations
    for path in \
        "$script_dir/../VERSION" \
        "$script_dir/../../VERSION" \
        "${OT_PREFIX:-/data/data/com.termux/files/usr}/lib/opencode-v/VERSION" \
        "${OT_PREFIX:-/data/data/com.termux/files/usr}/share/opencode-v/VERSION" \
        "$OT_PREFIX/lib/opencode-v/VERSION"; do
        if [[ -f "$path" ]]; then
            version_file="$path"
            break
        fi
    done
    if [[ -n "$version_file" ]]; then
        local file_version
        file_version=$(cat "$version_file")
        check_pass "VERSION file: $file_version (at $version_file)"
    else
        check_warn "VERSION file not found"
    fi

    # Check installed version vs latest
    if command -v curl >/dev/null 2>&1; then
        local latest_version
        latest_version=$(curl -sSL "https://api.github.com/repos/$OT_GH_REPO/releases/latest" 2>/dev/null | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || echo "")
        if [[ -n "$latest_version" ]]; then
            local installed_version="unknown"
            # For musl variant, the binary is statically linked and can run directly
            if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
                installed_version=$("$OT_BIN_DIR/opencode" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "")
            else
                local ld_path="$PREFIX/glibc/lib/ld-linux-aarch64.so.1"
                local lib_path="$PREFIX/glibc/lib"
                local installed_version
                installed_version=$("$ld_path" --library-path "$OT_BIN_DIR:$lib_path" "$OT_BIN_DIR/opencode" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "")
            fi
            if [[ -n "$installed_version" && "$installed_version" == "$latest_version" ]]; then
                check_pass "Version up-to-date: $installed_version (latest: $latest_version)"
            elif [[ -n "$installed_version" ]]; then
                check_warn "Update available: installed=$installed_version, latest=$latest_version"
            else
                check_info "Could not determine installed version"
            fi
        else
            check_info "Could not check latest version (offline?)"
        fi
    fi

    echo ""
    echo "=========================================="
    echo "  Network & Connectivity"
    echo "=========================================="

    # Check GitHub API
    if curl -sSL --max-time 10 "https://api.github.com/repos/$OT_GH_REPO" >/dev/null 2>&1; then
        check_pass "GitHub API reachable"
    else
        check_warn "GitHub API not reachable"
    fi

    # Check release assets
    if curl -sSL --max-time 10 "https://github.com/$OT_GH_REPO/releases/latest" >/dev/null 2>&1; then
        check_pass "GitHub releases reachable"
    else
        check_warn "GitHub releases not reachable"
    fi

    echo ""
    echo "=========================================="
    echo "  Serve Wrapper Test"
    echo "=========================================="

    if [[ -f "$OT_BIN_DIR/serve" && -x "$OT_BIN_DIR/serve" ]]; then
        check_pass "Serve wrapper exists and executable"

        # Determine expected dynamic linker based on variant
        local expected_ld="ld-linux-aarch64.so.1"
        local expected_lib="glibc"
        if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
            expected_ld="ld-musl-aarch64.so.1"
            expected_lib="musl"
        fi

        # Validate wrapper content (check for required patterns)
        # For musl variant (static binary), skip dynamic linker checks but keep env sanitization
        if [[ "${OT_VARIANT:-glibc}" == "musl" ]]; then
            # Musl: static binary, no dynamic linker needed
            if grep -q "OPENCODE_DISABLE_FILEWATCHER=1" "$OT_BIN_DIR/serve" && \
               grep -q "unset LD_PRELOAD" "$OT_BIN_DIR/serve"; then
                check_pass "Serve wrapper has correct environment sanitization (musl static)"
            else
                check_warn "Serve wrapper missing required environment sanitization"
            fi
        else
            # Glibc: needs dynamic linker
            if grep -q "OPENCODE_DISABLE_FILEWATCHER=1" "$OT_BIN_DIR/serve" && \
               grep -q "$expected_ld" "$OT_BIN_DIR/serve" && \
               grep -q "unset LD_PRELOAD" "$OT_BIN_DIR/serve"; then
                check_pass "Serve wrapper has correct environment sanitization"
            else
                check_warn "Serve wrapper missing required environment sanitization"
            fi
        fi

        # Check if wrapper uses correct dynamic linker (glibc only)
        if [[ "${OT_VARIANT:-glibc}" == "glibc" ]]; then
            if grep -q "$expected_ld" "$OT_BIN_DIR/serve" && \
               grep -q "library-path" "$OT_BIN_DIR/serve"; then
                check_pass "Serve wrapper uses $expected_lib dynamic linker correctly"
            else
                check_warn "Serve wrapper may not use $expected_lib dynamic linker correctly"
            fi
        else
            check_info "Serve wrapper dynamic linker check skipped (musl static binary)"
        fi
    else
        check_warn "Serve wrapper not available for test"
    fi

    echo ""
    echo "=========================================="
    echo "  Summary"
    echo "=========================================="

    echo -e "Passed:  ${GREEN}$CHECKS_PASSED${NC}"
    echo -e "Warnings: ${YELLOW}$CHECKS_WARNED${NC}"
    echo -e "Failed:  ${RED}$CHECKS_FAILED${NC}"
    echo ""

    if [[ $CHECKS_FAILED -gt 0 ]]; then
        echo -e "${RED}❌ Health check FAILED${NC} - $CHECKS_FAILED critical issue(s) found"
        echo "Run 'opencode-v doctor --fix' for auto-repair (not implemented yet)"
        return 1
    elif [[ $CHECKS_WARNED -gt 0 ]]; then
        echo -e "${YELLOW}⚠️ Health check PASSED with warnings${NC} - $CHECKS_WARNED non-critical issue(s)"
        return 0
    else
        echo -e "${GREEN}✅ Health check PASSED${NC} - All systems operational"
        return 0
    fi
}

# If run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    run_doctor
fi