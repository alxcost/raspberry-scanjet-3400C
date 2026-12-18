#!/bin/bash
#==============================================================
# Install script: HP ScanJet 3400c + scanservjs on Raspberry Pi (armhf)
# Working baseline: 2026-12-17
#
# Architecture note (armhf / 32-bit ARM):
# - NodeSource apt repos: limited. Newer versions often reject armhf
#   ("Only amd64, arm64 are supported"). Node 18 is the safe choice here.
# - Official nodejs.org binaries: still publish linux-armv7l builds for
#   many versions (20, 22, etc.). More flexible but manual install.
# - armv7 support is Experimental in recent Node releases.
#==============================================================

set -e

echo "=== Node.js install method ==="
echo "1) NodeSource (apt)  - easiest, but armhf support is limited (recommend 18)"
echo "2) Official binary   - more versions available for armv7l, manual install"
METHOD=""
while [ "$METHOD" != "1" ] && [ "$METHOD" != "2" ]; do
  read -p "Choose method [1/2]: " METHOD
done

NODE_VER=""
until [[ "$NODE_VER" =~ ^[0-9]+$ ]]; do
  read -p "Node.js major version to install (e.g. 18, 20, 22): " NODE_VER
done

echo "=== 1. System update + SANE ==="
sudo apt update
sudo apt install -y sane-utils curl wget

echo "=== 2. Install Node.js ==="
sudo apt remove -y nodejs npm 2>/dev/null || true

if [ "$METHOD" = "1" ]; then
  echo "Using NodeSource for Node $NODE_VER ..."
  curl -fsSL https://deb.nodesource.com/setup_${NODE_VER}.x | sudo -E bash -
  sudo apt install -y nodejs
else
  echo "Using official binary for Node $NODE_VER (armv7l) ..."
  # Pick a recent patch version - adjust if needed
  case $NODE_VER in
    18) FULL_VER="18.20.5" ;;
    20) FULL_VER="20.18.1" ;;
    22) FULL_VER="22.12.0" ;;
    *)  echo "Unknown version, edit script with exact version"; exit 1 ;;
  esac

  cd /tmp
  wget -q https://nodejs.org/dist/v${FULL_VER}/node-v${FULL_VER}-linux-armv7l.tar.xz
  sudo tar -xJf node-v${FULL_VER}-linux-armv7l.tar.xz -C /usr/local --strip-components=1
  rm -f node-v${FULL_VER}-linux-armv7l.tar.xz
fi

echo "Node: $(node -v)  |  npm: $(npm -v)"

echo "=== 3. Install scanservjs v3.2.0 ==="
curl -s https://raw.githubusercontent.com/sbs20/scanservjs/master/bootstrap.sh | \
  sudo bash -s -- -v v3.2.0

echo "=== 4. Permissions ==="
for SVC_USER in scanservjs saned; do
  if id "$SVC_USER" >/dev/null 2>&1; then
    sudo usermod -aG scanner "$SVC_USER"
  else
    echo "WARNING: user '$SVC_USER' does not exist, could not add it to the scanner group."
  fi
done

echo 'ATTRS{idVendor}=="03f0", ATTRS{idProduct}=="0405", MODE="0664", GROUP="scanner", ENV{libsane_matched}="yes"' | \
  sudo tee /etc/udev/rules.d/99-hp-scanjet3400c.rules > /dev/null

sudo udevadm control --reload-rules
sudo udevadm trigger

echo "=== 5. Enable & start ==="
sudo systemctl enable scanservjs
sudo systemctl restart scanservjs
sleep 2
sudo systemctl status scanservjs --no-pager || true

echo ""
if systemctl is-active --quiet scanservjs; then
  echo "Done. Web UI: http://$(hostname -I | awk '{print $1}'):8080"
else
  echo "WARNING: scanservjs is not running. Check the logs: journalctl -u scanservjs -e"
fi
echo "Test scanner: sudo -u scanservjs scanimage -L"