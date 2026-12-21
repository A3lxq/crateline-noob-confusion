#!/bin/bash
set -e

: "${CTF_SECRET:?CTF_SECRET must be set}"
export CTF_SECRET

flag() { python3 /opt/generate_flags.py "$1"; }

DEPLOY_PASSWORD="Threadcount-CI-R3lease!"  # fixed/narrative -- discoverable only via the real RCE

echo "[*] Initializing Threadcount Software CI dashboard..."

mkdir -p /opt/app
cp /opt/app_src/app.py /opt/app/app.py
sed -i "s/{flag1}/$(flag 1)/" /opt/app/app.py
sed -i "s/{flag2}/$(flag 2)/" /opt/app/app.py
sed -i "s/{flag3}/$(flag 3)/" /opt/app/app.py

# --- ci-runner: the unprivileged OS account whose shell the dependency- --
# --- confusion install-hook actually executes under -----------------------
if ! id ci-runner &>/dev/null; then
    useradd -m -s /bin/bash ci-runner
fi
echo "ci-runner:${DEPLOY_PASSWORD}" | chpasswd
mkdir -p /run/sshd
ssh-keygen -A

HOME_DIR="/home/ci-runner"
mkdir -p "$HOME_DIR/.build_secrets"
cat << EOF > "$HOME_DIR/.build_secrets/flag4_proof.txt"
$(flag 4)
EOF
cat << EOF > "$HOME_DIR/.ci_deploy_password"
Deploy credential for ci-runner (rotate every release, nobody has):
password: ${DEPLOY_PASSWORD}

flag5: $(flag 5)
EOF
chown -R ci-runner:ci-runner "$HOME_DIR"
chmod 700 "$HOME_DIR/.build_secrets"
chmod 600 "$HOME_DIR/.build_secrets/flag4_proof.txt" "$HOME_DIR/.ci_deploy_password"

echo "$(flag 6)" > "$HOME_DIR/user.txt"
cat << EOF > "$HOME_DIR/notes.txt"
To-do:
- Stop letting the pipeline pip-install from two indexes with no
  version pinning via '=='.
- Ops gave me passwordless sudo on 'pip3' for a one-off internal-tool
  install, ages ago. Never got around to asking for anything narrower.

Flag 7: $(flag 7)
EOF
chown ci-runner:ci-runner "$HOME_DIR/user.txt" "$HOME_DIR/notes.txt"
chmod 600 "$HOME_DIR/user.txt"
chmod 644 "$HOME_DIR/notes.txt"

cat << EOF > /var/log/ci-audit.log
[audit] requirements.txt has no hash-pinning or --index-url-only lock
[audit] ci-runner has broad sudo on pip3, flagged twice, never fixed

Flag 8: $(flag 8)
EOF
chown root:root /var/log/ci-audit.log
chmod 600 /var/log/ci-audit.log

cat << 'EOF' > /etc/sudoers.d/ci-runner
ci-runner ALL=(ALL) NOPASSWD: /usr/bin/pip3
EOF
chmod 440 /etc/sudoers.d/ci-runner

mkdir -p /root
cat << EOF > /root/decommission_notes.txt
This CI box is getting replaced with a real artifact-signing pipeline
next quarter. Until then, 'pip3 install' as root via sudo is apparently
fine.

Flag 9: $(flag 9)
EOF
chmod 600 /root/decommission_notes.txt

echo "$(flag 10)" > /root/root.txt
chmod 600 /root/root.txt

cd /opt/app
python3 app.py &
exec /usr/sbin/sshd -D -e
