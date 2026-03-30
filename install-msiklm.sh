#!/bin/bash
# ============================================================
# msiklm-bazzite-installer
# Installs and configures MSI keyboard lighting control
# via Distrobox on Bazzite and other immutable distributions
#
# Usage:
#   bash install-msiklm.sh
# ============================================================
set -e

# ------------------------------------------------------------
# Script directory (works regardless of where it is placed)
# ------------------------------------------------------------
INSTALLER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$INSTALLER_DIR/config.env"

# ------------------------------------------------------------
# Load configuration
# ------------------------------------------------------------
if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: config.env not found in $INSTALLER_DIR"
    exit 1
fi
source "$CONFIG_FILE"

SCRIPT_DIR="${SCRIPT_DIR/#\$HOME/$HOME}"

# ------------------------------------------------------------
# Output helpers
# ------------------------------------------------------------
info()  { echo -e "\n\033[1;34m[INFO]\033[0m  $*"; }
ok()    { echo -e "\033[1;32m[OK]\033[0m    $*"; }
warn()  { echo -e "\033[1;33m[WARN]\033[0m  $*"; }
error() { echo -e "\033[1;31m[ERROR]\033[0m $*" >&2; exit 1; }

# ------------------------------------------------------------
# 1. Interactive configuration wizard
# ------------------------------------------------------------
echo ""
echo -e "\033[1;36m============================================================\033[0m"
echo -e "\033[1;36m  MSI Keyboard — Configuration\033[0m"
echo -e "\033[1;36m============================================================\033[0m"
echo ""
echo "  Press Enter to keep the current value shown in [brackets]."
echo ""
echo "  Available colors:    red  orange  yellow  green  sky  blue  purple  white  off"
echo "  Custom RGB:          [R;G;B]  e.g. [255;0;128]"
echo "  Custom hex:          0xRRGGBB  e.g. 0xFF0080"
echo ""

read -rp "  Left zone color   [$ZONE_LEFT]: " INPUT
ZONE_LEFT="${INPUT:-$ZONE_LEFT}"

read -rp "  Middle zone color [$ZONE_MIDDLE]: " INPUT
ZONE_MIDDLE="${INPUT:-$ZONE_MIDDLE}"

read -rp "  Right zone color  [$ZONE_RIGHT]: " INPUT
ZONE_RIGHT="${INPUT:-$ZONE_RIGHT}"

echo ""
echo "  Available brightness: off  low  medium  high"
read -rp "  Brightness        [$BRIGHTNESS]: " INPUT
BRIGHTNESS="${INPUT:-$BRIGHTNESS}"

echo ""
echo "  Available effects: normal  gaming  breathe  demo  wave"
read -rp "  Effect            [$EFFECT]: " INPUT
EFFECT="${INPUT:-$EFFECT}"

echo ""
echo -e "  \033[1mConfiguration summary:\033[0m"
echo "    Left zone:   $ZONE_LEFT"
echo "    Middle zone: $ZONE_MIDDLE"
echo "    Right zone:  $ZONE_RIGHT"
echo "    Brightness:  $BRIGHTNESS"
echo "    Effect:      $EFFECT"
echo ""
read -rp "  Confirm and start installation? [Y/n]: " CONFIRM
if [[ "$CONFIRM" =~ ^[nN]$ ]]; then
    echo "  Installation cancelled."
    exit 0
fi

# Save choices back to config.env
sed -i "s|^ZONE_LEFT=.*|ZONE_LEFT=$ZONE_LEFT|"       "$CONFIG_FILE"
sed -i "s|^ZONE_MIDDLE=.*|ZONE_MIDDLE=$ZONE_MIDDLE|" "$CONFIG_FILE"
sed -i "s|^ZONE_RIGHT=.*|ZONE_RIGHT=$ZONE_RIGHT|"    "$CONFIG_FILE"
sed -i "s|^BRIGHTNESS=.*|BRIGHTNESS=$BRIGHTNESS|"    "$CONFIG_FILE"
sed -i "s|^EFFECT=.*|EFFECT=$EFFECT|"                "$CONFIG_FILE"

ok "Configuration saved to config.env"

# ------------------------------------------------------------
# 2. Check host dependencies
# ------------------------------------------------------------
info "Checking host dependencies..."

if ! command -v distrobox &>/dev/null; then
    error "distrobox not found. On Bazzite it is pre-installed; on other distributions install it before running this script."
fi
ok "distrobox found: $(distrobox --version 2>/dev/null | head -1)"

if command -v podman &>/dev/null; then
    CONTAINER_RUNTIME=podman
    ok "Container runtime found: podman"
elif command -v docker &>/dev/null; then
    CONTAINER_RUNTIME=docker
    ok "Container runtime found: docker"
else
    error "podman or docker not found. Required by Distrobox."
fi

# ------------------------------------------------------------
# 3. udev rule — allow user access to HID devices
#    This is required because rootless podman containers cannot
#    access /dev/hidraw* even with sudo inside the container.
#    Requires host sudo (one time only).
# ------------------------------------------------------------
UDEV_RULE_FILE="/etc/udev/rules.d/99-msi-keyboard.rules"

info "Setting up udev rule for keyboard HID access..."
echo "  This step requires your system password (sudo)."

if [ -f "$UDEV_RULE_FILE" ]; then
    ok "udev rule already exists, skipping."
