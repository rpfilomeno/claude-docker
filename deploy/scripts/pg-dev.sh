#!/usr/bin/env bash
# pg-dev: a throwaway local PostgreSQL 16 for tests, no root and no Docker needed.
#   pg-dev start    create the cluster on first use, start it, print the URL
#   pg-dev stop
#   pg-dev status
#   pg-dev url      print the connection URL
# Defaults: 127.0.0.1:55432, user postgres, password dev (matches the OmniSyn test harness).
# Override with PG_DEV_PORT, PG_DEV_PASSWORD, PG_DEV_DATA, PG_BIN (directory holding initdb/pg_ctl).
set -euo pipefail

PORT="${PG_DEV_PORT:-55432}"
PASSWORD="${PG_DEV_PASSWORD:-dev}"
DATA="${PG_DEV_DATA:-$HOME/.pgdev/data}"
BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
# The Unix socket path is limited to 107 bytes, so keep it short (not under a long scratch dir).
SOCK="${PG_DEV_SOCK:-/tmp/pgdev}"
URL="postgres://postgres:${PASSWORD}@127.0.0.1:${PORT}/postgres"

running() { "$BIN/pg_ctl" -D "$DATA" status >/dev/null 2>&1; }

case "${1:-start}" in
  start)
    mkdir -p "$SOCK" "$(dirname "$DATA")"
    if [ ! -s "$DATA/PG_VERSION" ]; then
      pwfile="$(mktemp)"
      trap 'rm -f "$pwfile"' EXIT
      printf '%s' "$PASSWORD" >"$pwfile"
      "$BIN/initdb" -D "$DATA" -U postgres --pwfile="$pwfile" -A password -E UTF8 >/dev/null
    fi
    if ! running; then
      "$BIN/pg_ctl" -D "$DATA" -o "-p $PORT -h 127.0.0.1 -k $SOCK" -l "$DATA/../pg.log" -w start >/dev/null
    fi
    echo "$URL"
    ;;
  stop)
    running && "$BIN/pg_ctl" -D "$DATA" -m fast -w stop >/dev/null
    ;;
  status)
    if running; then echo "running: $URL"; else echo "stopped"; exit 3; fi
    ;;
  url)
    echo "$URL"
    ;;
  *)
    echo "usage: pg-dev [start|stop|status|url]" >&2
    exit 2
    ;;
esac
