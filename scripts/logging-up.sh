#!/usr/bin/env bash
# Start and verify the local app, monitoring, and logging stack.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  echo "==> Creating .env from .env.example"
  cp .env.example .env
fi

COMPOSE=(
  docker compose
  -f docker-compose.yml
  -f docker-compose.monitoring.yml
  -f docker-compose.logging.yml
)

local_url() {
  local binding
  binding=$("${COMPOSE[@]}" port "$1" "$2") || return
  printf 'http://localhost:%s' "${binding##*:}"
}

check_http() {
  printf '==> Checking %s\n' "$1"
  curl --fail --silent --show-error --output /dev/null \
    --retry 5 --retry-delay 2 --retry-connrefused --max-time 5 "$1"
}

echo "==> Building and starting CloudLab (app + monitoring + logging)"
if ! "${COMPOSE[@]}" up --build --wait --wait-timeout 180; then
  "${COMPOSE[@]}" ps -a
  exit 1
fi

dashboard=$(local_url frontend 3000)
api=$(local_url backend 8080)
prometheus=$(local_url prometheus 9090)
grafana=$(local_url grafana 3000)
loki=$(local_url loki 3100)
alertmanager=$(local_url alertmanager 9093)
promtail=$(local_url promtail 9080)

check_http "$dashboard/"
check_http "$api/actuator/health"
check_http "$alertmanager/-/ready"
check_http "$promtail/ready"

"${COMPOSE[@]}" ps
printf '\nCloudLab is ready\n'
printf '  Dashboard:    %s\n' "$dashboard"
printf '  Platform API: %s\n' "$api/api/server/status"
printf '  Actuator:     %s\n' "$api/actuator/health"
printf '  Prometheus:   %s\n' "$prometheus/targets"
printf '  Grafana:      %s\n' "$grafana"
printf '  Loki:         %s\n' "$loki/ready"
printf '  Alertmanager: %s\n' "$alertmanager"
printf '  Promtail:     %s\n' "$promtail/ready"
printf '\nStop: ./scripts/logging-down.sh\n'
