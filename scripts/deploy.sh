#!/usr/bin/env bash
set -Eeuo pipefail

: "${DEPLOY_HOST:?Setează DEPLOY_HOST}"
: "${DEPLOY_USER:?Setează DEPLOY_USER}"
: "${PULSBOARD_IMAGE:?Setează PULSBOARD_IMAGE}"
: "${PULSBOARD_TAG:?Setează PULSBOARD_TAG}"
DEPLOY_PATH="${DEPLOY_PATH:-/opt/pulsboard}"
KNOWN_HOSTS_FILE="${DEPLOY_KNOWN_HOSTS_FILE:-$HOME/.ssh/known_hosts}"
[[ -s "$KNOWN_HOSTS_FILE" ]] || { echo 'Lipsește fișierul known_hosts; verificarea identității serverului este obligatorie.' >&2; exit 2; }

[[ "$DEPLOY_HOST" =~ ^[A-Za-z0-9.-]+$ ]] || { echo 'DEPLOY_HOST invalid' >&2; exit 2; }
[[ "$DEPLOY_USER" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]] || { echo 'DEPLOY_USER invalid' >&2; exit 2; }
[[ "$PULSBOARD_IMAGE" =~ ^[a-z0-9./_-]+$ ]] || { echo 'PULSBOARD_IMAGE invalid' >&2; exit 2; }
[[ "$PULSBOARD_TAG" =~ ^[A-Za-z0-9._-]+$ ]] || { echo 'PULSBOARD_TAG invalid' >&2; exit 2; }
[[ "$DEPLOY_PATH" == /* ]] || { echo 'DEPLOY_PATH trebuie să fie absolut' >&2; exit 2; }

printf -v quoted_path '%q' "$DEPLOY_PATH"
printf -v quoted_image '%q' "$PULSBOARD_IMAGE"
printf -v quoted_tag '%q' "$PULSBOARD_TAG"

ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$KNOWN_HOSTS_FILE" \
  "${DEPLOY_USER}@${DEPLOY_HOST}" \
  "mkdir -p ${quoted_path} && cd ${quoted_path} && export PULSBOARD_IMAGE=${quoted_image} PULSBOARD_TAG=${quoted_tag} && docker compose pull web worker && docker compose up -d --remove-orphans web worker && docker compose ps"

if [[ "${RUN_HEALTHCHECK:-true}" == "true" ]]; then
  BASE_URL="${HEALTHCHECK_URL:-http://${DEPLOY_HOST}:8000}" "$(dirname "$0")/healthcheck.sh"
fi
