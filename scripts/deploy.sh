#!/usr/bin/env bash
set -euo pipefail

# Unified Docker deployment helper for Dekat.in (Backend + Web Admin + Postgres/PostGIS + Redis + Nginx).

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="$ROOT_DIR/docker-compose.deploy.yml"
ENV_FILE="$ROOT_DIR/.env.deploy"
ENV_EXAMPLE="$ROOT_DIR/.env.deploy.example"
RELEASES_DIR="$ROOT_DIR/dekatin-backend/releases"
BACKUPS_DIR="$ROOT_DIR/backups"

usage() {
  cat <<'EOF'
Usage: ./scripts/deploy.sh <command> [options]

Commands:
  init [--force]          Create .env.deploy from .env.deploy.example with random secrets
  up | deploy             Validate .env.deploy, build & start full stack, wait for /health
  rebuild [service]       Rebuild and restart service (e.g. backend, admin, nginx)
  status                  Show running containers and live /health response
  logs [service]          Follow container logs (Ctrl+C to exit)
  down                    Stop stack containers (keeps DB, Redis, and upload volumes)
  backup-db               Dump PostgreSQL database to ./backups/dekatin-<timestamp>.sql.gz
  -h, --help              Show this help message

Quick start:
  1. ./scripts/deploy.sh init
  2. Edit .env.deploy (set CORS_ALLOWED_ORIGINS, ADMIN_SEED_EMAIL/PASSWORD, DEPLOY_HTTP_PORT)
  3. ./scripts/deploy.sh up
EOF
}

compose() {
  docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" "$@"
}

read_env_var() {
  local key="$1"
  grep -E "^${key}=" "$ENV_FILE" | tail -n1 | cut -d'=' -f2- | tr -d '\r' || true
}

gen_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex 32
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import secrets; print(secrets.token_hex(32))'
  else
    echo "Error: openssl or python3 is required to generate random secrets." >&2
    exit 1
  fi
}

cmd_init() {
  local force=false
  if [[ "${1:-}" == "--force" ]]; then
    force=true
  fi

  if [[ -f "$ENV_FILE" && "$force" == false ]]; then
    echo "Error: $ENV_FILE already exists. Use './scripts/deploy.sh init --force' to overwrite." >&2
    exit 1
  fi

  cp "$ENV_EXAMPLE" "$ENV_FILE"
  local pg_pass access_secret refresh_secret
  pg_pass="$(gen_secret | cut -c1-32)"
  access_secret="$(gen_secret)"
  refresh_secret="$(gen_secret)"

  sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=${pg_pass}|" "$ENV_FILE"
  sed -i "s|^JWT_ACCESS_SECRET=.*|JWT_ACCESS_SECRET=${access_secret}|" "$ENV_FILE"
  sed -i "s|^JWT_REFRESH_SECRET=.*|JWT_REFRESH_SECRET=${refresh_secret}|" "$ENV_FILE"

  echo "Created $ENV_FILE with freshly generated secrets."
  echo "Review CORS_ALLOWED_ORIGINS, DEPLOY_HTTP_PORT, and ADMIN_SEED_* before running './scripts/deploy.sh up'."
}

