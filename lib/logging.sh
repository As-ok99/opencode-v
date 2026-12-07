#!/data/data/com.termux/files/usr/bin/env bash
# set -euo pipefail  # Disabled for doctor.sh compatibility
IFS=$'\n\t'

LOG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$LOG_DIR/colors.sh"
source "$LOG_DIR/env.sh"

log_info() { echo -e "${BLUE}[$OT_CMD_NAME] [INFO]${NC} $1"; }
log_ok() { echo -e "${GREEN}[$OT_CMD_NAME] [OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[$OT_CMD_NAME] [WARN]${NC} $1"; }
log_err() { echo -e "${RED}[$OT_CMD_NAME] [ERROR]${NC} $1"; }

print_banner() {
    echo -e "${BLUE}"
    echo "  ___                            _ "
    echo " / _ \ _ __   ___ _ __   ___ ___  __| | ___ "
    echo "| | | | '_ \ / _ \ '_ \ / __/ _ \/ _\` |/ _ \\"
    echo "| |_| | |_) |  __/ | | | (_|  __/ (_| |  __/"
    echo " \___/| .__/ \___|_| |_|\___\___|\__,_|\___|"
    echo "      |_|                                   "
    echo -e "${NC}"
}
