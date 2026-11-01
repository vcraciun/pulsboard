#!/usr/bin/env bash
set -Eeuo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1:8000}"
BASE_URL="${BASE_URL%/}"

for endpoint in health ready; do
  curl --fail --silent --show-error --max-time 5 "${BASE_URL}/${endpoint}" >/dev/null
  printf 'OK: %s/%s\n' "$BASE_URL" "$endpoint"
done

curl --fail --silent --show-error --max-time 5 "${BASE_URL}/api/targets" >/dev/null
printf 'OK: %s/api/targets\n' "$BASE_URL"
