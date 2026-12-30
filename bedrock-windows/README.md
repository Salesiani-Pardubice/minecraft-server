# Minecraft Bedrock server na Windows

Samostatná varianta k Java/Paper serveru z kořene repozitáře. Běží v Dockeru
na Windows (Docker Desktop), používá image `itzg/minecraft-bedrock-server`
a do internetu ji pouští playit.gg tunel. S Raspberry Pi stackem se nijak
nepere — má vlastní složku `data/`, vlastní síť i vlastního playit agenta.

| Služba | Image | Účel |
|--------|-------|------|
| `bedrock` | `itzg/minecraft-bedrock-server:2026.12.3` | Bedrock Dedicated Server (vždy nejnovější verze hry) |
| `playit` | `ghcr.io/playit-cloud/playit-agent:0.16` | Tunel z internetu (spustí se jen když je vyplněný `SECRET_KEY`) |

> Bedrock = Minecraft pro Windows (z Microsoft Store), mobily, Xbox, PlayStation
> a Switch. Hráči s Java edicí se sem nepřipojí.

---

## 1. Rychlý start (jen LAN)

1. Nainstaluj a spusť **Docker Desktop**.
2. Dvakrát klikni na **`run.bat`** (nebo v PowerShellu `.\run.ps1`).

Hotovo. Skript sám spustí Docker Desktop, pokud neběží, vytvoří `.env`
z `.env.example`, stáhne server a vypíše adresy. První start trvá 1–2 minuty.

Připojení v Minecraftu: **Hrát → Servery → Přidat server**

- na stejném PC: `localhost`, port `19132`
- kamarádi ve stejné síti: IP tvého PC (skript ji vypíše), port `19132`

Pokud se Windows zeptá na firewall pro Docker, povol **soukromé sítě**.
Automatické vyhledání LAN her přes Docker nefunguje — server je potřeba
přidat ručně.

## 2. Ovládání

```powershell
.\run.ps1              # start
.\run.ps1 stop         # zastavení
.\run.ps1 restart      # restart
.\run.ps1 status       # stav kontejnerů + adresy
.\run.ps1 logs         # logy serveru (Ctrl+C pro odchod)
.\run.ps1 tunnel       # logy playit tunelu
.\run.ps1 cmd "say Ahoj vsem"   # příkaz do konzole serveru
.\run.ps1 update       # stáhne nové image a restartuje
```

Totéž jde přes `run.bat stop`, `run.bat logs` atd. Bez skriptu:

```powershell
docker compose up -d                        # jen server
docker compose --profile tunnel up -d       # server + tunel
docker compose --profile tunnel down
```

## 3. Tunel do internetu (playit.gg)

1. Na <https://playit.gg> → **Agents → Add Agent → Docker**. Vytvoř **nového**
   agenta (např. „Windows Bedrock“) — **nepoužívej secret z Raspberry Pi**,
   dva agenti se stejným klíčem by se přetahovali o tunely.
2. Zkopíruj secret key do `bedrock-windows/.env`:
   ```
   SECRET_KEY=tvuj_secret
   ```
3. Spusť `.\run.ps1` — teď se spustí i kontejner `bedrock-playit`.
   V `.\run.ps1 tunnel` ověříš, že se agent přihlásil.
4. V dashboardu **Tunnels → Add Tunnel**:
   - Tunnel type: **Minecraft Bedrock** (UDP)
   - Agent: ten nový Windows agent
   - **Local Address: `172.30.19.10`**, **Local Port: `19132`**

   Proč ta IP: na Windows nemá playit kontejner použitelný `network_mode: host`
   jako na Pi, takže sedí ve stejné Docker síti jako server a server má
   v `docker-compose.yml` pevnou adresu `172.30.19.10`.
5. Playit přidělí adresu ve tvaru `neco.gl.ply.gg:12345` (případně číselnou IP
   a port). Tu pošli kamarádům — zadají ji v **Přidat server** jako adresu
   a port.

## 4. Vlastní doména (např. `bedrock.<tvoje-domena>`)

