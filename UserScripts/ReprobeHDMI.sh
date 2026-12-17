#!/usr/bin/env bash
set -euo pipefail

# Follow /dev/dri/nvidia-dgpu-card -> e.g. card0 or card1
CARD_NAME=$(basename "$(readlink -f /dev/dri/nvidia-dgpu-card)")
DRM_STATUS="/sys/class/drm/${CARD_NAME}-HDMI-A-1/status"

if [[ -f "$DRM_STATUS" ]]; then
    echo detect | sudo tee "$DRM_STATUS" >/dev/null
    echo "Re-probed $DRM_STATUS -> $(cat "$DRM_STATUS")"
else
    echo "Error: $DRM_STATUS not found"
    exit 1
fi