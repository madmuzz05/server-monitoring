#!/usr/bin/env bash
# Jalanin stack monitoring. Aman dijalanin berulang kali.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker belum terpasang. Jalanin dulu: ./scripts/install-docker.sh"
  exit 1
fi

if [[ ! -f .env ]]; then
  cp .env.example .env
  PASS="$(LC_ALL=C tr -dc 'A-Za-z0-9' < <(head -c 300 /dev/urandom))"
  PASS="${PASS:0:20}"
  sed -i "s/^GRAFANA_ADMIN_PASSWORD=.*/GRAFANA_ADMIN_PASSWORD=${PASS}/" .env
  chmod 600 .env
  echo ".env dibuat dengan password Grafana random."
fi

docker compose pull
docker compose up -d

set -a
# shellcheck disable=SC1091
. ./.env
set +a
IP="$(hostname -I | awk '{print $1}')"

echo
echo "Selesai. Buka Grafana di: http://<IP_PUBLIK_VM>:${GRAFANA_PORT:-3000}"
echo "  (IP private VM ini: ${IP})"
echo "  user     : ${GRAFANA_ADMIN_USER:-admin}"
echo "  password : lihat GRAFANA_ADMIN_PASSWORD di $(pwd)/.env"
echo
echo "Kalau belum bisa diakses, buka port-nya: ./scripts/open-firewall.sh ${GRAFANA_PORT:-3000} <IP_LO>"
