#!/usr/bin/env bash
# Installs devserve for the current user, from this checkout:
#   ~/.local/bin/devserve                    -> ./devserve
#   ~/.config/systemd/user/devserve.service  -> ./systemd/devserve.service
#   ~/.bashrc sources ./shell/devserve.sh, above its interactive guard
# then enables and (re)starts the service. Safe to run again.
set -euo pipefail

repo=$(cd "$(dirname "$0")" && pwd)
user=$(id -un)

for tool in tailscale ss python3 jq systemctl; do
  command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }
done

operator=$(tailscale debug prefs 2>/dev/null | jq -r '.OperatorUser // empty' || true)
if [ "$operator" != "$user" ]; then
  echo "Tailscale Serve needs $user as operator, run once:" >&2
  echo "  sudo tailscale set --operator=$user" >&2
  exit 1
fi

mkdir -p ~/.local/bin ~/.config/systemd/user
ln -sfn "$repo/devserve" ~/.local/bin/devserve
ln -sfn "$repo/systemd/devserve.service" ~/.config/systemd/user/devserve.service

line="[ -f \"$repo/shell/devserve.sh\" ] && . \"$repo/shell/devserve.sh\""
if ! grep -qF "$repo/shell/devserve.sh" ~/.bashrc 2>/dev/null; then
  block="# devserve: tailnet host for dev servers (above the interactive guard, so every shell gets it)
$line
"
  if grep -q '^case \$- in' ~/.bashrc 2>/dev/null; then
    python3 - "$block" <<'EOF'
import os, sys
path = os.path.expanduser('~/.bashrc')
text = open(path).read()
marker = "# If not running interactively, don't do anything\ncase $- in"
at = text.find(marker) if marker in text else text.find('case $- in')
open(path, 'w').write(text[:at] + sys.argv[1] + '\n' + text[at:])
EOF
  else
    printf '\n%s' "$block" >> ~/.bashrc
  fi
  echo "added to ~/.bashrc: $line"
fi

# Lingering keeps the user service running without an open session.
[ "$(loginctl show-user "$user" -p Linger --value 2>/dev/null)" = yes ] ||
  echo "note: run 'sudo loginctl enable-linger $user' to start devserve at boot without a login" >&2

systemctl --user daemon-reload
systemctl --user enable devserve.service >/dev/null
systemctl --user restart devserve.service
echo "devserve running: journalctl --user -u devserve -f, devserve list"
