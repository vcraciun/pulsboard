#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 || -z "${1:-}" ]]; then
  echo "Utilizare: $0 <tag-imagine-anterior>" >&2
  exit 2
fi
[[ "$1" =~ ^[A-Za-z0-9._-]+$ ]] || { echo 'Tag invalid' >&2; exit 2; }

export PULSBOARD_TAG="$1"
exec "$(dirname "$0")/deploy.sh"
