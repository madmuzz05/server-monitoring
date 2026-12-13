#!/usr/bin/env bash
# Install Docker Engine + compose plugin di VM (Oracle Linux / RHEL / Rocky / Alma / Ubuntu / Debian)
set -euo pipefail

if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  echo "Docker + compose plugin udah terpasang: $(docker --version)"
  exit 0
fi

# shellcheck disable=SC1091
. /etc/os-release
echo "OS terdeteksi: ${PRETTY_NAME}"

case "${ID}" in
  ol|rhel|rocky|almalinux|centos)
    sudo dnf install -y dnf-plugins-core
    sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
    sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
    ;;
  ubuntu|debian)
    curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
    sudo sh /tmp/get-docker.sh
    ;;
  *)
    echo "OS '${ID}' belum didukung script ini. Install Docker manual: https://docs.docker.com/engine/install/"
    exit 1
    ;;
esac

sudo systemctl enable --now docker
sudo usermod -aG docker "${USER}"

echo
echo "Docker terpasang. Logout lalu login lagi supaya bisa jalanin docker tanpa sudo."
