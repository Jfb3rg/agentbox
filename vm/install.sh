#!/usr/bin/env bash
# ==============================================================================
# agentbox – installation i VM:en (Debian 13 "trixie", utan skrivbord)
#
# Kör som root i VM:en:
#   curl -fsSL https://raw.githubusercontent.com/Jfb3rg/agentbox/main/vm/install.sh -o install.sh
#   less install.sh        # läs igenom först
#   bash install.sh
#
# Gör följande (går att köra om flera gånger):
#   1. Installerar qemu-guest-agent, Docker Engine + Compose-plugin.
#   2. Monterar Unraid-sharen (virtiofs-taggen, standard "projects") på /mnt/projects.
#   3. Lägger docker-compose.yml och .env i /opt/agentbox.
# Startar INTE agentbox – det gör du själv när .env är ifylld.
# ==============================================================================
set -euo pipefail

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/Jfb3rg/agentbox/main}"
VIRTIOFS_TAG="${VIRTIOFS_TAG:-projects}"
PROJECTS_MNT="${PROJECTS_MNT:-/mnt/projects}"
INSTALL_DIR="${INSTALL_DIR:-/opt/agentbox}"

log()  { echo -e "\e[1;32m[agentbox]\e[0m $*"; }
warn() { echo -e "\e[1;33m[agentbox] VARNING:\e[0m $*"; }

[ "$(id -u)" -eq 0 ] || { echo "Kör som root."; exit 1; }
. /etc/os-release
if [ "${ID:-}" != "debian" ]; then
  warn "Skriptet är skrivet för Debian 13 – du kör ${PRETTY_NAME:-okänt}. Fortsätter ändå om 5 s (Ctrl+C för att avbryta)."
  sleep 5
fi

# --- 1. Paket ----------------------------------------------------------------
log "Installerar baspaket..."
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl gnupg git qemu-guest-agent
systemctl enable --now qemu-guest-agent || true

if ! command -v docker >/dev/null 2>&1; then
  log "Installerar Docker Engine från download.docker.com..."
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  cat > /etc/apt/sources.list.d/docker.sources <<SRC
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: ${VERSION_CODENAME}
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
SRC
  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker
else
  log "Docker finns redan: $(docker --version)"
fi

# Begränsa Docker-loggar så att disken inte fylls.
if [ ! -f /etc/docker/daemon.json ]; then
  cat > /etc/docker/daemon.json <<'JSON'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "20m", "max-file": "3" }
}
JSON
  systemctl restart docker
fi

# --- 2. virtiofs-montering av Unraid-sharen ------------------------------------
mkdir -p "$PROJECTS_MNT"
if ! grep -qE "^[^#]*[[:space:]]${PROJECTS_MNT}[[:space:]]" /etc/fstab; then
  log "Lägger till virtiofs-taggen '${VIRTIOFS_TAG}' -> ${PROJECTS_MNT} i /etc/fstab"
  echo "${VIRTIOFS_TAG} ${PROJECTS_MNT} virtiofs defaults,nofail 0 0" >> /etc/fstab
  systemctl daemon-reload
fi
if mountpoint -q "$PROJECTS_MNT"; then
  log "${PROJECTS_MNT} är redan monterad."
elif mount "$PROJECTS_MNT" 2>/dev/null; then
  log "Monterade ${PROJECTS_MNT}."
else
  warn "Kunde inte montera ${PROJECTS_MNT}. Kontrollera att VM:en har en Unraid Share i"
  warn "virtiofs-läge med mount tag '${VIRTIOFS_TAG}' (se docs/unraid-vm.md, steg 2)."
fi

# --- 3. agentbox-filer ---------------------------------------------------------
mkdir -p "$INSTALL_DIR/data/root"
cd "$INSTALL_DIR"
log "Hämtar docker-compose.yml och .env.example till ${INSTALL_DIR}"
curl -fsSL "$REPO_RAW/docker-compose.yml" -o docker-compose.yml
curl -fsSL "$REPO_RAW/.env.example"       -o .env.example
if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
  log "Skapade ${INSTALL_DIR}/.env – fyll i den innan start."
else
  log ".env finns redan – rör den inte."
fi

cat <<NEXT

$(log "Klart. Nästa steg:")
  1. nano ${INSTALL_DIR}/.env          (lösenord, git-namn, ev. tunnel-token)
  2. cd ${INSTALL_DIR} && docker compose pull && docker compose up -d
  3. Öppna http://$(hostname -I | awk '{print $1}'):3001 (CloudCLI) och :8080 (code-server)
  4. Logga in agenterna:  docker exec -it agentbox bash   (se docs/inloggning.md)
NEXT
