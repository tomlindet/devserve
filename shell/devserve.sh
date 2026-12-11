# devserve shell settings, sourced from ~/.bashrc above its interactive guard,
# so every shell (including non-login, IDE, and agent shells) gets them.
#
# DEVSERVE_HOST: this machine's tailnet name (<machine>.<tailnet>.ts.net), for
#   dev servers that print their devserve URL (vite/tailnet-url.ts).
# __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS: lets Vite answer requests for any
#   name of the tailnet, which its host check blocks otherwise.
if command -v tailscale >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  DEVSERVE_HOST=$(tailscale status --json 2>/dev/null | jq -r '.Self.DNSName // empty' | sed 's/\.$//')
  if [ -n "$DEVSERVE_HOST" ]; then
    export DEVSERVE_HOST
    export __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS=".${DEVSERVE_HOST#*.}"
  else
    unset DEVSERVE_HOST
  fi
fi
