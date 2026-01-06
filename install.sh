#!/usr/bin/env bash
set -euo pipefail

# One-liner friendly installer for this repo.
# After uploading to GitHub, run:
#   curl -fsSL https://raw.githubusercontent.com/<you>/<repo>/main/install.sh | sudo bash
#
# It installs /usr/local/bin/ug67-openvpn
#
# IMPORTANT:
# - Edit RAW_URL below to point to your repo's ug67_openvpn_tcp.sh.

if [[ $EUID -ne 0 ]]; then
  echo "Please run as root (use sudo)."
  exit 1
fi

DEST="/usr/local/bin/ug67-openvpn"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

RAW_URL="${RAW_URL:-https://raw.githubusercontent.com/sadrazkh/ug67-openvpn-tcp-setup/main/ug67_openvpn_tcp.sh}"

echo "[*] Downloading: $RAW_URL"
curl -fsSL "$RAW_URL" -o "$TMP/ug67_openvpn_tcp.sh"

install -m 0755 "$TMP/ug67_openvpn_tcp.sh" "$DEST"

echo "✅ Installed: $DEST"
echo "Next:"
echo "  sudo ug67-openvpn init"
echo "  sudo ug67-openvpn add-client ug67_1"