else
    echo 'KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0666"' \
        | sudo tee "$UDEV_RULE_FILE" > /dev/null
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=hidraw
    ok "udev rule created: $UDEV_RULE_FILE"
fi

# ------------------------------------------------------------
# 4. Create Distrobox container (idempotent)
# ------------------------------------------------------------
info "Checking container '$CONTAINER_NAME'..."

rm -f ~/.cache/distrobox/."$CONTAINER_NAME".fifo

if distrobox list 2>/dev/null | grep -qw "$CONTAINER_NAME"; then
    ok "Container '$CONTAINER_NAME' already exists, skipping creation."
else
    info "Creating container '$CONTAINER_NAME' with fedora:$FEDORA_VERSION..."
    distrobox create --name "$CONTAINER_NAME" --image "fedora:$FEDORA_VERSION" --yes
    ok "Container created."
fi

# ------------------------------------------------------------
# 5. Start container
# ------------------------------------------------------------
info "Starting container '$CONTAINER_NAME'..."

$CONTAINER_RUNTIME start "$CONTAINER_NAME" &>/dev/null
sleep 2
ok "Container started."

# ------------------------------------------------------------
# 6. Install MSIKLM inside the container
# ------------------------------------------------------------
info "Installing MSIKLM in container '$CONTAINER_NAME'..."

if $CONTAINER_RUNTIME exec --user root "$CONTAINER_NAME" command -v msiklm &>/dev/null 2>&1; then
    ok "msiklm already installed in the container, skipping compilation."
else
    $CONTAINER_RUNTIME exec --user root "$CONTAINER_NAME" bash "$INSTALLER_DIR/container/init.sh"
    ok "MSIKLM installed in the container."
fi

# ------------------------------------------------------------
# 7. Generate toggle script
# ------------------------------------------------------------
info "Generating toggle script in '$SCRIPT_DIR'..."

mkdir -p "$SCRIPT_DIR"

TOGGLE_TPL="$INSTALLER_DIR/templates/toggle_msiklm.sh.tpl"
TOGGLE_DST="$SCRIPT_DIR/toggle_msiklm.sh"

[ -f "$TOGGLE_TPL" ] || error "Template toggle_msiklm.sh.tpl not found in $INSTALLER_DIR/templates/"

sed \
    -e "s|{{CONTAINER_NAME}}|$CONTAINER_NAME|g" \
    -e "s|{{ZONE_LEFT}}|$ZONE_LEFT|g" \
    -e "s|{{ZONE_MIDDLE}}|$ZONE_MIDDLE|g" \
    -e "s|{{ZONE_RIGHT}}|$ZONE_RIGHT|g" \
    -e "s|{{BRIGHTNESS}}|$BRIGHTNESS|g" \
    -e "s|{{EFFECT}}|$EFFECT|g" \
    "$TOGGLE_TPL" > "$TOGGLE_DST"

chmod +x "$TOGGLE_DST"
ok "Toggle script generated: $TOGGLE_DST"

# ------------------------------------------------------------
# 8. Generate .desktop file for KDE
# ------------------------------------------------------------
info "Generating .desktop file..."

DESKTOP_DIR="$HOME/.local/share/applications"
DESKTOP_TPL="$INSTALLER_DIR/templates/msi-keyboard.desktop.tpl"
DESKTOP_DST="$DESKTOP_DIR/msi-keyboard.desktop"

mkdir -p "$DESKTOP_DIR"

[ -f "$DESKTOP_TPL" ] || error "Template msi-keyboard.desktop.tpl not found in $INSTALLER_DIR/templates/"

sed -e "s|{{SCRIPT_DIR}}|$SCRIPT_DIR|g" "$DESKTOP_TPL" > "$DESKTOP_DST"

ok ".desktop file generated: $DESKTOP_DST"

# ------------------------------------------------------------
# 9. Update KDE application database
# ------------------------------------------------------------
info "Updating KDE application database..."

if command -v kbuildsycoca6 &>/dev/null; then
    kbuildsycoca6 --noincremental &>/dev/null
    ok "KDE database updated."
elif command -v kbuildsycoca5 &>/dev/null; then
    kbuildsycoca5 --noincremental &>/dev/null
    ok "KDE database updated."
else
    warn "kbuildsycoca not found. You may need to log out and back in to see the app in the menu."
fi

# ------------------------------------------------------------
# 10. Summary
# ------------------------------------------------------------
echo ""
echo -e "\033[1;32m============================================================\033[0m"
echo -e "\033[1;32m  Installation complete!\033[0m"
echo -e "\033[1;32m============================================================\033[0m"
echo ""
echo "  Container:      $CONTAINER_NAME (fedora:$FEDORA_VERSION)"
echo "  Toggle script:  $TOGGLE_DST"
echo "  App menu entry: $DESKTOP_DST"
echo ""
echo "  Active configuration:"
echo "    Zones:       $ZONE_LEFT, $ZONE_MIDDLE, $ZONE_RIGHT"
echo "    Brightness:  $BRIGHTNESS"
echo "    Effect:      $EFFECT"
echo ""
echo "  Next steps:"
echo "  1. Search for 'MSI Keyboard Toggle' in the KDE application menu"
echo "  2. Right-click the icon > Add to taskbar"
echo "  3. To change colors: re-run install-msiklm.sh"
echo ""
echo "  You can now delete the installer folder if you no longer need it."
echo ""
