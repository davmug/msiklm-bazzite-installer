#!/bin/bash
# ============================================================
# msiklm-bazzite-installer - Uninstaller
#
# Usage:
#   bash uninstall-msiklm.sh
# ============================================================
set -e

INSTALLER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$INSTALLER_DIR/config.env"

# ------------------------------------------------------------
# Load configuration
# ------------------------------------------------------------
if [ ! -f "$CONFIG_FILE" ]; then
    echo "WARNING: config.env not found. Using default values: container 'msiklm', script in '$HOME/scripts'."
    CONTAINER_NAME=msiklm
    SCRIPT_DIR=$HOME/scripts
else
    source "$CONFIG_FILE"
    SCRIPT_DIR="${SCRIPT_DIR/#\$HOME/$HOME}"
fi

# ------------------------------------------------------------
# Output helpers
# ------------------------------------------------------------
info()  { echo -e "\n\033[1;34m[INFO]\033[0m  $*"; }
ok()    { echo -e "\033[1;32m[OK]\033[0m    $*"; }
warn()  { echo -e "\033[1;33m[WARN]\033[0m  $*"; }

# ------------------------------------------------------------
# Summary and confirmation
# ------------------------------------------------------------
echo ""
echo -e "\033[1;31m============================================================\033[0m"
echo -e "\033[1;31m  msiklm-bazzite-installer - Uninstall\033[0m"
echo -e "\033[1;31m============================================================\033[0m"
echo ""
echo "  The following will be removed:"
echo "    - Distrobox container:  $CONTAINER_NAME"
echo "    - Toggle script:        $SCRIPT_DIR/toggle_msiklm.sh"
echo "    - KDE app menu entry:   ~/.local/share/applications/msi-keyboard.desktop"
echo "    - State file:           /tmp/msiklm_state"
echo ""
read -r -p "  Continue? [y/N] " CONFIRM
echo ""

if [[ ! "$CONFIRM" =~ ^[yY]$ ]]; then
    echo "  Uninstall cancelled."
    exit 0
fi

# ------------------------------------------------------------
# 1. Remove udev rule
# ------------------------------------------------------------
info "Removing udev rule..."

UDEV_RULE_FILE="/etc/udev/rules.d/99-msi-keyboard.rules"
if [ -f "$UDEV_RULE_FILE" ]; then
    sudo rm -f "$UDEV_RULE_FILE"
    sudo udevadm control --reload-rules
    ok "udev rule removed."
else
    warn "udev rule not found, skipping."
fi

# ------------------------------------------------------------
# 2. Remove Distrobox container
# ------------------------------------------------------------
info "Removing container '$CONTAINER_NAME'..."

if distrobox list 2>/dev/null | grep -qw "$CONTAINER_NAME"; then
    distrobox rm "$CONTAINER_NAME" --force
    ok "Container removed."
else
    warn "Container '$CONTAINER_NAME' not found, skipping."
fi

# ------------------------------------------------------------
# 2. Remove toggle script
# ------------------------------------------------------------
info "Removing toggle script..."

TOGGLE_FILE="$SCRIPT_DIR/toggle_msiklm.sh"
if [ -f "$TOGGLE_FILE" ]; then
    rm -f "$TOGGLE_FILE"
    ok "Script removed: $TOGGLE_FILE"
    rmdir --ignore-fail-on-non-empty "$SCRIPT_DIR"
else
    warn "Toggle script not found at $TOGGLE_FILE, skipping."
fi

# ------------------------------------------------------------
# 3. Remove .desktop file
# ------------------------------------------------------------
info "Removing KDE app menu entry..."

DESKTOP_FILE="$HOME/.local/share/applications/msi-keyboard.desktop"
if [ -f "$DESKTOP_FILE" ]; then
    rm -f "$DESKTOP_FILE"
    ok ".desktop file removed."
else
    warn ".desktop file not found, skipping."
fi

# ------------------------------------------------------------
# 4. Remove temporary state file
# ------------------------------------------------------------
rm -f /tmp/msiklm_state

# ------------------------------------------------------------
# 5. Update KDE application database
# ------------------------------------------------------------
info "Updating KDE application database..."

if command -v kbuildsycoca6 &>/dev/null; then
    kbuildsycoca6 --noincremental &>/dev/null
    ok "KDE database updated."
elif command -v kbuildsycoca5 &>/dev/null; then
    kbuildsycoca5 --noincremental &>/dev/null
    ok "KDE database updated."
else
    warn "kbuildsycoca not found. You may need to log out and back in."
fi

# ------------------------------------------------------------
# 6. Summary
# ------------------------------------------------------------
echo ""
echo -e "\033[1;32m============================================================\033[0m"
echo -e "\033[1;32m  Uninstall complete!\033[0m"
echo -e "\033[1;32m============================================================\033[0m"
echo ""
echo "  To also delete the installer folder, run:"
echo "  rm -rf $INSTALLER_DIR"
echo ""
