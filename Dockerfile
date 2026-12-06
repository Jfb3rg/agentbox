# syntax=docker/dockerfile:1.7
# ==============================================================================
# agentbox – AI-kodagenter med mobilvänligt webbgränssnitt (CloudCLI)
# plus code-server, allt körs som root i containern.
#
# Allt som ska överleva en ny image ligger i /root (monteras som volym).
# Därför installeras INGENTING under /root i imagen – bara i /usr/local och /opt.
# ==============================================================================
ARG NODE_IMAGE=node:24-trixie-slim
FROM ${NODE_IMAGE}

# Versioner kan låsas vid bygget: --build-arg CLAUDE_CODE_VERSION=2.1.300 osv.
ARG CLOUDCLI_VERSION=latest
ARG CLAUDE_CODE_VERSION=latest
ARG CODEX_VERSION=latest
ARG GEMINI_CLI_VERSION=latest
ARG OPENCODE_VERSION=latest
ARG PLAYWRIGHT_VERSION=latest
ARG CODE_SERVER_VERSION=
ARG INSTALL_CURSOR=true

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Europe/Stockholm \
    HOME=/root \
    WORKSPACES_ROOT=/workspace \
    PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    # Claude Code vägrar --dangerously-skip-permissions som root utan denna.
    IS_SANDBOX=1 \
    # Gemini CLI: visa inloggningslänk + be om kod i stället för att öppna webbläsare.
    NO_BROWSER=true \
    PATH=/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin

# --- Systempaket --------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl wget gnupg git git-lfs openssh-client \
      build-essential python3 python3-pip python3-venv pipx \
      ripgrep fd-find jq unzip zip xz-utils less nano vim-tiny \
      procps psmisc htop tini tzdata locales sqlite3 \
      iproute2 iputils-ping dnsutils rsync tmux \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && ln -sf /usr/share/zoneinfo/$TZ /etc/localtime \
    && rm -rf /var/lib/apt/lists/*

# --- AI-agenter och CloudCLI (npm, globalt i /usr/local) ----------------------
RUN npm install -g --omit=dev \
      "@cloudcli-ai/cloudcli@${CLOUDCLI_VERSION}" \
      "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
      "@openai/codex@${CODEX_VERSION}" \
      "@google/gemini-cli@${GEMINI_CLI_VERSION}" \
      "opencode-ai@${OPENCODE_VERSION}" \
      "playwright@${PLAYWRIGHT_VERSION}" \
    && npm cache clean --force

# --- Headless Chromium för Playwright (i /opt, inte i /root) ------------------
RUN playwright install --with-deps chromium \
    && rm -rf /var/lib/apt/lists/*

# --- Cursor CLI (valfri). Installeras med HOME=/opt/cursor och länkas ut. -----
RUN if [ "$INSTALL_CURSOR" = "true" ]; then \
      mkdir -p /opt/cursor \
      && HOME=/opt/cursor bash -c 'curl -fsSL https://cursor.com/install | bash' \
      && for b in /opt/cursor/.local/bin/*; do ln -sf "$(readlink -f "$b")" "/usr/local/bin/$(basename "$b")"; done; \
    fi

# --- code-server (fristående i /opt/code-server) ------------------------------
RUN curl -fsSL https://code-server.dev/install.sh -o /tmp/cs-install.sh \
    && sh /tmp/cs-install.sh --method=standalone --prefix=/opt/code-server \
         ${CODE_SERVER_VERSION:+--version=$CODE_SERVER_VERSION} \
    && ln -sf /opt/code-server/bin/code-server /usr/local/bin/code-server \
    && rm -f /tmp/cs-install.sh

# --- Standardfiler som kopieras till /root vid första start -------------------
COPY docker/skel/ /etc/agentbox/skel/
COPY docker/entrypoint.sh /usr/local/bin/agentbox-entrypoint
COPY docker/agentbox-versions /usr/local/bin/agentbox-versions
RUN chmod +x /usr/local/bin/agentbox-entrypoint /usr/local/bin/agentbox-versions \
    && mkdir -p /workspace

WORKDIR /workspace
VOLUME ["/root"]
EXPOSE 3001 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD curl -sf http://127.0.0.1:3001/health >/dev/null || exit 1

ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/usr/local/bin/agentbox-entrypoint"]
