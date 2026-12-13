# server-monitoring

Monitoring **spec** dan **usage** satu VM pakai Grafana.

- **Spec:** jumlah CPU core, total RAM, swap, ukuran disk, uptime, versi kernel
- **Usage:** CPU %, RAM %, disk %, network in/out, disk I/O, load average

```
VM lo
┌─────────────────────────────────────────────────────┐
│ node_exporter 127.0.0.1:9100  (baca metrics OS)     │
│        ▲                                            │
│ Prometheus    127.0.0.1:9090  (nyimpen 30 hari)     │
│        ▲                                            │
│ Grafana       0.0.0.0:3000    (dashboard)  ◄── lo   │
└─────────────────────────────────────────────────────┘
```

Yang kebuka ke luar cuma Grafana. Datasource Prometheus dan dashboard **Node Exporter Full (ID 1860)** udah otomatis ke-setup, jadi nggak perlu klik-klik import lagi.

## Cara pasang di VM

```bash
# 1. Copy project ini ke VM
scp -r server-monitoring user@IP_VM:~/

# 2. Masuk ke VM
ssh user@IP_VM
cd ~/server-monitoring
chmod +x scripts/*.sh

# 3. Install Docker (sekali aja, terus logout-login lagi)
./scripts/install-docker.sh

# 4. Jalanin
./scripts/setup.sh

# 5. Buka port Grafana (disaranin batasi cuma IP lo)
./scripts/open-firewall.sh 3000 IP_PUBLIK_LO
```

Abis itu buka `http://IP_VM:3000`. User dan password-nya ada di file `.env` di VM (`cat ~/server-monitoring/.env`).

## CI/CD (GitHub Actions)

Workflow: [.github/workflows/ci-cd.yml](.github/workflows/ci-cd.yml)

| Job | Kapan jalan | Isinya |
|---|---|---|
| **lint** | tiap push & PR | shellcheck, `docker compose config`, `promtool check config`, validasi JSON dashboard |
| **smoke-test** | abis lint lolos | jalanin `setup.sh` beneran di runner, cek Grafana sehat, Prometheus nge-scrape node_exporter, datasource & dashboard ke-provision |
| **deploy** | push ke `main` / manual (Run workflow) | kirim file ke VM lewat SSH, tulis `.env` dari GitHub Secrets, jalanin `setup.sh`, health check, sync password admin Grafana |

File `.env` di VM selalu ditulis ulang dari GitHub Secrets tiap deploy. Jadi kalau mau ganti password Grafana, cukup update secret `GRAFANA_ADMIN_PASSWORD`, terus jalanin ulang workflow-nya.

### Secrets yang perlu diisi

**Settings → Secrets and variables → Actions → New repository secret**

| Secret | Wajib | Isi |
|---|---|---|
| `SSH_HOST` | ya | IP publik VM |
| `SSH_USER` | ya | user SSH, misal `ubuntu` / `opc` |
| `SSH_PRIVATE_KEY` | ya | isi private key (disaranin key khusus deploy, bukan key pribadi) |
| `SSH_PORT` | nggak | default `22` |
| `SSH_KNOWN_HOSTS` | nggak (disaranin) | hasil `ssh-keyscan IP_VM`. Kalau kosong, di-scan otomatis tiap deploy |
| `GRAFANA_ADMIN_PASSWORD` | ya | password login Grafana (nggak boleh mengandung `'`) |
| `GRAFANA_ADMIN_USER` | nggak | default `admin` |
| `GRAFANA_PORT` | nggak | default `3000` |
| `PROMETHEUS_RETENTION` | nggak | default `30d` |

`GRAFANA_ADMIN_USER`, `GRAFANA_PORT`, sama `PROMETHEUS_RETENTION` boleh juga diisi di tab **Variables**, soalnya bukan data rahasia.

Variable opsional lain: `DEPLOY_PATH`, folder tujuan relatif ke home user. Default-nya `server-monitoring`.

## Domain (HTTPS)

Grafana bisa dibuka di `https://monitoring.achmad-muzadi.xyz`. Port 80/443 di VM dipegang Caddy dari repo **wi-api**, jadi Grafana ikut numpang lewat Caddy itu:

```
browser ──HTTPS──> Caddy (wi-api, :443) ──> host.docker.internal:3000 ──> Grafana
```

