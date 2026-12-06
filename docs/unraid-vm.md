# Skapa agentbox-VM:en i Unraid

Mål: en Debian 13-VM utan skrivbord som bara ser projektmappen
`/mnt/user/projects1/` – inte resten av arrayen.

## 0. Förberedelser

1. Ladda ner **Debian 13 netinst** (amd64) från <https://www.debian.org/distrib/netinst>
   och lägg ISO-filen i Unraids `isos`-share.
2. Ta reda på vilka CPU-nummer som är **E-kärnor** (de ska VM:en få, P-kärnorna
   lämnas åt transkriberingen). I Unraids terminal:

   ```bash
   lscpu -e=CPU,CORE,MAXMHZ
   ```

   Core Ultra 7 265K har 8 P-kärnor och 12 E-kärnor utan hyperthreading, alltså 20
   rader. **E-kärnorna är de med lägst MAXMHZ.** Kontrollera också vilka kärnor
   transkriberingsprojektet redan är pinnat till så att de inte överlappar.

## 1. Skapa VM:en (VMS → Add VM → Linux)

| Fält | Värde |
|---|---|
| Name | `agentbox` |
| CPU Mode | Host Passthrough |
| Logical CPUs | 6–8 av **E-kärnorna** från steg 0 |
| Initial / Max Memory | 10240 MB / 12288 MB (8192 om det blir trångt) |
| Machine | Q35 (senaste) |
| BIOS | OVMF |
| OS Install ISO | Debian 13-ISO:n |
| Primary vDisk Location | på cache/NVMe-poolen, t.ex. `/mnt/cache/domains/agentbox/` |
| Primary vDisk Size | 100G |
| vDisk Type / Bus | raw / VirtIO |
| Graphics Card | Virtual (VNC) – behövs bara under installationen |
| Network Source | `br0` (egen IP på LAN:et) |
| Network Model | virtio-net |

## 2. Dela projektmappen (virtiofs)

I samma formulär, under **Unraid Share**:

| Fält | Värde |
|---|---|
| Unraid Share Mode | **Virtiofs Mode** |
| Unraid Share | `/mnt/user/projects1/` |
| Unraid Mount tag | `projects` |

Lägg **inte** till några andra shares. Då ser VM:en bara den här mappen.

> Om fältnamnen ser annorlunda ut i din Unraid-version: säg till, så justerar vi
> guiden. Taggen måste i alla fall vara `projects` (eller ändra `VIRTIOFS_TAG`
> när du kör `install.sh`).

## 3. Installera Debian

Starta VM:en och öppna VNC-konsolen.

1. Välj **Install** (textläge räcker).
2. Hostname `agentbox`, domän tom.
3. Sätt root-lösenord. Skapa även en vanlig användare (krävs av installern).
4. Partitionering: *Guided – use entire disk*, allt i en partition.
5. Under **Software selection**: avmarkera *Debian desktop environment* och alla
   skrivbord, markera **SSH server** och **standard system utilities**.
6. Installera GRUB på `/dev/vda`. Starta om och ta bort ISO:n från VM:en.

Ge VM:en en fast IP (DHCP-reservation i routern är enklast).

## 4. Installera agentbox i VM:en

Logga in som **root** i VNC-konsolen (eller via SSH). Skriv de tre raderna, en i
taget – inget behöver kopieras:

```bash
apt install -y git
```

```bash
git clone https://github.com/Jfb3rg/agentbox
```

```bash
bash agentbox/vm/install.sh
```

Skriptet installerar Docker, monterar projektmappen, frågar efter lösenord till
code-server och git-namn, och frågar till sist om det ska starta agentbox.
Första starten tar några minuter (imagen är några GB).

Kontrollera att projektmappen syns:

```bash
ls /mnt/projects
```

Öppna sedan adresserna som skriptet skriver ut: `http://<vm-ip>:3001` (CloudCLI –
välj lösenord vid första besöket) och `http://<vm-ip>:8080` (code-server).

Bra att ha:

```bash
docker logs -f agentbox
```

```bash
nano /opt/agentbox/.env
```

```bash
cd /opt/agentbox && docker compose up -d
```

Fortsätt med [inloggning.md](inloggning.md) och sedan [cloudflare.md](cloudflare.md).

## 5. Filrättigheter på projektmappen

Allt i containern körs som root, så nya filer i `/mnt/user/projects1` kan bli
ägda av root på Unraid. Kontrollera efter första testet:

```bash
ls -ln /mnt/user/projects1
```

Om det blir root-ägda filer som andra tjänster inte kan skriva till går det att
återställa till Unraids standard (`nobody:users` = 99:100) i Unraids terminal:

```bash
chown -R 99:100 /mnt/user/projects1 && chmod -R u+rwX,g+rwX /mnt/user/projects1
```

## 6. Ögonblicksbild

När allt fungerar: stäng av VM:en och ta en ögonblicksbild (VMS → klicka på
VM:en → *Snapshots*, om din Unraid-version har det), eller kopiera vdisk-filen:

```bash
cp --sparse=always /mnt/cache/domains/agentbox/vdisk1.img /mnt/user/backup/agentbox-vdisk1-$(date +%F).img
```

(Byt `/mnt/user/backup` mot den share du använder för backup.)

Inloggningarna ligger i VM:en under `/opt/agentbox/data`, så de följer med.
