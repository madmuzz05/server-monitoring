#!/usr/bin/env bash
# Buka port Grafana di firewall OS.
# Pemakaian:  ./scripts/open-firewall.sh [port] [ip_sumber]
#   ./scripts/open-firewall.sh                 -> buka 3000 untuk semua IP
#   ./scripts/open-firewall.sh 3000 1.2.3.4    -> buka 3000 cuma untuk IP 1.2.3.4 (disaranin)
#
# Kalau VM di Oracle Cloud (OCI), port juga WAJIB dibuka di Security List / NSG lewat console OCI.
set -euo pipefail

PORT="${1:-3000}"
SRC="${2:-}"

if systemctl is-active --quiet firewalld; then
  echo "firewalld aktif"
  if [[ -n "${SRC}" ]]; then
    sudo firewall-cmd --permanent --add-rich-rule="rule family=ipv4 source address=${SRC} port port=${PORT} protocol=tcp accept"
  else
    sudo firewall-cmd --permanent --add-port="${PORT}/tcp"
  fi
  sudo firewall-cmd --reload

elif command -v ufw >/dev/null 2>&1 && grep -q "Status: active" <<<"$(sudo ufw status)"; then
  echo "ufw aktif"
  if [[ -n "${SRC}" ]]; then
    sudo ufw allow from "${SRC}" to any port "${PORT}" proto tcp
  else
    sudo ufw allow "${PORT}/tcp"
  fi

elif command -v iptables >/dev/null 2>&1; then
  # Image Ubuntu di OCI punya rule REJECT bawaan di chain INPUT
  echo "Pakai iptables"
  if [[ -n "${SRC}" ]]; then
    sudo iptables -I INPUT 1 -p tcp -s "${SRC}" --dport "${PORT}" -m state --state NEW -j ACCEPT
  else
    sudo iptables -I INPUT 1 -p tcp --dport "${PORT}" -m state --state NEW -j ACCEPT
  fi
  if command -v netfilter-persistent >/dev/null 2>&1; then
    sudo netfilter-persistent save
  else
    echo "PERINGATAN: netfilter-persistent nggak ada, rule iptables bakal hilang setelah reboot."
  fi

else
  echo "Nggak ada firewall OS yang terdeteksi, skip."
fi

echo "Port ${PORT}/tcp udah dibuka${SRC:+ untuk ${SRC}}."
