#!/data/data/com.termux/files/usr/bin/env bash
# Sourced-only file: do NOT enable strict mode here, callers own it
# (doctor.sh/migrate.sh intentionally run without -e/-u).
IFS=$'\n\t'

# ANSI Colors
export RED='\033[0;31m'
export GREEN='\033[0;32m'
export YELLOW='\033[1;33m'
export BLUE='\033[0;34m'
export NC='\033[0m' # No Color
