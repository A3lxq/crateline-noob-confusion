#!/usr/bin/env bash
# remote-provision.sh — runs INSIDE the guest (invoked by provision.sh
# over SSH as ctfbuilder, with sudo). Native build: a real Flask
# service + a real ci-runner OS account, no Docker anywhere -- a
# direct translation of this box's own docker/entrypoint.sh + docker/
# app.py (see ctf-orchestrator/boxes-src/crateline-noob-confusion/docker/).
#
# Flags are STATIC (same convention as every other series VM): derived
# once from a fixed release secret at provisioning time, baked into
# this image -- not per-deployment-secret like the Docker build.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in (never hardcode it here -- this script is public)}"
export CTF_SECRET="$RELEASE_SECRET"
DEPLOY_PASSWORD="Threadcount-CI-R3lease!"  # fixed/narrative -- discoverable only via the real RCE

flag() { python3 /tmp/generate_flags.py "$1"; }

echo "[*] Initializing Threadcount Software CI dashboard (native VM build)..."

echo "== Installing Flask =="
sudo apt-get update -y
sudo apt-get install -y --no-install-recommends python3-pip python3-flask

echo "== Deploying app.py with flags substituted =="
sudo mkdir -p /opt/app
sudo cp /tmp/seed/app.py /opt/app/app.py
sudo sed -i "s/{flag1}/$(flag 1)/" /opt/app/app.py
sudo sed -i "s/{flag2}/$(flag 2)/" /opt/app/app.py
sudo sed -i "s/{flag3}/$(flag 3)/" /opt/app/app.py

echo "== ci-runner account (the one the install-hook RCE really runs as) =="
sudo id -u ci-runner >/dev/null 2>&1 || sudo useradd -m -s /bin/bash ci-runner
echo "ci-runner:${DEPLOY_PASSWORD}" | sudo chpasswd

HOME_DIR="/home/ci-runner"
sudo mkdir -p "$HOME_DIR/.build_secrets"
flag 4 | sudo tee "$HOME_DIR/.build_secrets/flag4_proof.txt" >/dev/null
sudo tee "$HOME_DIR/.ci_deploy_password" >/dev/null <<EOF
Deploy credential for ci-runner (rotate every release, nobody has):
password: ${DEPLOY_PASSWORD}

flag5: $(flag 5)
EOF
sudo chown -R ci-runner:ci-runner "$HOME_DIR"
sudo chmod 700 "$HOME_DIR/.build_secrets"
sudo chmod 600 "$HOME_DIR/.build_secrets/flag4_proof.txt" "$HOME_DIR/.ci_deploy_password"

flag 6 | sudo tee "$HOME_DIR/user.txt" >/dev/null
sudo tee "$HOME_DIR/notes.txt" >/dev/null <<EOF
To-do:
- Stop letting the pipeline pip-install from two indexes with no
  version pinning via '=='.
- Ops gave me passwordless sudo on 'pip3' for a one-off internal-tool
  install, ages ago. Never got around to asking for anything narrower.

Flag 7: $(flag 7)
EOF
sudo chown ci-runner:ci-runner "$HOME_DIR/user.txt" "$HOME_DIR/notes.txt"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

sudo tee /var/log/ci-audit.log >/dev/null <<EOF
[audit] requirements.txt has no hash-pinning or --index-url-only lock
[audit] ci-runner has broad sudo on pip3, flagged twice, never fixed

Flag 8: $(flag 8)
EOF
sudo chown root:root /var/log/ci-audit.log
sudo chmod 600 /var/log/ci-audit.log

echo "ci-runner ALL=(ALL) NOPASSWD: /usr/bin/pip3" | sudo tee /etc/sudoers.d/ci-runner >/dev/null
sudo chmod 440 /etc/sudoers.d/ci-runner

sudo mkdir -p /root
sudo tee /root/decommission_notes.txt >/dev/null <<EOF
This CI box is getting replaced with a real artifact-signing pipeline
next quarter. Until then, 'pip3 install' as root via sudo is apparently
fine.

Flag 9: $(flag 9)
EOF
sudo chmod 600 /root/decommission_notes.txt

flag 10 | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

echo "== Enabling SSH password auth for ci-runner only =="
sudo tee /etc/ssh/sshd_config.d/90-ci-runner-password-auth.conf >/dev/null <<'EOF'
Match User ci-runner
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-ci-runner-password-auth.conf
sudo sshd -t

echo "== Installing a systemd unit for the Flask dashboard =="
sudo tee /etc/systemd/system/crateline-app.service >/dev/null <<'EOF'
[Unit]
Description=Threadcount CI dashboard
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now crateline-app.service
sudo systemctl restart crateline-app.service

sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Done."