- Caddyfile wi-api punya baris `import /etc/caddy/sites/*.caddy`, dan service caddy-nya punya `extra_hosts: host.docker.internal:host-gateway`
- Job deploy repo ini nge-render [caddy/monitoring.caddy.tmpl](caddy/monitoring.caddy.tmpl) ke `~/apps/wi-api/deploy/sites/monitoring.caddy`, terus jalanin `caddy validate` dan `caddy reload`. Kalau validate gagal, config lama dibalikin
- Sertifikat HTTPS diurus Caddy otomatis (Let's Encrypt)

| Variable (tab Variables) | Default | Keterangan |
|---|---|---|
| `MONITORING_DOMAIN` | kosong | domain Grafana. Kalau kosong, step domain di-skip |
| `CADDY_CONTAINER` | `wi-api-caddy-1` | nama container Caddy |
| `CADDY_SITES_DIR` | `apps/wi-api/deploy/sites` | folder `sites` Caddy, relatif ke home user |

Syarat:
1. A record `monitoring` di DNS ngarah ke IP publik VM
2. Port 80 & 443 kebuka di Security List OCI (udah, soalnya dipakai wi-api juga)
3. Port 3000 di iptables cukup dibuka buat subnet Docker aja, jangan publik:
   ```bash
   sudo iptables -I INPUT 1 -s 172.16.0.0/12 -p tcp --dport 3000 -m state --state NEW -j ACCEPT
   sudo netfilter-persistent save
   ```

Syarat di VM sebelum deploy pertama: Docker udah ke-install (`./scripts/install-docker.sh`) dan user SSH-nya udah masuk grup `docker`.

Job `deploy` pakai environment `production`. Kalau mau tiap deploy minta approval dulu, aktifin **Required reviewers** di Settings → Environments → production.

### Kalau VM di Oracle Cloud (OCI)

Port 3000 juga harus dibuka di console OCI:
**Networking → Virtual Cloud Networks → (VCN) → Subnet → Security List → Add Ingress Rules**

- Source CIDR: `IP_PUBLIK_LO/32` (jangan `0.0.0.0/0`)
- IP Protocol: TCP
- Destination Port: `3000`

## Perintah sehari-hari

| Mau ngapain | Perintah |
|---|---|
| Cek status | `docker compose ps` |
| Lihat log | `docker compose logs -f grafana` |
| Restart | `docker compose restart` |
| Stop | `docker compose down` |
| Update versi | ganti tag image di `docker-compose.yml`, terus `docker compose up -d` |
| Hapus semua data | `docker compose down -v` |

## Konfigurasi (`.env`)

| Variabel | Default | Keterangan |
|---|---|---|
| `GRAFANA_ADMIN_USER` | `admin` | user login Grafana |
| `GRAFANA_ADMIN_PASSWORD` | random | password login Grafana |
| `GRAFANA_PORT` | `3000` | port Grafana |
| `PROMETHEUS_RETENTION` | `30d` | lama data metrics disimpan |

> `GRAFANA_ADMIN_PASSWORD` cuma kepakai pas Grafana pertama kali jalan. Kalau mau ganti password setelahnya, ganti lewat UI Grafana atau pakai `docker compose exec grafana grafana cli admin reset-admin-password PASSWORD_BARU`.

## Troubleshooting

- **Grafana nggak bisa dibuka dari browser:** cek `docker compose ps`, firewall OS (`./scripts/open-firewall.sh`), dan Security List OCI.
- **Dashboard kosong / "No data":** cek Prometheus nge-scrape node_exporter dengan `curl -s 127.0.0.1:9090/api/v1/targets | grep health` (harus `"up"`).
- **Permission denied di log container (Oracle Linux + SELinux):** cek `getenforce`. Kalau `Enforcing`, jalanin `sudo chcon -Rt container_file_t ~/server-monitoring` lalu `docker compose up -d`.

## Struktur

```
docker-compose.yml                      node_exporter + Prometheus + Grafana
.env.example                            template konfigurasi
prometheus/prometheus.yml               target scrape
grafana/provisioning/datasources/       datasource Prometheus otomatis
grafana/provisioning/dashboards/        loader dashboard otomatis
grafana/dashboards/node-exporter-full.json   dashboard 1860
scripts/install-docker.sh               install Docker
scripts/setup.sh                        bikin .env + jalanin stack
scripts/open-firewall.sh                buka port Grafana
```
