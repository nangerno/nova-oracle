#!/usr/bin/env bash
# How the external VPS should reach this GPU oracle reliably.
#
# Preferred (stable, no third-party tunnel, no 524):
#   On the lab VPS, keep an SSH local-forward up, then point ORACLE_URL at loopback.
#
#   ssh -fN -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
#       -o ServerAliveCountMax=3 \
#       -L 8000:127.0.0.1:8000 root@GPU_PUBLIC_IP
#   export ORACLE_URL=http://127.0.0.1:8000
#   export ORACLE_TOKEN=...   # from this host's .env
#
# Fallback (bore.pub): read the live URL from this host — it can change if bore
# reconnects, so always refresh before a long matrix:
#
#   ssh root@GPU_PUBLIC_IP 'cat /root/nova-oracle/PUBLIC_URL.txt'
#
# Direct IP (only if the provider maps TCP 8000):
#   http://GPU_PUBLIC_IP:8000
set -euo pipefail
cd "$(dirname "$0")/.."
PUBLIC_IP="$(curl -fsS -m 5 https://ifconfig.me || curl -fsS -m 5 https://api.ipify.org || true)"
TOKEN="$(grep '^ORACLE_TOKEN=' .env | cut -d= -f2-)"
PORT="$(grep '^ORACLE_PORT=' .env | cut -d= -f2-)"
URL="$(cat PUBLIC_URL.txt 2>/dev/null || true)"

echo "gpu_public_ip=${PUBLIC_IP:-unknown}"
echo "oracle_bind=0.0.0.0:${PORT}"
echo "oracle_token=${TOKEN}"
echo "bore_public_url=${URL:-none}"
echo
echo "lab_preferred:"
echo "  ssh -fN -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -L ${PORT}:127.0.0.1:${PORT} root@${PUBLIC_IP:-GPU_IP}"
echo "  export ORACLE_URL=http://127.0.0.1:${PORT}"
echo "  export ORACLE_TOKEN=${TOKEN}"
echo
echo "lab_fallback_bore:"
echo "  export ORACLE_URL=${URL:-http://bore.pub:PORT}"
echo "  export ORACLE_TOKEN=${TOKEN}"
