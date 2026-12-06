#!/usr/bin/env bash
# agentbox – startskript. Kör som root (PID 1 är tini).
# Startar CloudCLI (port 3001) och code-server (port 8080). Om någon av dem
# dör avslutas containern så att Docker startar om den (restart: unless-stopped).
set -euo pipefail

log() { echo "[agentbox] $*"; }

# 1) Första start: kopiera standardfiler till /root utan att skriva över något.
if [ -d /etc/agentbox/skel ]; then
  cp -rn /etc/agentbox/skel/. /root/ 2>/dev/null || true
fi
mkdir -p /root/.cloudcli /root/.config/code-server /root/.local/share/code-server /workspace

# 2) Git-identitet (bara om den inte redan finns och värden är satta).
if [ -n "${GIT_USER_NAME:-}" ] && ! git config --global user.name >/dev/null 2>&1; then
  git config --global user.name "$GIT_USER_NAME"
fi
if [ -n "${GIT_USER_EMAIL:-}" ] && ! git config --global user.email >/dev/null 2>&1; then
  git config --global user.email "$GIT_USER_EMAIL"
fi
git config --global --get-all safe.directory 2>/dev/null | grep -qx '\*' \
  || git config --global --add safe.directory '*'

# Valfri egen kod vid start (t.ex. apt-get install av något extra).
if [ -x /root/.agentbox/startup.sh ]; then
  log "kör /root/.agentbox/startup.sh"
  /root/.agentbox/startup.sh || log "VARNING: startup.sh misslyckades"
fi

agentbox-versions || true

pids=()

# 3) CloudCLI
if [ "${ENABLE_CLOUDCLI:-true}" = "true" ]; then
  log "startar CloudCLI på port ${CLOUDCLI_PORT:-3001}"
  ( cd /workspace && exec cloudcli --port "${CLOUDCLI_PORT:-3001}" ) &
  pids+=($!)
fi

# 4) code-server
if [ "${ENABLE_CODE_SERVER:-true}" = "true" ]; then
  CS_AUTH="${CODE_SERVER_AUTH:-password}"
  if [ "$CS_AUTH" = "password" ] && [ -z "${CODE_SERVER_PASSWORD:-}" ] && [ -z "${HASHED_PASSWORD:-}" ]; then
    log "VARNING: CODE_SERVER_PASSWORD saknas – code-server startas inte."
    log "         Sätt CODE_SERVER_PASSWORD i .env, eller CODE_SERVER_AUTH=none om Cloudflare Access skyddar den."
  else
    export PASSWORD="${CODE_SERVER_PASSWORD:-}"
    log "startar code-server på port ${CODE_SERVER_PORT:-8080} (auth=$CS_AUTH)"
    code-server \
      --bind-addr "0.0.0.0:${CODE_SERVER_PORT:-8080}" \
      --auth "$CS_AUTH" \
      --disable-telemetry \
      --disable-update-check \
      /workspace &
    pids+=($!)
  fi
fi

if [ "${#pids[@]}" -eq 0 ]; then
  log "inga tjänster aktiverade – väntar (använd docker exec)."
  exec sleep infinity
fi

term() { log "stoppar..."; kill -TERM "${pids[@]}" 2>/dev/null || true; wait || true; exit 0; }
trap term TERM INT

# Avsluta när första tjänsten dör.
set +e
wait -n "${pids[@]}"
code=$?
log "en tjänst avslutades (kod $code) – stoppar containern så att Docker startar om den"
kill -TERM "${pids[@]}" 2>/dev/null || true
wait
exit "$code"
