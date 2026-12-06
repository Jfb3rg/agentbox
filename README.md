# agentbox

Flera AI-kodagenter (Claude Code, Codex, Gemini CLI, Cursor CLI, OpenCode) i en
container med **CloudCLI** som mobilvänligt webbgränssnitt och **code-server** i
samma miljö. Allt körs som **root** i containern, som i sin tur körs i en egen
Debian 13-VM på Unraid. Fjärråtkomst via Cloudflare Tunnel + Cloudflare Access på
`fberg.net`.

> Status: första version, inte testad på servern än. Nuvarande lösningar
> (aicliagents och code-servern på code.fberg.net) rörs inte – agentbox körs bredvid.

## Översikt

```
Mobil / dator
   │  https://agentbox.fberg.net        (Cloudflare Access)
   │  https://agentbox-code.fberg.net   (Cloudflare Access)
   ▼
Cloudflare Tunnel ──► VM "agentbox" (Debian 13, Docker)
                        ├─ agentbox-cloudflared
                        └─ agentbox (root)
                             ├─ CloudCLI     :3001
                             ├─ code-server  :8080
                             ├─ claude, codex, gemini, cursor-agent, opencode
                             ├─ Playwright + headless Chromium
                             ├─ /root       ← /opt/agentbox/data/root (inloggningar)
                             └─ /workspace  ← /mnt/projects ← virtiofs ← /mnt/user/projects1
```

## Innehåll

| Fil | Vad |
|---|---|
| `Dockerfile` | Imagen: Debian 13 (node:24-trixie-slim) + agenter + CloudCLI + code-server + Playwright |
| `docker/entrypoint.sh` | Startar CloudCLI och code-server som root |
| `docker-compose.yml` | Körs i VM:en. `--profile tunnel` startar även cloudflared |
| `.env.example` | Mall för inställningar och hemligheter |
| `.github/workflows/build.yml` | Bygger och publicerar `ghcr.io/jfb3rg/agentbox` |
| `vm/install.sh` | Installerar Docker m.m. i VM:en |
| `docs/unraid-vm.md` | Steg för steg: skapa VM:en i Unraid |
| `docs/inloggning.md` | Logga in agenterna med dina konton (inte API-nycklar) |
| `docs/cloudflare.md` | Tunnel, Access och "lägg till på hemskärmen" |

## Snabbstart (när VM:en finns)

```bash
curl -fsSL https://raw.githubusercontent.com/Jfb3rg/agentbox/main/vm/install.sh -o install.sh
bash install.sh
nano /opt/agentbox/.env
cd /opt/agentbox && docker compose pull && docker compose up -d
```

## Imagen

* `main` → `ghcr.io/jfb3rg/agentbox:latest` och `:ÅÅÅÅMMDD`
* andra grenar → `ghcr.io/jfb3rg/agentbox:<gren>` (för test)
* Byggs om automatiskt varje måndag så att agenterna hålls uppdaterade.
  Uppdatera i VM:en med `docker compose pull && docker compose up -d`.
  Inloggningar ligger i `/opt/agentbox/data/root` och överlever uppdateringar.

Första gången paketet publiceras blir det **privat** på ghcr.io. Antingen gör du
det publikt (GitHub → Packages → agentbox → Package settings) eller loggar in i
VM:en med `docker login ghcr.io` och en token med `read:packages`.

## Kända begränsningar

* **Gemini i CloudCLI:** CloudCLI:s chatt stöder Claude Code, Codex, Cursor och
  OpenCode – inte Gemini. Gemini CLI körs i CloudCLI:s inbyggda terminal (Shell)
  eller i code-servers terminal.
* **Root:** `IS_SANDBOX=1` är satt så att Claude Code tillåter
  `--dangerously-skip-permissions` som root. Isoleringen är VM:en.
