#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# repo-setup.sh - Add opencode-v APT repository to Termux
# Usage: curl -fsSL https://raw.githubusercontent.com/As-ok99/opencode-v/master/apt-repo/repo-setup.sh | bash

REPO_URL="${OT_APT_REPO_URL:-https://as-ok99.github.io/opencode-v/apt-repo}"
REPO_NAME="opencode-v"
GPG_KEY_URL="$REPO_URL/gpg.key"
SOURCES_LIST="$PREFIX/etc/apt/sources.list.d/$REPO_NAME.list"

echo "🔧 Setting up $REPO_NAME APT repository..."

# Check if running in Termux
if [[ -z "$PREFIX" ]] || [[ ! -d "$PREFIX" ]]; then
    echo "❌ Error: This script must run in Termux"
    exit 1
fi

# Install required packages
echo "📦 Installing required packages..."
pkg update -y
pkg install -y gnupg curl

# Download and add GPG key
echo "🔐 Adding GPG key..."
curl -fsSL "$GPG_KEY_URL" | gpg --dearmor | tee "$PREFIX/etc/apt/trusted.gpg.d/$REPO_NAME.gpg" >/dev/null

# Add repository to sources.list
echo "📝 Adding repository to sources.list..."
echo "deb [arch=aarch64] $REPO_URL stable main" > "$SOURCES_LIST"

# Update package list
echo "🔄 Updating package list..."
pkg update -y

echo "✅ Repository setup complete!"
echo ""
echo "You can now install opencode-v with:"
echo "  pkg install opencode-v"
echo ""
echo "To upgrade in the future:"
echo "  pkg update && pkg upgrade opencode-v"
echo ""
echo "To remove the repository:"
echo "  rm $SOURCES_LIST $PREFIX/etc/apt/trusted.gpg.d/$REPO_NAME.gpg"
echo "  pkg update"