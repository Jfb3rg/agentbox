#!/usr/bin/env bash
# ==============================================================================
# agentbox – installation i VM:en (Debian 13 "trixie", utan skrivbord)
#
# Kör som root i VM:en (kort nog att skriva för hand):
#   apt install -y git
#   git clone https://github.com/Jfb3rg/agentbox
#   bash agentbox/vm/install.sh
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
# Körs skriptet från en git-klon används filerna i klonen (och rätt image-tagg
# för grenen). Annars hämtas de från GitHub.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
IMAGE_TAG="latest"
mkdir -p "$INSTALL_DIR/data/root"
if [ -f "$REPO_DIR/docker-compose.yml" ] && [ -f "$REPO_DIR/.env.example" ]; then
  log "Kopierar docker-compose.yml och .env.example från ${REPO_DIR}"
  cp "$REPO_DIR/docker-compose.yml" "$REPO_DIR/.env.example" "$INSTALL_DIR/"
  BRANCH="$(git -C "$REPO_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo main)"
  if [ "$BRANCH" != "main" ] && [ "$BRANCH" != "HEAD" ]; then
    IMAGE_TAG="$(echo "$BRANCH" | sed 's#[^A-Za-z0-9._-]#-#g')"
    log "Testgren '${BRANCH}' -> använder image-taggen :${IMAGE_TAG}"
  fi
else
  log "Hämtar docker-compose.yml och .env.example från GitHub"
  curl -fsSL "$REPO_RAW/docker-compose.yml" -o "$INSTALL_DIR/docker-compose.yml"
  curl -fsSL "$REPO_RAW/.env.example"       -o "$INSTALL_DIR/.env.example"
fi
cd "$INSTALL_DIR"

set_env() {  # set_env NYCKEL värde  (ersätter raden i .env)
  local key="$1" val="${2//\$/\$\$}"   # $ -> $$ så att docker compose inte tolkar det
  grep -v "^${key}=" .env > .env.tmp || true
  printf '%s=%s\n' "$key" "$val" >> .env.tmp
  cat .env.tmp > .env && rm -f .env.tmp
}

if [ ! -f .env ]; then
  cp .env.example .env
  chmod 600 .env
  set_env AGENTBOX_IMAGE "ghcr.io/jfb3rg/agentbox:${IMAGE_TAG}"
  set_env PROJECTS_DIR "$PROJECTS_MNT"
  set_env AGENTBOX_DATA "$INSTALL_DIR/data"
  if [ -t 0 ]; then
    echo
    log "Några frågor (tryck Enter för att hoppa över):"
    pw=""
    while [ -z "$pw" ]; do
      read -r -s -p "  Lösenord för code-server: " pw; echo
    done
    set_env CODE_SERVER_PASSWORD "$pw"
    read -r -p "  Ditt namn för git-commits: " gn; [ -n "$gn" ] && set_env GIT_USER_NAME "$gn"
    read -r -p "  Din e-post för git-commits: " ge; [ -n "$ge" ] && set_env GIT_USER_EMAIL "$ge"
  fi
  log "Skapade ${INSTALL_DIR}/.env (ändra senare med: nano ${INSTALL_DIR}/.env)"
else
  log ".env finns redan – rör den inte."
fi

IP="$(hostname -I | awk '{print $1}')"
start=n
if [ -t 0 ]; then
  read -r -p "Starta agentbox nu? [J/n] " ans
  case "${ans:-j}" in [jJyY]*) start=j ;; esac
fi
if [ "$start" = j ]; then
  log "Hämtar image och startar (första gången tar det några minuter)..."
  docker compose pull
  docker compose up -d
  log "Startad. Följ loggen med: docker logs -f agentbox"
else
  log "Starta senare med: cd ${INSTALL_DIR} && docker compose up -d"
fi

cat <<NEXT

Klart. Öppna i webbläsaren:
  CloudCLI:     http://${IP}:3001   (välj lösenord vid första besöket)
  code-server:  http://${IP}:8080

Logga sedan in agenterna i CloudCLI:s Shell-flik (se docs/inloggning.md).
NEXT
