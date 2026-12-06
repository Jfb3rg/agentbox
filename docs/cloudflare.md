# Cloudflare Tunnel och Access

Den befintliga tunneln för `code.fberg.net` rörs inte. agentbox får en **egen**
tunnel som körs som containern `agentbox-cloudflared` i VM:en.

Förslag på adresser (ändra om du vill):

| Adress | Tjänst i tunneln |
|---|---|
| `agentbox.fberg.net` | `http://agentbox:3001` (CloudCLI) |
| `agentbox-code.fberg.net` | `http://agentbox:8080` (code-server) |

## 1. Skapa tunneln

1. Cloudflare-panelen → **Zero Trust** → **Networks** → **Tunnels** →
   **Create a tunnel** → *Cloudflared*.
2. Namn: `agentbox`.
3. Välj Docker som miljö och kopiera **token** (den långa strängen efter
   `--token`). Lägg den i `/opt/agentbox/.env`:

   ```
   CLOUDFLARE_TUNNEL_TOKEN=eyJ...
   ```

4. Under **Public Hostnames** lägg till de två raderna i tabellen ovan
   (Type `HTTP`, URL `agentbox:3001` resp. `agentbox:8080`).
5. Starta tunneln i VM:en:

   ```bash
   cd /opt/agentbox && docker compose --profile tunnel up -d
   ```

## 2. Skydda med Cloudflare Access (gör detta innan du testar utifrån)

1. Zero Trust → **Access** → **Applications** → **Add an application** →
   *Self-hosted*.
2. Lägg till båda adresserna (`agentbox.fberg.net` och `agentbox-code.fberg.net`)
   i samma applikation.
3. Policy: *Allow*, regel *Emails* = din e-postadress.
4. **Session Duration:** sätt en lång tid (t.ex. 1 månad), annars måste du logga
   in ofta i hemskärmsappen.

CloudCLI har dessutom ett eget lösenord, och code-server har `CODE_SERVER_PASSWORD`.
När Access fungerar kan du, om du vill, sätta `BIND_IP=127.0.0.1` i `.env` så att
portarna inte längre nås direkt på LAN:et.

## 3. Lägg till på hemskärmen

* **iPhone (Safari):** öppna `https://agentbox.fberg.net` → Dela → *Lägg till på
  hemskärmen*.
* **Android (Chrome):** öppna adressen → meny ⋮ → *Lägg till på startskärmen* /
  *Installera app*.