validate_env() {
  if [[ ! -f "$ENV_FILE" ]]; then
    echo "Error: $ENV_FILE not found. Run './scripts/deploy.sh init' first." >&2
    exit 1
  fi

  local pg_pass access_secret refresh_secret cors
  pg_pass="$(read_env_var POSTGRES_PASSWORD)"
  access_secret="$(read_env_var JWT_ACCESS_SECRET)"
  refresh_secret="$(read_env_var JWT_REFRESH_SECRET)"
  cors="$(read_env_var CORS_ALLOWED_ORIGINS)"

  if [[ -z "$pg_pass" || "$pg_pass" == REPLACE_WITH_* || "$pg_pass" == "password" ]]; then
    echo "Error: POSTGRES_PASSWORD in .env.deploy is missing or insecure." >&2
    exit 1
  fi

  if [[ -z "$access_secret" || "$access_secret" == REPLACE_WITH_* || "$access_secret" == "change_me" || "${#access_secret}" -lt 32 ]]; then
    echo "Error: JWT_ACCESS_SECRET must be set to a random string of at least 32 characters." >&2
    exit 1
  fi

  if [[ -z "$refresh_secret" || "$refresh_secret" == REPLACE_WITH_* || "$refresh_secret" == "change_me" || "${#refresh_secret}" -lt 32 ]]; then
    echo "Error: JWT_REFRESH_SECRET must be set to a random string of at least 32 characters." >&2
    exit 1
  fi

  if [[ "$access_secret" == "$refresh_secret" ]]; then
    echo "Error: JWT_ACCESS_SECRET and JWT_REFRESH_SECRET must be different." >&2
    exit 1
  fi

  if [[ -z "$cors" ]]; then
    echo "Error: CORS_ALLOWED_ORIGINS must be set in .env.deploy." >&2
    exit 1
  fi
}

wait_for_health() {
  local port
  port="$(read_env_var DEPLOY_HTTP_PORT)"
  port="${port:-80}"
  local url="http://127.0.0.1:${port}/health"

  echo "==> Waiting for $url (up to 60s)..."
  for _ in $(seq 1 30); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      echo "==> Stack is healthy!"
      echo "    Web Admin : http://localhost:${port}"
      echo "    API Health: http://localhost:${port}/health"
      echo "    API Docs  : http://localhost:${port}/docs"
      return 0
    fi
    sleep 2
  done

  echo "Warning: /health did not respond within 60s. Check './scripts/deploy.sh logs'." >&2
  return 1
}

cmd_up() {
  validate_env
  mkdir -p "$RELEASES_DIR"
  echo "==> Building and starting Dekat.in deployment stack..."
  compose up -d --build
  wait_for_health
}

cmd_rebuild() {
  validate_env
  local service="${1:-}"
  if [[ -z "$service" ]]; then
    echo "Usage: ./scripts/deploy.sh rebuild <backend|admin|nginx>" >&2
    exit 1
  fi
  echo "==> Rebuilding and restarting service: $service"
  compose up -d --build --no-deps "$service"
  wait_for_health
}

cmd_status() {
  validate_env
  compose ps
  local port
  port="$(read_env_var DEPLOY_HTTP_PORT)"
  port="${port:-80}"
  echo ""
  echo "==> /health check:"
  curl -fsS "http://127.0.0.1:${port}/health" || echo "(unreachable)"
  echo ""
}

cmd_logs() {
  validate_env
  if [[ -n "${1:-}" ]]; then
    compose logs -f --tail=100 "$1"
  else
    compose logs -f --tail=100
  fi
}

cmd_down() {
  validate_env
  echo "==> Stopping Dekat.in deployment stack (preserving volumes)..."
  compose down
}

cmd_backup_db() {
  validate_env
  mkdir -p "$BACKUPS_DIR"
  local pg_user pg_db stamp out_file
  pg_user="$(read_env_var POSTGRES_USER)"
  pg_user="${pg_user:-postgres}"
  pg_db="$(read_env_var POSTGRES_DB)"
  pg_db="${pg_db:-dekatin}"
  stamp="$(date -u +"%Y%m%d-%H%M%S")"
  out_file="$BACKUPS_DIR/dekatin-${stamp}.sql.gz"

  echo "==> Dumping database '$pg_db' to $out_file..."
  compose exec -T postgres pg_dump -U "$pg_user" -d "$pg_db" | gzip > "$out_file"
  echo "==> Backup completed: $out_file"
}

COMMAND="${1:-}"
shift || true

case "$COMMAND" in
  init) cmd_init "$@" ;;
  up|deploy) cmd_up ;;
  rebuild) cmd_rebuild "$@" ;;
  status) cmd_status ;;
  logs) cmd_logs "$@" ;;
  down) cmd_down ;;
  backup-db) cmd_backup_db ;;
  -h|--help|"") usage ;;
  *)
    echo "Unknown command: $COMMAND" >&2
    usage
    exit 1 ;;
esac
