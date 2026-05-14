#!/bin/bash

# ============================================================
#   Chromium Docker Installer - Erick Crypto
#   OS      : Ubuntu 20.04 / 22.04 / 24.04
#   Akses   : HTTP & HTTPS per instance
#   Auth    : Username & Password random per instance
#   Mode    : Multi Instance + Proxy Manager
#   GitHub  : github.com/erikz86/My-chromium
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

BASE_DIR="$HOME/chromium"
PROXY_FILE="$BASE_DIR/proxy.txt"
CRED_FILE="$BASE_DIR/credentials.txt"
LOG_DIR="$BASE_DIR/logs"
BACKUP_DIR="$BASE_DIR/backups"

log()    { echo -e "${GREEN}[✔]${NC} $1"; }
warn()   { echo -e "${YELLOW}[!]${NC} $1"; }
error()  { echo -e "${RED}[✘]${NC} $1"; }
info()   { echo -e "${CYAN}[i]${NC} $1"; }
bold()   { echo -e "${BOLD}$1${NC}"; }

# ─── Banner ─────────────────────────────────────────────────
show_banner() {
  clear
  echo -e "${CYAN}"
  echo "╔══════════════════════════════════════════════════════════╗"
  echo "║         Chromium Docker Installer - Erick Crypto         ║"
  echo "║            Multi Instance + Proxy Manager                ║"
  echo "╚══════════════════════════════════════════════════════════╝"
  echo -e "${NC}"
}

# ─── Menu Utama ─────────────────────────────────────────────
show_menu() {
  show_banner
  echo -e "${BOLD}  Pilih Menu:${NC}"
  echo ""
  echo -e "  ${GREEN}[1]${NC} Install Chromium"
  echo -e "  ${GREEN}[2]${NC} Tambah Instance Baru"
  echo -e "  ${GREEN}[3]${NC} Edit Proxy"
  echo -e "  ${GREEN}[4]${NC} Status Semua Instance"
  echo -e "  ${GREEN}[5]${NC} Start Semua Instance"
  echo -e "  ${GREEN}[6]${NC} Stop Semua Instance"
  echo -e "  ${GREEN}[7]${NC} Restart Semua Instance"
  echo -e "  ${GREEN}[8]${NC} Lihat Kredensial"
  echo -e "  ${GREEN}[9]${NC} Log Instance"
  echo -e "  ${GREEN}[10]${NC} Backup Config"
  echo -e "  ${GREEN}[11]${NC} Restore Config"
  echo -e "  ${GREEN}[12]${NC} Update Chromium"
  echo -e "  ${RED}[0]${NC} Uninstall Total"
  echo ""
  echo -ne "${CYAN}Masukkan pilihan: ${NC}"
  read MENU_CHOICE
  handle_menu $MENU_CHOICE
}

# ─── Handle Menu ────────────────────────────────────────────
handle_menu() {
  case $1 in
    1) do_install ;;
    2) add_instance ;;
    3) edit_proxy ;;
    4) show_status ;;
    5) start_all ;;
    6) stop_all ;;
    7) restart_all ;;
    8) show_credentials ;;
    9) show_logs ;;
    10) backup_config ;;
    11) restore_config ;;
    12) update_chromium ;;
    0) uninstall_total ;;
    *) warn "Pilihan tidak valid!"; sleep 1; show_menu ;;
  esac
}

# ─── Cek Root ───────────────────────────────────────────────
check_root() {
  if [ "$EUID" -ne 0 ]; then
    error "Jalankan sebagai root: sudo bash install_chromium.sh"
    exit 1
  fi
}

# ─── Install Dependencies ───────────────────────────────────
install_deps() {
  info "Update sistem & install dependencies..."
  apt-get update -y > /dev/null 2>&1
  apt-get install -y curl wget openssl ufw nano jq > /dev/null 2>&1
  log "Dependencies terinstall"
}

# ─── Tambah Swap ────────────────────────────────────────────
setup_swap() {
  SWAP=$(swapon --show | wc -l)
  if [ "$SWAP" -eq 0 ]; then
    info "Menambahkan Swap 2GB..."
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile > /dev/null
    swapon /swapfile
    grep -q '/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
    log "Swap 2GB aktif"
  else
    log "Swap sudah aktif, skip"
  fi
}