Důležitá věc u Bedrocku: **klient neumí SRV záznamy**. Doménou se tedy dá
nahradit jen adresa, ne port. Máš dvě cesty:

### a) Zdarma — doména + port od playitu

V DNS své domény (u Cloudflare **DNS only / šedý mráček** — proxy UDP
nepropustí) vytvoř:

| Typ | Název | Cíl |
|-----|-------|-----|
| `CNAME` | `bedrock` | adresa tunelu z playitu, např. `neco.gl.ply.gg` |

Pokud playit ukazuje jen IP, použij místo CNAME záznam `A` na tu IP.

Kamarádi pak zadají: adresa `bedrock.<tvoje-domena>`, port **ten od playitu**
(např. `12345`).

### b) Playit Premium — doména + standardní port 19132

S placeným plánem si v nastavení tunelu můžeš vybrat konkrétní port
(`19132`) / vyhrazenou IP a doménu přidat přímo v playit dashboardu
(**Domains → External domain**, playit ti řekne, jaký DNS záznam vytvořit).
Hráči pak zadají jen `bedrock.<tvoje-domena>` a výchozí port 19132 nechají.

> Možnosti a ceny playit plánů se mění — před placením si ověř aktuální stav
> na playit.gg.

Bez ohledu na variantu chvíli trvá, než se nový DNS záznam rozšíří
(u Cloudflare obvykle do pár minut). Ověření: `nslookup bedrock.<tvoje-domena>`.

## 5. Nastavení hry

Vše se nastavuje v `bedrock-windows/.env` (vzor v `.env.example`), po změně
`.\run.ps1 restart`. Stejně jako u Java stacku image generuje
`server.properties` z proměnných — ruční úpravy v `data/` se přepíšou.

| Proměnná | Výchozí | Význam |
|----------|---------|--------|
| `SERVER_NAME` | `Bedrock u Petra` | jméno serveru v seznamu |
| `LEVEL_NAME` | `svet` | jméno světa (= složka v `data/worlds/`) |
| `GAMEMODE` | `survival` | `survival` / `creative` / `adventure` |
| `DIFFICULTY` | `normal` | `peaceful` / `easy` / `normal` / `hard` |
| `MAX_PLAYERS` | `10` | |
| `ALLOW_CHEATS` | `false` | povolí příkazy typu `/give` pro operátory |
| `ALLOW_LIST` + `ALLOW_LIST_USERS` | `false` | jen vyjmenované gamertagy (oddělené čárkou) |
| `OPS` | prázdné | operátoři podle **XUID** (číslo Xbox účtu, najdeš ho v logu při připojení hráče) |

Pokud bude server veřejně v internetu, doporučuji zapnout allow list:

```
ALLOW_LIST=true
ALLOW_LIST_USERS=PetrKucerak,Kamarad1,Kamarad2
```

**Verze:** `VERSION` je záměrně `LATEST` (na rozdíl od Java stacku). Bedrock
klienti se aktualizují sami a se starším serverem se nespojí — když po
aktualizaci hry nejde připojit, stačí `.\run.ps1 restart`.

## 6. Zálohy

Svět je v `bedrock-windows/data/worlds/`. Pro zálohu server zastav
(`.\run.ps1 stop`) a složku `data` zkopíruj nebo zazipuj. Složka je
v `.gitignore`.

## Řešení problémů

- **„Unable to connect to world“** — zkontroluj verzi hry vs. serveru
  (`.\run.ps1 restart` stáhne nejnovější), u tunelu typ **Minecraft Bedrock**
  a local address `172.30.19.10:19132`.
- **Tunel offline** — `.\run.ps1 tunnel`; chybný nebo chybějící `SECRET_KEY`.
- **Konflikt sítě** při startu (`Pool overlaps`) — změň v `docker-compose.yml`
  subnet `172.30.19.0/24` a IP serveru na jiný rozsah a stejnou IP nastav
  v playit tunelu.
- **Konzole (Xbox/PS/Switch)** — nemají tlačítko pro přidání vlastního
  serveru; obvykle to vyžaduje DNS triky (např. BedrockConnect). Mobily
  a Windows fungují bez problémů.
