#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT"

echo "==> Stopping Backend API (3001), Staff Admin (5173), Portal (5174), and Website (5175)..."
for port in 3001 5173 5174 5175; do
  if ss -ltn | grep -qE ":${port}\b"; then
    fuser -k "${port}/tcp" >/dev/null 2>&1 || true
    echo "  Stopped service on port ${port}"
  else
    echo "  Port ${port} was not running"
  fi
done

echo "==> Stopping Docker containers (PostgreSQL + Redis)..."
docker-compose down

echo ""
echo "OpenEstate stopped. (Database data in 'openestate_pgdata' volume is preserved.)"

