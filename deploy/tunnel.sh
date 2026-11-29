#!/usr/bin/env bash
# Public TCP tunnel via bore.pub (avoids Cloudflare 524 on long score/register).
# Prefers BORE_REMOTE_PORT; falls back to an ephemeral port if busy.
# Watchdog restarts bore when PUBLIC_URL/health fails.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p logs

PORT_LOCAL="${ORACLE_PORT:-8000}"
PORT_REMOTE="${BORE_REMOTE_PORT:-47011}"
HOST_LOCAL="${BORE_LOCAL_HOST:-127.0.0.1}"
WATCH_EVERY="${TUNNEL_WATCH_S:-20}"
BORE_BIN="${BORE_BIN:-/usr/local/bin/bore}"

write_url() {
  printf '%s\n' "$1" > PUBLIC_URL.txt.tmp
  mv -f PUBLIC_URL.txt.tmp PUBLIC_URL.txt
  cp -f PUBLIC_URL.txt DIRECT_URL.txt
  echo "public_url $1"
}

start_bore() {
  local rport="$1"
  : > logs/tunnel-bore.log
  if [[ "$rport" == "0" ]]; then
    "$BORE_BIN" local "$PORT_LOCAL" --local-host "$HOST_LOCAL" --to bore.pub --port 0 \
      >logs/tunnel-bore.log 2>&1 &
  else
    "$BORE_BIN" local "$PORT_LOCAL" --local-host "$HOST_LOCAL" --to bore.pub --port "$rport" \
      >logs/tunnel-bore.log 2>&1 &
  fi
  echo $!
}

await_listen() {
  local pid="$1" deadline=$((SECONDS + 20))
  while (( SECONDS < deadline )); do
    if ! kill -0 "$pid" 2>/dev/null; then
      return 1
    fi
    if grep -q 'listening at bore.pub:' logs/tunnel-bore.log 2>/dev/null; then
      local hostport
      hostport=$(grep -oE 'bore\.pub:[0-9]+' logs/tunnel-bore.log | tail -1)
      echo "http://${hostport}"
      return 0
    fi
    if grep -qi 'port already in use\|error' logs/tunnel-bore.log 2>/dev/null; then
      # let process exit; caller handles
      sleep 0.5
    fi
    sleep 0.4
  done
  return 1
}

pkill -f 'bore local' 2>/dev/null || true
sleep 1

echo "tunnel starting local=${HOST_LOCAL}:${PORT_LOCAL} prefer_remote=${PORT_REMOTE}"

while true; do
  url=""
  bore_pid=""

  for candidate in "$PORT_REMOTE" 0; do
    echo "trying remote_port=${candidate}"
    bore_pid=$(start_bore "$candidate")
    echo "bore pid=$bore_pid remote=${candidate}"
    if url=$(await_listen "$bore_pid"); then
      break
    fi
    echo "bind failed for remote=${candidate}; log:" >&2
    cat logs/tunnel-bore.log >&2 || true
    kill "$bore_pid" 2>/dev/null || true
    wait "$bore_pid" 2>/dev/null || true
    bore_pid=""
    url=""
  done

  if [[ -z "$url" || -z "$bore_pid" ]]; then
    echo "could not establish bore tunnel; retry in 5s" >&2
    sleep 5
    continue
  fi

  write_url "$url"
  echo "watchdog armed for $url every ${WATCH_EVERY}s"

  while kill -0 "$bore_pid" 2>/dev/null; do
    sleep "$WATCH_EVERY"
    if ! curl -fsS -m 10 "$url/health" >/dev/null 2>&1; then
      echo "watchdog: $url/health failed; restarting bore" >&2
      break
    fi
  done

  kill "$bore_pid" 2>/dev/null || true
  sleep 1
  kill -9 "$bore_pid" 2>/dev/null || true
  wait "$bore_pid" 2>/dev/null || true
  echo "bore exited; restarting in 3s" >&2
  sleep 3
done