# ─── Install Docker ─────────────────────────────────────────
install_docker() {
  if ! command -v docker &>/dev/null; then
    info "Menginstall Docker..."
    for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
      apt-get remove -y $pkg > /dev/null 2>&1 || true
    done
    apt-get install -y apt-transport-https ca-certificates curl gnupg lsb-release > /dev/null 2>&1
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
      gpg --dearmor -o /etc/apt/keyrings/docker.gpg > /dev/null 2>&1
    chmod a+r /etc/apt/keyrings/docker.gpg
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
      https://download.docker.com/linux/ubuntu \
      $(lsb_release -cs) stable" | \
      tee /etc/apt/sources.list.d/docker.list > /dev/null
    apt-get update -y > /dev/null 2>&1
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin > /dev/null 2>&1
    systemctl start docker
    systemctl enable docker > /dev/null 2>&1
    log "Docker terinstall"
  else
    log "Docker sudah ada, skip"
  fi
}

# ─── Install Docker Compose ─────────────────────────────────
install_compose() {
  if ! command -v docker-compose &>/dev/null; then
    if docker compose version &>/dev/null 2>&1; then
      ln -sf /usr/libexec/docker/cli-plugins/docker-compose /usr/local/bin/docker-compose 2>/dev/null || true
      log "Docker Compose plugin, dibuat symlink"
    else
      info "Menginstall Docker Compose..."
      curl -fsSL "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
        -o /usr/local/bin/docker-compose
      chmod +x /usr/local/bin/docker-compose
      log "Docker Compose terinstall"
    fi
  else
    log "Docker Compose sudah ada, skip"
  fi
}

# ─── Buat Folder Struktur ───────────────────────────────────
setup_dirs() {
  mkdir -p "$BASE_DIR" "$LOG_DIR" "$BACKUP_DIR"
}

# ─── Buat proxy.txt template ────────────────────────────────
create_proxy_template() {
  local num=$1
  if [ ! -f "$PROXY_FILE" ]; then
    echo "# ============================================================" > $PROXY_FILE
    echo "# Format proxy per instance:" >> $PROXY_FILE
    echo "# http://user:pass@ip:port" >> $PROXY_FILE
    echo "# Kosong = instance jalan pakai IP VPS (single instance only)" >> $PROXY_FILE
    echo "# Multi instance: jika proxy habis, instance STOP (anti-farming)" >> $PROXY_FILE
    echo "# ============================================================" >> $PROXY_FILE
    echo "" >> $PROXY_FILE
    for i in $(seq 1 $num); do
      echo "# Instance $i" >> $PROXY_FILE
      echo "# http://user:pass@ip:port" >> $PROXY_FILE
      echo "" >> $PROXY_FILE
    done
    log "proxy.txt template dibuat di: $PROXY_FILE"
  fi
}

