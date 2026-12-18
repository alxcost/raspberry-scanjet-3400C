![Raspberry Pi Scan Server: HP ScanJet 3400C to Raspberry Pi to any browser](images/banner.svg)

# HP ScanJet 3400C + scanservjs on Raspberry Pi (armhf)

Retrofits an HP ScanJet 3400C (niash backend, USB ID 03f0:0405) with a Raspberry Pi (32-bit / armhf), providing browser-based network scanning via scanservjs.
Although this is a guide for a specific scanner, I'm sure it will work with any other supported by the same backend. I'm merely sharing this as it might be useful to someone.

## Overview

`install.sh` runs all the steps below in one go (`bash install.sh`). The steps are also listed individually if you prefer to run them by hand.

![Deployment overview: architecture, install steps, checks and gotchas](images/deployment-overview.svg)

---

## 1. Install SANE

```bash
sudo apt update
sudo apt install -y sane-utils curl wget
sudo scanimage -L
```

---

## 2. Install Node.js (choose one method)

### Option A – NodeSource (easiest, limited armhf support)

```bash
sudo apt remove -y nodejs npm || true
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt install -y nodejs
node -v   # should show v18.x.x
```

### Option B – Official binary (more versions available for armv7l)

```bash
# Example for Node 20
sudo apt remove -y nodejs npm || true
cd /tmp
wget https://nodejs.org/dist/v20.18.1/node-v20.18.1-linux-armv7l.tar.xz
sudo tar -xJf node-v20.18.1-linux-armv7l.tar.xz -C /usr/local --strip-components=1
rm -f node-v20.18.1-linux-armv7l.tar.xz
node -v
```

### Architecture Notes

In case your Raspberry Pi runs a 32-bit OS (armhf), even on 64-bit capable hardware:
- **NodeSource (apt):** Limited armhf support. Newer versions often fail with `Only amd64, arm64 are supported`. Node 18 is the safe/recommended choice via this method.
- **Official nodejs.org binaries:** Still publish `linux-armv7l` builds for many versions (20, 22, etc.). More flexible but requires manual install.
- armv7 support is marked **Experimental** in recent Node.js releases.
- ARMv6 boards (Pi 1, Pi Zero / Zero W) are not covered: there are no official `armv6l` builds, so Option B's binary will not run there.
- Working combination that was verified: **Node.js 18 + scanservjs v3.2.0**

---

## 3. Install scanservjs (pinned version)

```bash
curl -s https://raw.githubusercontent.com/sbs20/scanservjs/master/bootstrap.sh | \
  sudo bash -s -- -v v3.2.0
```

---

## 4. Fix USB permissions

```bash
sudo usermod -aG scanner scanservjs
sudo usermod -aG scanner saned

# Permanent udev rule
echo 'ATTRS{idVendor}=="03f0", ATTRS{idProduct}=="0405", MODE="0664", GROUP="scanner", ENV{libsane_matched}="yes"' | \
  sudo tee /etc/udev/rules.d/99-hp-scanjet3400c.rules

sudo udevadm control --reload-rules
sudo udevadm trigger
sudo systemctl restart scanservjs
```

---

## 5. Enable & verify

```bash
sudo systemctl enable scanservjs
sudo systemctl status scanservjs
sudo -u scanservjs scanimage -L   # the service user must see the scanner
journalctl -u scanservjs -f       # follow logs (Ctrl+C to stop)
```

Web UI: `http://<pi-ip>:8080`

---

## Notes & Gotchas

- Prefer **Node 18 via NodeSource** for maximum stability on armhf.
- Official binaries allow newer Node versions but require manual management.
- scanservjs **v3.2.0** is the last version confirmed working well on armhf.
- niash backend dislikes decimal geometry values (`-x 212.9`), it will not allow you to scan. Use whole numbers or standard paper sizes (A4/Letter).

---

## Useful Commands

```bash
sudo systemctl status scanservjs
journalctl -u scanservjs -e
sudo scanimage -L
sudo -u scanservjs scanimage -L
sudo systemctl restart scanservjs
```

---

## Credits

This project would not be possible without [scanservjs](https://github.com/sbs20/scanservjs) by [Sam Strachan (sbs20)](https://github.com/sbs20) and its contributors, which provides the web interface. Thank you!

Thanks to the [SANE project](http://www.sane-project.org/) and its contributors, whose drivers (including the `niash` backend for the HP ScanJet 3400C) let this old scanner keep working on emergencies when I couldn't access a modern scanner. Just kidding, it's actually my main scanner now.

Raspberry Pi is a trademark of Raspberry Pi Ltd. This project is not affiliated with or endorsed by Raspberry Pi Ltd or HP.
