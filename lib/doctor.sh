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

    # Check glibc
    if [[ -d "$PREFIX/glibc" && -f "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" ]]; then
        check_pass "glibc installed: $PREFIX/glibc"
        local glibc_version=$("$PREFIX/glibc/lib/ld-linux-aarch64.so.1" --version 2>/dev/null | head -1 || echo "unknown")
        check_info "glibc version: $glibc_version"
    else
        check_fail "glibc not found at $PREFIX/glibc"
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
        local version=$("$OT_PREFIX/bin/$OT_CMD_NAME" --version 2>/dev/null | head -1 || echo "unknown")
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
            local bin_version=$("$PREFIX/glibc/lib/ld-linux-aarch64.so.1" --library-path "$OT_BIN_DIR:$PREFIX/glibc/lib" "$OT_BIN_DIR/opencode" --version 2>/dev/null | head -1 || echo "unknown")
            check_info "Binary version: $bin_version"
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
        local file_count=$(find "$OT_BIN_DIR" -type f | wc -l)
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
    local script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -f "$script_dir/../VERSION" ]]; then
        local file_version=$(cat "$script_dir/../VERSION")
        check_pass "VERSION file: $file_version"
    else
        check_warn "VERSION file not found"
    fi

    # Check installed version vs latest
    if command -v curl >/dev/null 2>&1; then
        local latest_version=$(curl -sSL "https://api.github.com/repos/$OT_GH_REPO/releases/latest" 2>/dev/null | grep -o '"tag_name": *"[^"]*"' | cut -d'"' -f4 | sed 's/^v//' || echo "")
        if [[ -n "$latest_version" ]]; then
            local installed_version=$("$OT_PREFIX/bin/$OT_CMD_NAME" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "")
            if [[ "$installed_version" == "$latest_version" ]]; then
                check_pass "Version up-to-date: $installed_version (latest: $latest_version)"
            else
                check_warn "Update available: installed=$installed_version, latest=$latest_version"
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

        # Quick test if serve starts (non-blocking)
        local serve_pid=""
        (cd /data/data/com.termux/files/home && bash "$OT_BIN_DIR/serve" >/dev/null 2>&1 & serve_pid=$!; sleep 2; kill $serve_pid 2>/dev/null; wait $serve_pid 2>/dev/null) && {
            check_pass "Serve wrapper starts without immediate error"
        } || {
            check_warn "Serve wrapper test failed (may need manual test)"
        }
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