# ─── Ambil proxy list untuk instance tertentu ───────────────
get_proxies_for_instance() {
  local instance_num=$1
  local proxies=()
  local in_section=false

  while IFS= read -r line; do
    # Skip baris komentar umum
    [[ "$line" =~ ^#\ ==== ]] && continue
    [[ "$line" =~ ^#\ Format ]] && continue
    [[ "$line" =~ ^#\ Kosong ]] && continue
    [[ "$line" =~ ^#\ Multi ]] && continue

    # Deteksi header instance
    if [[ "$line" == "# Instance $instance_num" ]]; then
      in_section=true
      continue
    fi

    # Jika ketemu instance berikutnya, stop
    if [[ "$line" =~ ^#\ Instance\ [0-9]+ ]] && [ "$in_section" = true ]; then
      break
    fi

    # Ambil proxy yang valid dalam section ini
    if [ "$in_section" = true ]; then
      # Skip baris komentar proxy template
      [[ "$line" =~ ^#\ http ]] && continue
      # Ambil baris yang berisi proxy valid
      if [[ "$line" =~ ^http ]]; then
        proxies+=("$line")
      fi
    fi
  done < "$PROXY_FILE"

  echo "${proxies[@]}"
}

# ─── Buat proxy watcher script per instance ─────────────────
create_proxy_watcher() {
  local instance_num=$1
  local is_multi=$2
  local container_name="chromium_${instance_num}"
  local watcher_script="$BASE_DIR/proxy_watcher_${instance_num}.sh"

  cat > $watcher_script <<WATCHER
#!/bin/bash
# Proxy Watcher untuk Instance ${instance_num}
INSTANCE=${instance_num}
IS_MULTI=${is_multi}
CONTAINER="${container_name}"
PROXY_FILE="${PROXY_FILE}"
LOG_FILE="${LOG_DIR}/instance_${instance_num}.log"
BASE_DIR="${BASE_DIR}"

log_msg() {
  echo "\$(date '+%Y-%m-%d %H:%M:%S') [\$1] \$2" >> "\$LOG_FILE"
  echo -e "\$2"
}

get_proxies() {
  local proxies=()
  local in_section=false
  while IFS= read -r line; do
    [[ "\$line" =~ ^#\ ==== ]] && continue
    [[ "\$line" =~ ^#\ Format ]] && continue
    [[ "\$line" =~ ^#\ Kosong ]] && continue
    [[ "\$line" =~ ^#\ Multi ]] && continue
    if [[ "\$line" == "# Instance \$INSTANCE" ]]; then
      in_section=true; continue
    fi
    if [[ "\$line" =~ ^#\ Instance\ [0-9]+ ]] && [ "\$in_section" = true ]; then
      break
    fi
    if [ "\$in_section" = true ]; then
      [[ "\$line" =~ ^#\ http ]] && continue
      [[ "\$line" =~ ^http ]] && proxies+=("\$line")
    fi
  done < "\$PROXY_FILE"
  echo "\${proxies[@]}"
}

check_proxy() {
  local proxy=\$1
  curl -s --max-time 10 --proxy "\$proxy" https://ifconfig.me > /dev/null 2>&1
  return \$?
}

apply_proxy() {
  local proxy=\$1
  local compose_file="\$BASE_DIR/docker-compose_\${INSTANCE}.yaml"
  if [ -z "\$proxy" ]; then
    sed -i '/HTTPS_PROXY/d; /HTTP_PROXY/d; /NO_PROXY/d' "\$compose_file"
  else
    sed -i '/HTTPS_PROXY/d; /HTTP_PROXY/d; /NO_PROXY/d' "\$compose_file"
    sed -i "/- TZ=/a\\      - HTTP_PROXY=\$proxy\n      - HTTPS_PROXY=\$proxy\n      - NO_PROXY=localhost,127.0.0.1" "\$compose_file"
  fi
  docker-compose -f "\$compose_file" up -d --force-recreate > /dev/null 2>&1
}

# Main watcher loop
log_msg "INFO" "Proxy watcher Instance \$INSTANCE dimulai"

while true; do
  # Cek apakah container running
  if ! docker ps --format '{{.Names}}' | grep -q "^\${CONTAINER}\$"; then
    log_msg "WARN" "Container \$CONTAINER tidak running, skip check"
    sleep 30
    continue
  fi

  # Ambil daftar proxy
  PROXIES=(\$(get_proxies))
  PROXY_COUNT=\${#PROXIES[@]}

  # Jika tidak ada proxy
  if [ \$PROXY_COUNT -eq 0 ]; then
    if [ "\$IS_MULTI" = "true" ]; then
      log_msg "WARN" "Instance \$INSTANCE: Tidak ada proxy terkonfigurasi (multi-instance mode)"
    fi
    sleep 60
    continue
  fi

  # Cek proxy aktif saat ini
  CURRENT_PROXY_IDX_FILE="/tmp/proxy_idx_\${INSTANCE}"
  [ ! -f "\$CURRENT_PROXY_IDX_FILE" ] && echo "0" > "\$CURRENT_PROXY_IDX_FILE"
  CURRENT_IDX=\$(cat "\$CURRENT_PROXY_IDX_FILE")

  CURRENT_PROXY=\${PROXIES[\$CURRENT_IDX]}

  # Test proxy aktif
  if check_proxy "\$CURRENT_PROXY"; then
    log_msg "OK" "Instance \$INSTANCE: Proxy aktif [\$CURRENT_IDX] OK"
    sleep 60
    continue
  fi

  # Proxy mati, coba yang berikutnya
  log_msg "WARN" "Instance \$INSTANCE: Proxy [\$CURRENT_IDX] mati, mencoba berikutnya..."

  FOUND=false
  for i in \$(seq 0 \$((PROXY_COUNT - 1))); do
    if [ \$i -eq \$CURRENT_IDX ]; then continue; fi
    if check_proxy "\${PROXIES[\$i]}"; then
      log_msg "OK" "Instance \$INSTANCE: Pindah ke proxy [\$i] \${PROXIES[\$i]}"
      echo "\$i" > "\$CURRENT_PROXY_IDX_FILE"
      apply_proxy "\${PROXIES[\$i]}"
      FOUND=true
      break
    fi
  done

  if [ "\$FOUND" = "false" ]; then
    if [ "\$IS_MULTI" = "true" ]; then
      log_msg "ERROR" "Instance \$INSTANCE: Semua proxy mati! STOPPING container (anti-farming protection)"
      log_msg "ERROR" "Instance \$INSTANCE: Tambahkan proxy baru lalu jalankan: docker start \$CONTAINER"
      docker stop "\$CONTAINER" > /dev/null 2>&1
    else
      log_msg "WARN" "Instance \$INSTANCE: Semua proxy mati! Fallback ke IP VPS"
      apply_proxy ""
    fi
  fi

  sleep 60
done
WATCHER

  chmod +x $watcher_script
}

# ─── Buat docker-compose per instance ───────────────────────
create_instance_compose() {
  local instance_num=$1
  local username=$2
  local password=$3
  local http_port=$((3000 + (instance_num - 1) * 10))
  local https_port=$((3001 + (instance_num - 1) * 10))
  local compose_file="$BASE_DIR/docker-compose_${instance_num}.yaml"

  TIMEZONE=$(timedatectl | grep "Time zone" | awk '{print $3}')
  [ -z "$TIMEZONE" ] && TIMEZONE="Asia/Jakarta"

  cat > $compose_file <<EOF
---
services:
  chromium_${instance_num}:
    image: lscr.io/linuxserver/chromium:latest
    container_name: chromium_${instance_num}
    security_opt:
      - seccomp:unconfined
    environment:
      - CUSTOM_USER=${username}
      - PASSWORD=${password}
      - PUID=1000
      - PGID=1000
      - TZ=${TIMEZONE}
      - LANG=en_US.UTF-8
      - CHROME_CLI=--disable-dev-shm-usage --disable-gpu-sandbox --no-sandbox --disable-background-networking --disable-default-apps --memory-pressure-off --disable-hang-monitor --disable-prompt-on-repost --disable-sync --disable-translate --metrics-recording-only --safebrowsing-disable-auto-update https://google.com/
      - DISPLAY_WIDTH=1024
      - DISPLAY_HEIGHT=600
      - SELKIES_ENCODER=jpeg
      - SELKIES_VIDEO_BITRATE=2
      - SELKIES_FRAMERATE=24
      - SELKIES_JPEG_QUALITY=60
    volumes:
      - ${BASE_DIR}/config/instance_${instance_num}:/config
    ports:
      - ${http_port}:3000
      - ${https_port}:3001
    shm_size: "512mb"
    mem_limit: 800m
    memswap_limit: 1800m
    restart: unless-stopped
EOF

  log "docker-compose instance ${instance_num} dibuat (port HTTP:${http_port} HTTPS:${https_port})"
}

# ─── Setup Systemd Watcher Service ──────────────────────────
create_watcher_service() {
  local instance_num=$1
  local service_name="chromium-watcher-${instance_num}"
  local watcher_script="$BASE_DIR/proxy_watcher_${instance_num}.sh"

  cat > /etc/systemd/system/${service_name}.service <<EOF
[Unit]
Description=Chromium Proxy Watcher Instance ${instance_num}
After=docker.service
Requires=docker.service

[Service]
Type=simple
ExecStart=/bin/bash ${watcher_script}
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload > /dev/null 2>&1
  systemctl enable ${service_name} > /dev/null 2>&1
  systemctl start ${service_name} > /dev/null 2>&1
  log "Proxy watcher service instance ${instance_num} aktif"
}

# ─── Simpan Kredensial ──────────────────────────────────────
save_credentials() {
  local instance_num=$1
  local username=$2
  local password=$3
  local http_port=$((3000 + (instance_num - 1) * 10))
  local https_port=$((3001 + (instance_num - 1) * 10))
  local ipvps=$(curl -s ifconfig.me 2>/dev/null || echo "IP_VPS")

  # Buat file jika belum ada
  if [ ! -f "$CRED_FILE" ]; then
    echo "============================================================" > $CRED_FILE
    echo "  CHROMIUM DOCKER - KREDENSIAL SEMUA INSTANCE" >> $CRED_FILE
    echo "  Erick Crypto" >> $CRED_FILE
    echo "============================================================" >> $CRED_FILE
    echo "" >> $CRED_FILE
  fi

  cat >> $CRED_FILE <<EOF
------------------------------------------------------------
  Instance ${instance_num}
------------------------------------------------------------
  HTTP      : http://${ipvps}:${http_port}
  HTTPS     : https://${ipvps}:${https_port}
  Username  : ${username}
  Password  : ${password}
  Install   : $(date '+%Y-%m-%d %H:%M:%S')

EOF

  chmod 600 $CRED_FILE
}

# ─── Install Utama ──────────────────────────────────────────
do_install() {
  show_banner

  # Cek apakah sudah terinstall
  if [ -f "$CRED_FILE" ]; then
    warn "Chromium sudah terinstall sebelumnya!"
    echo -ne "${YELLOW}Lanjutkan install ulang? (y/n): ${NC}"
    read CONFIRM
    [ "$CONFIRM" != "y" ] && show_menu && return
    stop_all_silent
    rm -f "$CRED_FILE"
  fi

  # Tanya jumlah instance
  echo ""
  bold "  Berapa instance yang ingin diinstall?"
  echo -e "  ${CYAN}(Rekomendasi: 1 instance = ~800MB RAM)${NC}"
  echo ""
  echo -ne "  Masukkan jumlah instance [1-10]: "
  read INSTANCE_COUNT

  # Validasi input
  if ! [[ "$INSTANCE_COUNT" =~ ^[1-9][0-9]?$ ]] || [ "$INSTANCE_COUNT" -gt 10 ]; then
    error "Input tidak valid! Masukkan angka 1-10"
    sleep 2
    do_install
    return
  fi

  IS_MULTI="false"
  [ "$INSTANCE_COUNT" -gt 1 ] && IS_MULTI="true"

  echo ""
  info "Akan install ${INSTANCE_COUNT} instance Chromium"

  # Tanya proxy
  echo ""
  bold "  Konfigurasi Proxy:"
  if [ "$IS_MULTI" = "true" ]; then
    echo -e "  ${YELLOW}[!] Multi instance: jika semua proxy mati, instance STOP${NC}"
    echo -e "  ${YELLOW}[!] Instance TIDAK akan fallback ke IP VPS (anti-farming)${NC}"
  else
    echo -e "  ${CYAN}[i] Single instance: jika proxy mati, fallback ke IP VPS${NC}"
  fi
  echo ""
  echo -e "  Proxy bisa diisi sekarang atau nanti via:"
  echo -e "  ${GREEN}nano ${PROXY_FILE}${NC}"
  echo ""

  # Setup sistem
  install_deps
  setup_swap
  install_docker
  install_compose
  setup_dirs

  # Buat proxy template
  create_proxy_template $INSTANCE_COUNT

  # Pull image sekali
  info "Pull image Chromium (mungkin butuh beberapa menit)..."
  docker pull lscr.io/linuxserver/chromium:latest
  log "Image berhasil di-pull"

  # Setup tiap instance
  for i in $(seq 1 $INSTANCE_COUNT); do
    echo ""
    info "Setup instance ${i}/${INSTANCE_COUNT}..."

    USERNAME=$(openssl rand -hex 4)
    PASSWORD=$(openssl rand -hex 12)
    HTTP_PORT=$((3000 + (i - 1) * 10))
    HTTPS_PORT=$((3001 + (i - 1) * 10))

    mkdir -p "$BASE_DIR/config/instance_${i}"
    create_instance_compose $i $USERNAME $PASSWORD
    create_proxy_watcher $i $IS_MULTI
    create_watcher_service $i

    # Buka firewall
    ufw allow ${HTTP_PORT}/tcp > /dev/null 2>&1 || true
    ufw allow ${HTTPS_PORT}/tcp > /dev/null 2>&1 || true

    # Jalankan instance
    docker-compose -f "$BASE_DIR/docker-compose_${i}.yaml" up -d
    save_credentials $i $USERNAME $PASSWORD

    log "Instance ${i} berhasil dijalankan (HTTP:${HTTP_PORT} | HTTPS:${HTTPS_PORT})"
  done

  # Bersihkan
  docker system prune -f > /dev/null 2>&1

  # Tampilkan hasil
  echo ""
  echo -e "${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
  echo -e "${GREEN}║         INSTALASI SELESAI!                               ║${NC}"
  echo -e "${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
  echo ""
  show_credentials
  echo ""
  warn "Tunggu 30-60 detik setelah buka browser sebelum tampilan muncul!"
  warn "Untuk HTTPS: klik 'Advanced' → 'Proceed anyway'"
  echo ""
  info "Edit proxy: nano ${PROXY_FILE}"
  echo ""
}

# ─── Tambah Instance Baru ───────────────────────────────────
add_instance() {
  show_banner

  if [ ! -f "$CRED_FILE" ]; then
    error "Chromium belum terinstall! Pilih menu Install terlebih dahulu."
    sleep 2; show_menu; return
  fi

  # Hitung instance yang sudah ada
  EXISTING=$(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | wc -l)
  NEW_NUM=$((EXISTING + 1))

  echo ""
  info "Instance yang sudah ada: ${EXISTING}"
  echo -ne "${CYAN}Tambah berapa instance baru? [1-5]: ${NC}"
  read ADD_COUNT

  if ! [[ "$ADD_COUNT" =~ ^[1-5]$ ]]; then
    error "Input tidak valid!"; sleep 2; show_menu; return
  fi

  IS_MULTI="false"
  TOTAL=$((EXISTING + ADD_COUNT))
  [ "$TOTAL" -gt 1 ] && IS_MULTI="true"

  for i in $(seq $NEW_NUM $((NEW_NUM + ADD_COUNT - 1))); do
    USERNAME=$(openssl rand -hex 4)
    PASSWORD=$(openssl rand -hex 12)
    HTTP_PORT=$((3000 + (i - 1) * 10))
    HTTPS_PORT=$((3001 + (i - 1) * 10))

    mkdir -p "$BASE_DIR/config/instance_${i}"

    # Tambah section proxy baru
    echo "" >> $PROXY_FILE
    echo "# Instance $i" >> $PROXY_FILE
    echo "# http://user:pass@ip:port" >> $PROXY_FILE

    create_instance_compose $i $USERNAME $PASSWORD
    create_proxy_watcher $i $IS_MULTI
    create_watcher_service $i

    ufw allow ${HTTP_PORT}/tcp > /dev/null 2>&1 || true
    ufw allow ${HTTPS_PORT}/tcp > /dev/null 2>&1 || true

    docker-compose -f "$BASE_DIR/docker-compose_${i}.yaml" up -d
    save_credentials $i $USERNAME $PASSWORD

    log "Instance ${i} berhasil ditambahkan (HTTP:${HTTP_PORT} | HTTPS:${HTTPS_PORT})"
  done

  echo ""
  log "Selesai! Total instance sekarang: $((EXISTING + ADD_COUNT))"
  info "Edit proxy baru: nano ${PROXY_FILE}"
  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Edit Proxy ─────────────────────────────────────────────
edit_proxy() {
  show_banner
  echo ""
  info "Membuka proxy.txt dengan nano..."
  echo ""
  echo -e "  Format proxy:"
  echo -e "  ${GREEN}# Instance 1${NC}"
  echo -e "  ${GREEN}http://user:pass@ip:port${NC}"
  echo -e "  ${GREEN}http://user:pass@ip:port${NC}"
  echo ""
  echo -e "  ${GREEN}# Instance 2${NC}"
  echo -e "  ${GREEN}http://user:pass@ip:port${NC}"
  echo ""
  read -p "Tekan Enter untuk buka nano..."
  nano "$PROXY_FILE"

  echo ""
  echo -ne "${CYAN}Restart semua instance agar proxy baru aktif? (y/n): ${NC}"
  read RESTART_CONFIRM
  if [ "$RESTART_CONFIRM" = "y" ]; then
    restart_all
  else
    show_menu
  fi
}

# ─── Status Semua Instance ──────────────────────────────────
show_status() {
  show_banner
  echo ""
  bold "  Status Instance:"
  echo ""
  printf "  %-6s %-12s %-10s %-10s %-15s\n" "No" "Container" "Status" "HTTP" "HTTPS"
  echo "  ──────────────────────────────────────────────────────"

  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    NUM=$(echo $compose_file | grep -oP '\d+(?=\.yaml)')
    CONTAINER="chromium_${NUM}"
    HTTP_PORT=$((3000 + (NUM - 1) * 10))
    HTTPS_PORT=$((3001 + (NUM - 1) * 10))

    if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER}$"; then
      STATUS="${GREEN}✅ UP${NC}"
    else
      STATUS="${RED}❌ DOWN${NC}"
    fi

    printf "  %-6s %-12s " "$NUM" "$CONTAINER"
    echo -e "$STATUS $(printf '%-10s %-10s' $HTTP_PORT $HTTPS_PORT)"
  done

  echo ""
  bold "  Resource Usage:"
  echo ""
  docker stats --no-stream --format "  {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}" \
    $(docker ps --format '{{.Names}}' | grep chromium) 2>/dev/null || echo "  Tidak ada container running"

  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Start Semua ────────────────────────────────────────────
start_all() {
  show_banner
  echo ""
  info "Menjalankan semua instance..."
  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    NUM=$(echo $compose_file | grep -oP '\d+(?=\.yaml)')
    docker-compose -f "$compose_file" up -d > /dev/null 2>&1
    log "Instance ${NUM} started"
  done
  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Stop Semua ─────────────────────────────────────────────
stop_all() {
  show_banner
  echo ""
  warn "Menghentikan semua instance..."
  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    NUM=$(echo $compose_file | grep -oP '\d+(?=\.yaml)')
    docker-compose -f "$compose_file" down > /dev/null 2>&1
    log "Instance ${NUM} stopped"
  done
  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Stop Semua (silent, untuk proses internal) ─────────────
stop_all_silent() {
  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    docker-compose -f "$compose_file" down > /dev/null 2>&1 || true
  done
}

# ─── Restart Semua ──────────────────────────────────────────
restart_all() {
  show_banner
  echo ""
  info "Merestart semua instance..."
  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    NUM=$(echo $compose_file | grep -oP '\d+(?=\.yaml)')
    docker-compose -f "$compose_file" restart > /dev/null 2>&1
    log "Instance ${NUM} restarted"
  done
  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Lihat Kredensial ───────────────────────────────────────
show_credentials() {
  if [ ! -f "$CRED_FILE" ]; then
    warn "Belum ada instance yang terinstall"
    return
  fi
  cat "$CRED_FILE"
  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu 2>/dev/null || true
}

# ─── Log Instance ───────────────────────────────────────────
show_logs() {
  show_banner
  echo ""
  INSTANCE_LIST=$(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | \
    grep -oP '\d+(?=\.yaml)' | sort -V | tr '\n' ' ')

  if [ -z "$INSTANCE_LIST" ]; then
    warn "Tidak ada instance yang terinstall"
    sleep 2; show_menu; return
  fi

  echo -ne "${CYAN}Pilih instance [${INSTANCE_LIST}]: ${NC}"
  read LOG_INSTANCE

  echo ""
  echo -e "${BOLD}[1]${NC} Log Docker (real-time)"
  echo -e "${BOLD}[2]${NC} Log Proxy Watcher"
  echo ""
  echo -ne "${CYAN}Pilih: ${NC}"
  read LOG_TYPE

  case $LOG_TYPE in
    1)
      info "Log Docker instance ${LOG_INSTANCE} (Ctrl+C untuk keluar)..."
      docker logs -f "chromium_${LOG_INSTANCE}" 2>/dev/null || warn "Container tidak ditemukan"
      ;;
    2)
      LOG_FILE="$LOG_DIR/instance_${LOG_INSTANCE}.log"
      if [ -f "$LOG_FILE" ]; then
        info "Log Proxy Watcher instance ${LOG_INSTANCE} (Ctrl+C untuk keluar)..."
        tail -f "$LOG_FILE"
      else
        warn "Log file belum ada untuk instance ${LOG_INSTANCE}"
      fi
      ;;
    *)
      warn "Pilihan tidak valid"
      ;;
  esac

  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Backup Config ──────────────────────────────────────────
backup_config() {
  show_banner
  echo ""
  BACKUP_NAME="chromium_backup_$(date '+%Y%m%d_%H%M%S').tar.gz"
  BACKUP_PATH="$BACKUP_DIR/$BACKUP_NAME"

  info "Membuat backup..."
  tar -czf "$BACKUP_PATH" \
    -C "$BASE_DIR" \
    $(ls $BASE_DIR | grep -v "config\|backups\|logs") \
    2>/dev/null

  if [ -f "$BACKUP_PATH" ]; then
    SIZE=$(du -sh "$BACKUP_PATH" | cut -f1)
    log "Backup berhasil: $BACKUP_PATH ($SIZE)"
  else
    error "Backup gagal!"
  fi

  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Restore Config ─────────────────────────────────────────
restore_config() {
  show_banner
  echo ""
  info "Daftar backup tersedia:"
  echo ""

  BACKUPS=($(ls $BACKUP_DIR/*.tar.gz 2>/dev/null))
  if [ ${#BACKUPS[@]} -eq 0 ]; then
    warn "Tidak ada backup ditemukan"
    sleep 2; show_menu; return
  fi

  for i in "${!BACKUPS[@]}"; do
    SIZE=$(du -sh "${BACKUPS[$i]}" | cut -f1)
    echo -e "  ${GREEN}[$((i+1))]${NC} $(basename ${BACKUPS[$i]}) ($SIZE)"
  done

  echo ""
  echo -ne "${CYAN}Pilih backup [1-${#BACKUPS[@]}]: ${NC}"
  read BACKUP_CHOICE

  SELECTED=$((BACKUP_CHOICE - 1))
  if [ -z "${BACKUPS[$SELECTED]}" ]; then
    error "Pilihan tidak valid!"; sleep 2; show_menu; return
  fi

  warn "Restore akan menimpa config yang ada!"
  echo -ne "${YELLOW}Lanjutkan? (y/n): ${NC}"
  read CONFIRM
  [ "$CONFIRM" != "y" ] && show_menu && return

  stop_all_silent
  tar -xzf "${BACKUPS[$SELECTED]}" -C "$BASE_DIR" 2>/dev/null
  log "Restore berhasil dari: $(basename ${BACKUPS[$SELECTED]})"

  echo -ne "${CYAN}Start semua instance sekarang? (y/n): ${NC}"
  read START_NOW
  [ "$START_NOW" = "y" ] && start_all || show_menu
}

# ─── Update Chromium ────────────────────────────────────────
update_chromium() {
  show_banner
  echo ""
  info "Update Chromium ke versi terbaru..."
  stop_all_silent
  docker pull lscr.io/linuxserver/chromium:latest
  log "Image updated"

  info "Menjalankan ulang semua instance..."
  for compose_file in $(ls $BASE_DIR/docker-compose_*.yaml 2>/dev/null | sort -V); do
    NUM=$(echo $compose_file | grep -oP '\d+(?=\.yaml)')
    docker-compose -f "$compose_file" up -d > /dev/null 2>&1
    log "Instance ${NUM} running dengan image terbaru"
  done

  docker system prune -f > /dev/null 2>&1
  log "Update selesai!"

  echo ""
  read -p "Tekan Enter untuk kembali ke menu..."
  show_menu
}

# ─── Uninstall Total ────────────────────────────────────────
uninstall_total() {
  show_banner
  echo ""
  warn "PERINGATAN: Semua instance, data, dan kredensial akan dihapus permanen!"
  echo -ne "${RED}Ketik 'HAPUS' untuk konfirmasi: ${NC}"
  read CONFIRM

  if [ "$CONFIRM" != "HAPUS" ]; then
    info "Uninstall dibatalkan"
    sleep 2; show_menu; return
  fi

  info "Menghentikan semua instance..."
  stop_all_silent

  info "Menghapus semua container..."
  docker rm -f $(docker ps -aq --filter "name=chromium") > /dev/null 2>&1 || true

  info "Menghapus image..."
  docker rmi lscr.io/linuxserver/chromium:latest > /dev/null 2>&1 || true

  info "Menghapus watcher services..."
  for service in $(systemctl list-units --type=service | grep chromium-watcher | awk '{print $1}'); do
    systemctl stop $service > /dev/null 2>&1 || true
    systemctl disable $service > /dev/null 2>&1 || true
    rm -f "/etc/systemd/system/$service"
  done
  systemctl daemon-reload > /dev/null 2>&1

  info "Menghapus semua file..."
  rm -rf "$BASE_DIR"

  docker system prune -af --volumes > /dev/null 2>&1

  echo ""
  log "Uninstall selesai. Semua data telah dihapus permanen."
  echo ""
}

# ─── Main Entry Point ───────────────────────────────────────
check_root

# Jika sudah terinstall, langsung tampilkan menu
# Jika belum, langsung ke install
if [ -f "$CRED_FILE" ]; then
  show_menu
else
  show_banner
  do_install
fi
