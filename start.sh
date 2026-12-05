#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT"

export COREPACK_ENABLE_DOWNLOAD_PROMPT=0

API_MODE="start"
if [ "${1:-}" = "--dev" ]; then
  API_MODE="dev"
fi

echo "==> Starting Docker containers (PostgreSQL + Redis)..."
docker-compose up -d

echo "==> Waiting for PostgreSQL (5433) and Redis (6380)..."
for i in $(seq 1 30); do
  if pg_isready -h localhost -p 5433 >/dev/null 2>&1 && [ "$(redis-cli -h localhost -p 6380 ping 2>/dev/null || true)" = "PONG" ]; then
    break
  fi
  if [ "$i" -eq 30 ]; then
    echo "Error: PostgreSQL or Redis did not become ready in time." >&2
    exit 1
  fi
  sleep 1
done

is_listening() {
  ss -ltn | grep -qE ":${1}\b"
}

if is_listening 3001; then
  echo "==> API already running on port 3001."
else
  if [ "$API_MODE" = "start" ] && [ ! -f "$REPO_ROOT/apps/api/dist/main.js" ]; then
    API_MODE="dev"
  fi
  echo "==> Starting Backend API (port 3001, mode: ${API_MODE})..."
  nohup pnpm --filter @openestate/api "$API_MODE" >/tmp/openestate-api.log 2>&1 </dev/null &
fi

if is_listening 5173; then
  echo "==> Staff Admin (web) already running on port 5173."
else
  echo "==> Starting Staff Admin (port 5173)..."
  nohup pnpm --filter @openestate/web dev >/tmp/openestate-web.log 2>&1 </dev/null &
fi

if is_listening 5174; then
  echo "==> Portal already running on port 5174."
else
  echo "==> Starting Customer & Broker Portal (port 5174)..."
  nohup pnpm --filter @openestate/portal dev >/tmp/openestate-portal.log 2>&1 </dev/null &
fi

if is_listening 5175; then
  echo "==> Marketing Website already running on port 5175."
else
  echo "==> Starting Marketing Website (port 5175)..."
  nohup pnpm --filter @openestate/website dev --port 5175 >/tmp/openestate-website.log 2>&1 </dev/null &
fi

echo "==> Waiting for services to respond..."
for i in $(seq 1 40); do
  if curl -fsS http://127.0.0.1:3001/api/v1/health >/dev/null 2>&1 \
    && curl -fsS http://127.0.0.1:5173/ >/dev/null 2>&1 \
    && curl -fsS http://127.0.0.1:5174/portal/login >/dev/null 2>&1 \
    && curl -fsS http://127.0.0.1:5175/ >/dev/null 2>&1; then
    echo ""
    echo "OpenEstate is ready!"
    echo "  Staff Admin:            http://localhost:5173"
    echo "  Customer/Broker Portal: http://localhost:5174/portal"
    echo "  Marketing Website:      http://localhost:5175"
    echo "  Backend API:            http://localhost:3001/api/v1"
    echo "  Swagger Docs:           http://localhost:3001/api/v1/docs"
    echo ""
    echo "Logs: /tmp/openestate-{api,web,portal,website}.log"
    exit 0
  fi
  sleep 1
done

echo "Timed out waiting for services. Check logs in /tmp/openestate-*.log" >&2
exit 1

