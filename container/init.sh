#!/bin/bash
# ============================================================
# Executed INSIDE the container as root via podman exec
# Do not run manually
# ============================================================
set -e

DNF_OPTS="--setopt=timeout=300 --setopt=retries=10 --setopt=max_parallel_downloads=3"
PACKAGES="git gcc make hidapi-devel"

echo "[container] Cleaning corrupted cache entries..."
dnf clean dbcache

# ------------------------------------------------------------
# Phase 1: Download packages (retried until complete)
# Each attempt benefits from previously cached packages
# ------------------------------------------------------------
echo "[container] Downloading packages..."
MAX_ATTEMPTS=10
for ATTEMPT in $(seq 1 $MAX_ATTEMPTS); do
    echo "[container] Download attempt $ATTEMPT/$MAX_ATTEMPTS..."
    if dnf install -y --downloadonly $DNF_OPTS $PACKAGES; then
        echo "[container] All packages downloaded successfully."
        break
    fi
    if [ "$ATTEMPT" -eq "$MAX_ATTEMPTS" ]; then
        echo "[container] ERROR: Download failed after $MAX_ATTEMPTS attempts." >&2
        exit 1
    fi
    echo "[container] Network issue detected, retrying in 5 seconds..."
    echo "[container] Already cached packages will be skipped on next attempt."
    sleep 5
done

# ------------------------------------------------------------
# Phase 2: Install from local cache (no network required)
# ------------------------------------------------------------
echo "[container] Installing from local cache..."
dnf install -y --cacheonly $PACKAGES
echo "[container] Dependencies installed successfully."

# ------------------------------------------------------------
# Build and install MSIKLM
# ------------------------------------------------------------
echo "[container] Cloning MSIKLM repository..."
rm -rf /tmp/MSIKLM
for ATTEMPT in 1 2 3; do
    echo "[container] Clone attempt $ATTEMPT/3..."
    if git clone --depth=1 https://github.com/Gibtnix/MSIKLM.git /tmp/MSIKLM; then
        break
    fi
    if [ "$ATTEMPT" -eq 3 ]; then
        echo "[container] ERROR: Failed to clone MSIKLM after 3 attempts." >&2
        exit 1
    fi
    rm -rf /tmp/MSIKLM
    echo "[container] Retrying in 5 seconds..."
    sleep 5
done

echo "[container] Compiling and installing..."
cd /tmp/MSIKLM
make
make install

echo "[container] Verifying installation..."
if command -v msiklm &>/dev/null; then
    echo "[container] msiklm installed successfully at $(command -v msiklm)"
else
    echo "[container] ERROR: msiklm not found after installation" >&2
    exit 1
fi

echo "[container] Setup complete."
