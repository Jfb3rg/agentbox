# Logga in agenterna med dina konton

Alla inloggningar sparas i `/root` i containern = `/opt/agentbox/data/root` i
VM:en. De överlever omstarter och nya images. Du behöver bara göra detta en gång.

Öppna en terminal i containern på något av sätten:

* **Mobilen:** CloudCLI → fliken *Shell*.
* **code-server:** Terminal → New Terminal.
* **SSH till VM:en:** `docker exec -it agentbox bash`

Alla flöden nedan visar en länk som du öppnar i valfri webbläsare (även på
mobilen), loggar in där och sedan klistrar in en kod eller bara väntar.

## Claude Code (Claude Pro/Max-abonnemang)

```bash
claude
```

Välj *Claude account with subscription*, öppna länken, logga in, klistra in koden
i terminalen. Avsluta med `/exit`. Sparas i `~/.claude/` och `~/.claude.json`.

CloudCLI använder samma inloggning automatiskt.

## Codex (ChatGPT-konto)

```bash
codex login --device-auth
```

Öppna länken, logga in med ChatGPT-kontot och skriv in koden som visas.
Sparas i `~/.codex/`.

Om inloggningen nekas: i ChatGPT, under säkerhetsinställningarna, kan
"device code"-inloggning för Codex behöva slås på.

## Gemini CLI (Google-konto)

```bash
gemini
```

Välj **Login with Google**. Eftersom `NO_BROWSER=true` är satt i imagen skriver
Gemini ut en länk i stället för att försöka öppna en webbläsare. Öppna länken,
godkänn, och klistra in koden i terminalen. Sparas i `~/.gemini/`.

> Detta är inte provat på servern än – rapportera hur det går, så uppdaterar vi.
> Gemini syns inte som chattval i CloudCLI; kör den i terminalen.

## Cursor CLI (Cursor-konto, valfritt)

```bash
cursor-agent login
```

Öppna länken och logga in.

## OpenCode (valfritt)

```bash
opencode auth login
```

Välj leverantör och följ instruktionerna.

## Kontrollera

```bash
agentbox-versions
```

Starta sedan om containern och kontrollera att du fortfarande är inloggad:

```bash
docker restart agentbox
```
