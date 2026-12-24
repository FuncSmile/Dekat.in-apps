#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://127.0.0.1:8080}"
REQUESTS="${2:-50}"
MAX_P95_MS=500

benchmark_endpoint() {
  local path="$1"
  local tmp_times
  tmp_times="$(mktemp)"
  local errors=0

  for _ in $(seq 1 "$REQUESTS"); do
    local result
    result="$(curl -sS -o /dev/null -w "%{http_code} %{time_total}" "${BASE_URL}${path}")"
    local code
    code="$(echo "$result" | awk '{print $1}')"
    local secs
    secs="$(echo "$result" | awk '{print $2}')"

    if [[ "$code" != "200" ]]; then
      errors=$((errors + 1))
    fi
    awk -v s="$secs" 'BEGIN { printf "%.2f\n", s * 1000 }' >> "$tmp_times"
  done

  sort -n "$tmp_times" -o "$tmp_times"
  local p50_idx=$(( (REQUESTS * 50 + 99) / 100 ))
  local p95_idx=$(( (REQUESTS * 95 + 99) / 100 ))
  local p50
  p50="$(sed -n "${p50_idx}p" "$tmp_times")"
  local p95
  p95="$(sed -n "${p95_idx}p" "$tmp_times")"
  local max
  max="$(tail -n 1 "$tmp_times")"
  rm -f "$tmp_times"

  echo "[LOAD] ${path}: requests=${REQUESTS} errors=${errors} p50=${p50}ms p95=${p95}ms max=${max}ms"

  if [[ "$errors" -gt 0 ]]; then
    echo "FAIL: ${errors} non-200 responses on ${path}" >&2
    exit 1
  fi

  awk -v p95="$p95" -v limit="$MAX_P95_MS" 'BEGIN { exit !(p95 < limit) }' || {
    echo "FAIL: p95 (${p95}ms) exceeded ${MAX_P95_MS}ms threshold on ${path}" >&2
    exit 1
  }
}

echo "Running Dekat.in API load test against ${BASE_URL} (${REQUESTS} requests per endpoint)..."
benchmark_endpoint "/api/v1/health"
benchmark_endpoint "/api/v1/categories"
echo "PASS: All endpoints met p95 < ${MAX_P95_MS}ms with 0 errors."
