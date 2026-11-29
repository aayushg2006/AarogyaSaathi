#!/usr/bin/env bash
# Run on the VPS from the repo root:  API_DOMAIN=api.example.in ./deploy/deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
: "${API_DOMAIN:?export API_DOMAIN first}"
test -f ../services/api/.env || { echo "missing services/api/.env"; exit 1; }
git pull --ff-only
docker compose up -d --build
docker compose ps
echo "Check: curl -s https://${API_DOMAIN}/health"
